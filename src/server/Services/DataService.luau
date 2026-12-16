--!strict
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local GridConfig = require(Shared:WaitForChild("GridConfig"))
local WorkerConfig = require(Shared:WaitForChild("WorkerConfig"))
local PCPartCatalog = require(Shared:WaitForChild("PCPartCatalog"))
local OverclockConfig = require(Shared:WaitForChild("OverclockConfig"))
local LLMConfig = require(Shared:WaitForChild("LLMConfig"))
local SkillTreeConfig = require(Shared:WaitForChild("SkillTreeConfig"))
local PotionConfig = require(Shared:WaitForChild("PotionConfig"))
local QuestConfig = require(Shared:WaitForChild("QuestConfig"))
local AchievementConfig = require(Shared:WaitForChild("AchievementConfig"))

export type PersistedProfile = {
	SchemaVersion: number,
	Cash: number,
	Slop: number,
	Rebirths: number,
	OverclockMode: OverclockConfig.OverclockMode,
	LLMLevel: number,
	SkillLevels: { [string]: number },
	ClaimedMilestones: { [string]: boolean },
	Inventory: { [string]: number },
	PartInventory: { [string]: number },
	PotionInventory: { [string]: number },
	ActivePotions: { [string]: PotionConfig.ActivePotionState },
	DailyLogin: QuestConfig.DailyLoginState,
	DailyQuests: QuestConfig.DailyQuestsState,
	Achievements: AchievementConfig.AchievementsState,
	CustomPCs: { [string]: PCPartCatalog.CustomPCRecord },
	NextPCSeq: number,
	WorkbenchPC: PCPartCatalog.WorkbenchState,
	GridSlots: { [number]: string },
	SlotWorkers: { [number]: string },
	Workers: { [string]: WorkerConfig.WorkerRecord },
	NextWorkerSeq: number,
	OnboardingStep: number,
	OnboardingCompleted: boolean,
}

local DATASTORE_NAME = "PlayerProfile_v1"
local SCHEMA_VERSION = 15
local SESSION_LOCK_TTL = 120
local AUTOSAVE_INTERVAL = 60
local MAX_RETRIES = 3
local RETRY_BACKOFF = { 0.5, 1.0, 2.0 }

local SERVER_SESSION_ID = if game.JobId ~= "" then game.JobId else HttpService:GenerateGUID(false)

local DataService = {}

local playerStore: DataStore? = nil
local cloudAvailable: boolean? = nil
local canSaveByUserId: { [number]: boolean } = {}
local dirtyUsers: { [number]: boolean } = {}
local activeProfileGetter: ((number) -> any)? = nil
local autosaveStarted = false
local shutdownBound = false

local function getKey(userId: number): string
	return "User_" .. tostring(userId)
end

local function isFiniteNumber(val: any): boolean
	return typeof(val) == "number" and val == val and val < math.huge and val > -math.huge
end

local function createDefaultProfile(): PersistedProfile
	return {
		SchemaVersion = SCHEMA_VERSION,
		Cash = ItemCatalog.StarterCash,
		Slop = 0,
		Rebirths = 0,
		OverclockMode = "Off",
		LLMLevel = 1,
		SkillLevels = SkillTreeConfig.CreateDefaultLevels(),
		ClaimedMilestones = {},
		Inventory = {},
		PartInventory = {
			case_office = 1,
			mobo_basic = 1,
			cpu_dual = 1,
			vga_budget = 1,
			ram_8gb = 1,
			psu_350w = 1,
		},
		PotionInventory = {},
		ActivePotions = {},
		DailyLogin = QuestConfig.CreateDefaultDailyLogin(),
		DailyQuests = QuestConfig.CreateDefaultDailyQuests(),
		Achievements = AchievementConfig.CreateDefaultState(),
		CustomPCs = {},
		NextPCSeq = 1,
		WorkbenchPC = {
			EditingPCId = nil,
			Parts = {},
		},
		GridSlots = {},
		SlotWorkers = {},
		Workers = {},
		NextWorkerSeq = 1,
		OnboardingStep = 1,
		OnboardingCompleted = false,
	}
end

local function sanitizePartInventory(rawInv: any): { [string]: number }
	local cleanInv: { [string]: number } = {}
	if typeof(rawInv) ~= "table" then
		return cleanInv
	end
	for partId, count in rawInv do
		if typeof(partId) == "string" and PCPartCatalog.GetPart(partId) and isFiniteNumber(count) and count > 0 then
			cleanInv[partId] = math.floor(count)
		end
	end
	return cleanInv
end

local function sanitizePCBuildSlots(rawParts: any): PCPartCatalog.PCBuildSlots
	local cleanParts: PCPartCatalog.PCBuildSlots = {}
	if typeof(rawParts) ~= "table" then
		return cleanParts
	end
	for _, category in PCPartCatalog.Categories do
		local partId = rawParts[category]
		if typeof(partId) == "string" and PCPartCatalog.IsPartInCategory(partId, category) then
			(cleanParts :: { [string]: any })[category] = partId
		end
	end
	return cleanParts
end

local function sanitizeCustomPCs(rawPCs: any, rawNextSeq: any): ({ [string]: PCPartCatalog.CustomPCRecord }, number)
	local cleanPCs: { [string]: PCPartCatalog.CustomPCRecord } = {}
	local nextPCSeq = if isFiniteNumber(rawNextSeq) then math.max(1, math.floor(rawNextSeq)) else 1
	if typeof(rawPCs) ~= "table" then
		return cleanPCs, nextPCSeq
	end
	for pcId, rec in rawPCs do
		if typeof(pcId) == "string" and #pcId > 0 and #pcId <= 40 and typeof(rec) == "table" then
			local parts = sanitizePCBuildSlots(rec.Parts)
			if PCPartCatalog.ValidateBuild(parts) then
				local pcName = if typeof(rec.Name) == "string" and #rec.Name > 0
					then string.sub(rec.Name, 1, 32)
					else "Custom PC"
				cleanPCs[pcId] = {
					Id = pcId,
					Name = pcName,
					Parts = parts,
				}
				local suffix = tonumber(string.match(pcId, "^pc_(%d+)$"))
				if suffix and suffix >= nextPCSeq then
					nextPCSeq = suffix + 1
				end
			end
		end
	end
	return cleanPCs, nextPCSeq
end

local function sanitizeWorkbenchPC(
	rawWb: any,
	nextPCSeq: number
): (PCPartCatalog.WorkbenchState, number)
	local state: PCPartCatalog.WorkbenchState = {
		EditingPCId = nil,
		EditingName = nil,
		Parts = {},
	}
	if typeof(rawWb) ~= "table" then
		return state, nextPCSeq
	end
	state.Parts = sanitizePCBuildSlots(rawWb.Parts)
	if next(state.Parts :: { [any]: any }) ~= nil then
		if typeof(rawWb.EditingPCId) == "string" and #rawWb.EditingPCId > 0 and #rawWb.EditingPCId <= 40 then
			state.EditingPCId = rawWb.EditingPCId
			local suffix = tonumber(string.match(rawWb.EditingPCId, "^pc_(%d+)$"))
			if suffix and suffix >= nextPCSeq then
				nextPCSeq = suffix + 1
			end
		end
		if typeof(rawWb.EditingName) == "string" and #rawWb.EditingName > 0 then
			state.EditingName = string.sub(rawWb.EditingName, 1, 32)
		end
	end
	return state, nextPCSeq
end

local function isApiDisabledError(errMsg: string): boolean
	local lower = string.lower(errMsg)
	return string.find(lower, "502", 1, true) ~= nil
		or string.find(lower, "403", 1, true) ~= nil
		or string.find(lower, "api services", 1, true) ~= nil
		or string.find(lower, "api access", 1, true) ~= nil
		or string.find(lower, "studio access", 1, true) ~= nil
		or string.find(lower, "studioaccesstoapisnotallowed", 1, true) ~= nil
		or string.find(lower, "forbidden", 1, true) ~= nil
end

local function serializeForStore(runtimeData: any): { [string]: any }
	local cleanWorkersMap: { [string]: { [string]: any } } = {}
	if typeof(runtimeData.Workers) == "table" then
		for wId, rec in runtimeData.Workers do
			if typeof(wId) == "string" and #wId > 0 and typeof(rec) == "table" and WorkerConfig.IsValidRole(rec.RoleId) then
				local lvl = if isFiniteNumber(rec.Level)
					then math.clamp(math.floor(rec.Level), 1, WorkerConfig.MaxLevel)
					else 1
				local xp = if isFiniteNumber(rec.XP) and lvl < WorkerConfig.MaxLevel
					then math.max(0, math.floor(rec.XP))
					else 0
				local name = if typeof(rec.Name) == "string" and #rec.Name > 0
					then string.sub(rec.Name, 1, 24)
					else WorkerConfig.PickWorkerName(1)
				cleanWorkersMap[wId] = {
					Id = wId,
					RoleId = rec.RoleId,
					Name = name,
					Level = lvl,
					XP = xp,
				}
			end
		end
	end

	local cleanPartInventory = sanitizePartInventory(runtimeData.PartInventory)
	local cleanCustomPCs, nextPCSeq = sanitizeCustomPCs(runtimeData.CustomPCs, runtimeData.NextPCSeq)
	local cleanWorkbench: PCPartCatalog.WorkbenchState
	cleanWorkbench, nextPCSeq = sanitizeWorkbenchPC(runtimeData.WorkbenchPC, nextPCSeq)

	local cleanGrid: { [string]: string } = {}
	local placedPCIds: { [string]: boolean } = {}
	if typeof(runtimeData.GridSlots) == "table" then
		for k, itemId in runtimeData.GridSlots do
			local slotIdx = if typeof(k) == "number" then k else tonumber(k)
			if
				slotIdx
				and GridConfig.IsValidSlot(slotIdx)
				and typeof(itemId) == "string"
				and GridConfig.CanSlotAcceptItem(slotIdx, itemId, cleanCustomPCs)
			then
				local isCustom = cleanCustomPCs[itemId] ~= nil
				if not isCustom or not placedPCIds[itemId] then
					cleanGrid[tostring(slotIdx)] = itemId
					if isCustom then
						placedPCIds[itemId] = true
					end
				end
			end
		end
	end

	local cleanSlotWorkers: { [string]: string } = {}
	local assignedWorkers: { [string]: boolean } = {}
	if typeof(runtimeData.SlotWorkers) == "table" then
		for k, workerId in runtimeData.SlotWorkers do
			local slotIdx = if typeof(k) == "number" then k else tonumber(k)
			local slotKey = if slotIdx then tostring(slotIdx) else ""
			if
				slotIdx
				and GridConfig.IsValidSlot(slotIdx)
				and typeof(workerId) == "string"
				and cleanWorkersMap[workerId] ~= nil
				and not assignedWorkers[workerId]
				and cleanCustomPCs[cleanGrid[slotKey]] ~= nil
			then
				cleanSlotWorkers[slotKey] = workerId
				assignedWorkers[workerId] = true
			end
		end
	end

	local cleanInventory: { [string]: number } = {}
	if typeof(runtimeData.Inventory) == "table" then
		for itemId, count in runtimeData.Inventory do
			if typeof(itemId) == "string" and ItemCatalog.GetItem(itemId) and isFiniteNumber(count) and count > 0 then
				cleanInventory[itemId] = math.floor(count)
			end
		end
	end

	local nextSeq = if isFiniteNumber(runtimeData.NextWorkerSeq)
		then math.max(1, math.floor(runtimeData.NextWorkerSeq))
		else 1
	local step = if isFiniteNumber(runtimeData.OnboardingStep)
		then math.clamp(math.floor(runtimeData.OnboardingStep), 1, 4)
		else 1
	local cash = if isFiniteNumber(runtimeData.Cash) then math.max(0, math.floor(runtimeData.Cash)) else 0
	local slop = if isFiniteNumber(runtimeData.Slop) then math.max(0, runtimeData.Slop) else 0
	local rebirths = if isFiniteNumber(runtimeData.Rebirths) then math.max(0, math.floor(runtimeData.Rebirths)) else 0
	local cleanMilestones: { [string]: boolean } = {}
	if typeof(runtimeData.ClaimedMilestones) == "table" then
		for key, unlocked in runtimeData.ClaimedMilestones do
			if typeof(key) == "string" and #key > 0 and unlocked == true then
				cleanMilestones[key] = true
			end
		end
	end

	local overclockMode: OverclockConfig.OverclockMode = if OverclockConfig.IsValidMode(runtimeData.OverclockMode)
		then runtimeData.OverclockMode
		else "Off"
	local llmLevel = LLMConfig.ClampLevel(runtimeData.LLMLevel)
	local skillLevels = SkillTreeConfig.SanitizeLevels(runtimeData.SkillLevels)
	local cleanPotionInventory = PotionConfig.SanitizeInventory(runtimeData.PotionInventory)
	local cleanActivePotions = PotionConfig.SanitizeActivePotions(runtimeData.ActivePotions)
	local cleanDailyLogin = QuestConfig.SanitizeDailyLogin(runtimeData.DailyLogin)
	local cleanDailyQuests = QuestConfig.SanitizeDailyQuests(runtimeData.DailyQuests)
	local cleanAchievements = AchievementConfig.SanitizeState(runtimeData.Achievements)

	return {
		SchemaVersion = SCHEMA_VERSION,
		Cash = cash,
		Slop = slop,
		Rebirths = rebirths,
		OverclockMode = overclockMode,
		LLMLevel = llmLevel,
		SkillLevels = skillLevels,
		ClaimedMilestones = cleanMilestones,
		Inventory = cleanInventory,
		PartInventory = cleanPartInventory,
		PotionInventory = cleanPotionInventory,
		ActivePotions = cleanActivePotions,
		DailyLogin = cleanDailyLogin,
		DailyQuests = cleanDailyQuests,
		Achievements = cleanAchievements,
		CustomPCs = cleanCustomPCs,
		NextPCSeq = nextPCSeq,
		WorkbenchPC = cleanWorkbench,
		GridSlots = cleanGrid,
		SlotWorkers = cleanSlotWorkers,
		Workers = cleanWorkersMap,
		NextWorkerSeq = nextSeq,
		OnboardingStep = step,
		OnboardingCompleted = step >= 4,
	}
end

function DataService.SanitizeAndMigrate(raw: any): PersistedProfile
	local clean = createDefaultProfile()
	if typeof(raw) ~= "table" then
		return clean
	end

	if isFiniteNumber(raw.Cash) then
		clean.Cash = math.max(0, math.floor(raw.Cash))
	end
	if isFiniteNumber(raw.Slop) then
		clean.Slop = math.max(0, raw.Slop)
	end
	if isFiniteNumber(raw.Rebirths) then
		clean.Rebirths = math.max(0, math.floor(raw.Rebirths))
	end
	if OverclockConfig.IsValidMode(raw.OverclockMode) then
		clean.OverclockMode = raw.OverclockMode
	end
	if isFiniteNumber(raw.LLMLevel) then
		clean.LLMLevel = LLMConfig.ClampLevel(raw.LLMLevel)
	end
	clean.SkillLevels = SkillTreeConfig.SanitizeLevels(raw.SkillLevels)
	if typeof(raw.ClaimedMilestones) == "table" then
		for key, unlocked in raw.ClaimedMilestones do
			if typeof(key) == "string" and #key > 0 and unlocked == true then
				clean.ClaimedMilestones[key] = true
			end
		end
	end

	clean.PartInventory = sanitizePartInventory(raw.PartInventory)
	clean.PotionInventory = PotionConfig.SanitizeInventory(raw.PotionInventory)
	clean.ActivePotions = PotionConfig.SanitizeActivePotions(raw.ActivePotions)
	clean.DailyLogin = QuestConfig.SanitizeDailyLogin(raw.DailyLogin)
	clean.DailyQuests = QuestConfig.SanitizeDailyQuests(raw.DailyQuests)
	clean.Achievements = AchievementConfig.SanitizeState(raw.Achievements)
	local sanitizedPCs, nextPCSeq = sanitizeCustomPCs(raw.CustomPCs, raw.NextPCSeq)
	clean.CustomPCs = sanitizedPCs
	clean.WorkbenchPC, nextPCSeq = sanitizeWorkbenchPC(raw.WorkbenchPC, nextPCSeq)
	clean.NextPCSeq = nextPCSeq

	local nextSeq = if isFiniteNumber(raw.NextWorkerSeq) then math.max(1, math.floor(raw.NextWorkerSeq)) else 1
	local workerCount = 0

	if typeof(raw.Workers) == "table" then
		for wId, rec in raw.Workers do
			if typeof(wId) == "string" and #wId > 0 and typeof(rec) == "table" and WorkerConfig.IsValidRole(rec.RoleId) then
				local lvl = if isFiniteNumber(rec.Level)
					then math.clamp(math.floor(rec.Level), 1, WorkerConfig.MaxLevel)
					else 1
				local xp = if isFiniteNumber(rec.XP) and lvl < WorkerConfig.MaxLevel
					then math.max(0, math.floor(rec.XP))
					else 0
				local name = if typeof(rec.Name) == "string" and #rec.Name > 0
					then string.sub(rec.Name, 1, 24)
					else WorkerConfig.PickWorkerName(nextSeq)
				clean.Workers[wId] = {
					Id = wId,
					RoleId = rec.RoleId,
					Name = name,
					Level = lvl,
					XP = xp,
				}
				workerCount += 1
				local suffix = tonumber(string.match(wId, "^w_(%d+)$"))
				if suffix and suffix >= nextSeq then
					nextSeq = suffix + 1
				end
			end
		end
	end

	local function createMigratedWorker(roleId: string): string?
		local roleDef = WorkerConfig.GetRole(roleId)
		if not roleDef then
			return nil
		end
		if workerCount >= WorkerConfig.MaxRosterSize then
			clean.Cash += roleDef.HirePrice
			return nil
		end
		local newId = "w_" .. tostring(nextSeq)
		while clean.Workers[newId] ~= nil do
			nextSeq += 1
			newId = "w_" .. tostring(nextSeq)
		end
		local wName = WorkerConfig.PickWorkerName(nextSeq)
		nextSeq += 1
		workerCount += 1
		clean.Workers[newId] = {
			Id = newId,
			RoleId = roleId,
			Name = wName,
			Level = 1,
			XP = 0,
		}
		return newId
	end

	if typeof(raw.Inventory) == "table" then
		for rawItemId, count in raw.Inventory do
			if typeof(rawItemId) == "string" and isFiniteNumber(count) and count > 0 then
				local qty = math.floor(count)
				local mappedId = ItemCatalog.LegacyItemRenames[rawItemId] or rawItemId
				local refundPrice = ItemCatalog.LegacyRefundPrices[mappedId]
				if refundPrice then
					clean.Cash += refundPrice * qty
				elseif WorkerConfig.IsValidRole(mappedId) then
					for _ = 1, qty do
						createMigratedWorker(mappedId)
					end
				elseif ItemCatalog.GetItem(mappedId) then
					clean.Inventory[mappedId] = (clean.Inventory[mappedId] or 0) + qty
				end
			end
		end
	end

	local rawWorkersBySlot: { [number]: string } = {}
	if typeof(raw.SlotWorkers) == "table" then
		for k, workerRef in raw.SlotWorkers do
			local slotIdx = if typeof(k) == "number" then k else tonumber(k)
			if slotIdx and GridConfig.IsValidSlot(slotIdx) and typeof(workerRef) == "string" and #workerRef > 0 then
				if clean.Workers[workerRef] ~= nil or WorkerConfig.IsValidRole(workerRef) then
					rawWorkersBySlot[slotIdx] = workerRef
				end
			end
		end
	end

	local relocateList: { { OldSlot: number, ItemId: string } } = {}
	local placedPCIds: { [string]: boolean } = {}
	if typeof(raw.GridSlots) == "table" then
		for k, rawItemId in raw.GridSlots do
			local slotIdx = if typeof(k) == "number" then k else tonumber(k)
			if slotIdx and GridConfig.IsValidSlot(slotIdx) and typeof(rawItemId) == "string" then
				local mappedId = ItemCatalog.LegacyItemRenames[rawItemId] or rawItemId
				local refundPrice = ItemCatalog.LegacyRefundPrices[mappedId]
				if refundPrice then
					clean.Cash += refundPrice
				elseif WorkerConfig.IsValidRole(mappedId) then
					createMigratedWorker(mappedId)
				elseif clean.CustomPCs[mappedId] ~= nil then
					if not placedPCIds[mappedId] then
						placedPCIds[mappedId] = true
						if GridConfig.CanSlotAcceptItem(slotIdx, mappedId, clean.CustomPCs) then
							clean.GridSlots[slotIdx] = mappedId
						else
							table.insert(relocateList, { OldSlot = slotIdx, ItemId = mappedId })
						end
					end
				elseif ItemCatalog.GetItem(mappedId) then
					if GridConfig.CanSlotAcceptItem(slotIdx, mappedId, clean.CustomPCs) then
						clean.GridSlots[slotIdx] = mappedId
					else
						table.insert(relocateList, { OldSlot = slotIdx, ItemId = mappedId })
					end
				end
			end
		end
	end

	table.sort(relocateList, function(a, b)
		return a.OldSlot < b.OldSlot
	end)

	local assignedWorkers: { [string]: boolean } = {}
	local function resolveWorkerId(workerRef: string?): string?
		if not workerRef then
			return nil
		end
		if clean.Workers[workerRef] ~= nil then
			if WorkerConfig.IsRoamingRole(clean.Workers[workerRef].RoleId) or assignedWorkers[workerRef] then
				return nil
			end
			return workerRef
		end
		if WorkerConfig.IsValidRole(workerRef) then
			return createMigratedWorker(workerRef)
		end
		return nil
	end

	for _, entry in relocateList do
		local isCustomPC = clean.CustomPCs[entry.ItemId] ~= nil
		local slotType: GridConfig.SlotType = if isCustomPC then "PC" else "Server"
		local targetSlot: number? = nil
		for _, candidateSlot in GridConfig.GetSlotsByType(slotType) do
			if clean.GridSlots[candidateSlot] == nil then
				targetSlot = candidateSlot
				break
			end
		end

		local workerRef = rawWorkersBySlot[entry.OldSlot]
		rawWorkersBySlot[entry.OldSlot] = nil
		local resolvedWorkerId = resolveWorkerId(workerRef)

		if targetSlot then
			clean.GridSlots[targetSlot] = entry.ItemId
			if isCustomPC and resolvedWorkerId then
				clean.SlotWorkers[targetSlot] = resolvedWorkerId
				assignedWorkers[resolvedWorkerId] = true
			end
		elseif not isCustomPC then
			clean.Inventory[entry.ItemId] = (clean.Inventory[entry.ItemId] or 0) + 1
		end
	end

	for slotIdx, workerRef in rawWorkersBySlot do
		local resolvedWorkerId = resolveWorkerId(workerRef)
		local placedId = clean.GridSlots[slotIdx]
		if resolvedWorkerId and placedId and clean.CustomPCs[placedId] ~= nil and clean.SlotWorkers[slotIdx] == nil then
			clean.SlotWorkers[slotIdx] = resolvedWorkerId
			assignedWorkers[resolvedWorkerId] = true
		end
	end

	local step = if isFiniteNumber(raw.OnboardingStep)
		then math.clamp(math.floor(raw.OnboardingStep), 1, 4)
		else 1
	if raw.OnboardingCompleted == true then
		step = math.max(step, 4)
	end
	local hasAnyPC = next(clean.CustomPCs) ~= nil
	if not hasAnyPC then
		for _, itemId in clean.GridSlots do
			if clean.CustomPCs[itemId] ~= nil then
				hasAnyPC = true
				break
			end
		end
	end
	if hasAnyPC then
		step = math.max(step, 2)
	end

	local minPcLvl = SkillTreeConfig.GetMinPCSlotLevelForGrid(clean.GridSlots)
	local minWorkerLvl = SkillTreeConfig.GetMinWorkerSlotLevelForCount(workerCount)
	local curWorkerLvl = math.max(SkillTreeConfig.GetLevel(clean.SkillLevels, "worker_slots"), minWorkerLvl)
	local curPcLvl = math.max(
		SkillTreeConfig.GetLevel(clean.SkillLevels, "pc_slots"),
		minPcLvl,
		if curWorkerLvl > 0 then 1 else 0
	)
	if curPcLvl > 0 then
		clean.SkillLevels.pc_slots = curPcLvl
	end
	if curWorkerLvl > 0 then
		clean.SkillLevels.worker_slots = curWorkerLvl
	end

	clean.NextWorkerSeq = nextSeq
	clean.OnboardingStep = step
	clean.OnboardingCompleted = step >= 4
	clean.SchemaVersion = SCHEMA_VERSION

	return clean
end

function DataService.Init()
	if playerStore then
		return
	end
	local ok, storeOrErr = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok then
		playerStore = storeOrErr :: DataStore
	else
		cloudAvailable = false
		warn("[DataService] Could not get DataStore:", storeOrErr)
	end
end

function DataService.RegisterActiveGetter(getter: (number) -> any)
	activeProfileGetter = getter
end

function DataService.MarkDirty(userId: number)
	if canSaveByUserId[userId] then
		dirtyUsers[userId] = true
	end
end

function DataService.LoadProfile(player: Player): (PersistedProfile, boolean, string?)
	local userId = player.UserId
	canSaveByUserId[userId] = false
	dirtyUsers[userId] = nil

	if not playerStore then
		DataService.Init()
	end
	if not playerStore then
		return createDefaultProfile(), false, "Saves unavailable this session"
	end

	local store = playerStore :: DataStore
	local key = getKey(userId)

	for attempt = 1, MAX_RETRIES do
		local lockConflict = false
		local loadedClean: PersistedProfile? = nil

		local ok, err = pcall(function()
			store:UpdateAsync(key, function(existing: any)
				local now = os.time()
				if typeof(existing) == "table" and typeof(existing.SessionLock) == "table" then
					local lock = existing.SessionLock
					if lock.JobId ~= nil and lock.JobId ~= SERVER_SESSION_ID and typeof(lock.Timestamp) == "number" and (now - lock.Timestamp) < SESSION_LOCK_TTL then
						lockConflict = true
						return nil
					end
				end

				local sanitized = DataService.SanitizeAndMigrate(existing)
				local payload = serializeForStore(sanitized)
				payload.SessionLock = {
					JobId = SERVER_SESSION_ID,
					Timestamp = now,
				}
				loadedClean = sanitized
				local rtbfIds = if userId > 0 then { userId } else {}
				return payload, rtbfIds
			end)
		end)

		if ok and not lockConflict and loadedClean then
			cloudAvailable = true
			canSaveByUserId[userId] = true
			return loadedClean :: PersistedProfile, true, nil
		end

		if not ok then
			local errStr = tostring(err)
			if isApiDisabledError(errStr) then
				cloudAvailable = false
				warn("[DataService] Studio API Services disabled or DataStore forbidden; using non-saving fallback:", errStr)
				return createDefaultProfile(), false, "Saves disabled (enable Studio API Services)"
			end
			warn(string.format("[DataService] Load attempt %d failed for %s: %s", attempt, player.Name, errStr))
		elseif lockConflict then
			warn(string.format("[DataService] Session lock active for %s (attempt %d/%d)", player.Name, attempt, MAX_RETRIES))
		end

		if attempt < MAX_RETRIES then
			task.wait(RETRY_BACKOFF[attempt])
		end
	end

	cloudAvailable = false
	warn("[DataService] Exhausted load retries for", player.Name, "— falling back to read-only defaults to protect cloud data")
	return createDefaultProfile(), false, "Could not load save — progress won't save this session"
end

function DataService.SaveProfile(userId: number, runtimeData: any, releaseLock: boolean): boolean
	if canSaveByUserId[userId] ~= true or not playerStore then
		return false
	end

	local store = playerStore :: DataStore
	local key = getKey(userId)
	local payloadSnapshot = serializeForStore(runtimeData)

	for attempt = 1, MAX_RETRIES do
		local lockLost = false
		local ok, err = pcall(function()
			store:UpdateAsync(key, function(existing: any)
				if typeof(existing) == "table" and typeof(existing.SessionLock) == "table" then
					local lock = existing.SessionLock
					if lock.JobId ~= nil and lock.JobId ~= SERVER_SESSION_ID then
						lockLost = true
						return nil
					end
				end

				local out = table.clone(payloadSnapshot)
				out.SessionLock = if releaseLock
					then nil
					else {
						JobId = SERVER_SESSION_ID,
						Timestamp = os.time(),
					}
				local rtbfIds = if userId > 0 then { userId } else {}
				return out, rtbfIds
			end)
		end)

		if lockLost then
			warn("[DataService] Session lock lost for userId", userId, "— aborting save to prevent overwrite")
			canSaveByUserId[userId] = false
			dirtyUsers[userId] = nil
			return false
		end

		if ok then
			dirtyUsers[userId] = nil
			if releaseLock then
				canSaveByUserId[userId] = nil
			end
			return true
		end

		warn(string.format("[DataService] Save attempt %d failed for userId %d: %s", attempt, userId, tostring(err)))
		if attempt < MAX_RETRIES then
			task.wait(RETRY_BACKOFF[attempt])
		end
	end

	return false
end

function DataService.StartAutosave()
	if autosaveStarted then
		return
	end
	autosaveStarted = true

	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL)
			if not activeProfileGetter then
				continue
			end
			local toSave: { number } = {}
			for userId in dirtyUsers do
				if canSaveByUserId[userId] then
					table.insert(toSave, userId)
				end
			end
			for _, userId in toSave do
				local runtimeData = activeProfileGetter(userId)
				if runtimeData then
					DataService.SaveProfile(userId, runtimeData, false)
					task.wait(0.2)
				end
			end
		end
	end)
end

function DataService.BindShutdown()
	if shutdownBound then
		return
	end
	shutdownBound = true

	game:BindToClose(function()
		if not activeProfileGetter then
			return
		end
		local userIds: { number } = {}
		for userId, allowed in canSaveByUserId do
			if allowed then
				table.insert(userIds, userId)
			end
		end
		if #userIds == 0 then
			return
		end

		local remaining = #userIds
		for _, userId in userIds do
			task.spawn(function()
				local runtimeData = activeProfileGetter(userId)
				if runtimeData then
					DataService.SaveProfile(userId, runtimeData, true)
				end
				remaining -= 1
			end)
		end

		local timeout = if RunService:IsStudio() then 4 else 20
		local deadline = os.clock() + timeout
		while remaining > 0 and os.clock() < deadline do
			task.wait(0.05)
		end
	end)
end

function DataService.GetDiagnostics(): { [string]: any }
	local loadedCount = 0
	for _, allowed in canSaveByUserId do
		if allowed then
			loadedCount += 1
		end
	end
	local dirtyCount = 0
	for _ in dirtyUsers do
		dirtyCount += 1
	end
	return {
		CloudAvailable = cloudAvailable,
		LoadedCount = loadedCount,
		DirtyCount = dirtyCount,
		SessionId = SERVER_SESSION_ID,
	}
end

return DataService