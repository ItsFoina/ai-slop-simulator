--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local ItemCatalog = require(ReplicatedStorage.Shared.ItemCatalog)
local GridConfig = require(ReplicatedStorage.Shared.GridConfig)
local WorkerConfig = require(ReplicatedStorage.Shared.WorkerConfig)
local RebirthConfig = require(ReplicatedStorage.Shared.RebirthConfig)
local PCPartCatalog = require(ReplicatedStorage.Shared.PCPartCatalog)
local OverclockConfig = require(ReplicatedStorage.Shared.OverclockConfig)
local LLMConfig = require(ReplicatedStorage.Shared.LLMConfig)
local SkillTreeConfig = require(ReplicatedStorage.Shared.SkillTreeConfig)
local PotionConfig = require(ReplicatedStorage.Shared.PotionConfig)
local QuestConfig = require(ReplicatedStorage.Shared.QuestConfig)
local AchievementConfig = require(ReplicatedStorage.Shared.AchievementConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local PlotService = require(script.Parent.PlotService)
local GridService = require(script.Parent.GridService)
local DataService = require(script.Parent.DataService)
local TrendService = require(script.Parent.TrendService)
local PCWorkService = require(script.Parent.PCWorkService)
local WorkerService = require(script.Parent.WorkerService)
local PCBuilderService = require(script.Parent.PCBuilderService)
local RoamingStaffService = require(script.Parent.RoamingStaffService)
local PotionService = require(script.Parent.PotionService)
local QuestService = require(script.Parent.QuestService)

export type PlayerProfile = {
	UserId: number,
	Cash: number,
	Slop: number,
	MaxSlop: number,
	SlopPerSecond: number,
	TrendMultiplier: number,
	Rebirths: number,
	OverclockMode: OverclockConfig.OverclockMode,
	LLMLevel: number,
	SkillLevels: { [string]: number },
	BrokenSlots: { [number]: boolean },
	ClaimedMilestones: { [string]: boolean },
	OnboardingStep: number,
	PlotName: string,
	GridSlots: { [number]: string },
	SlotWorkers: { [number]: string },
	Workers: { [string]: WorkerConfig.WorkerRecord },
	NextWorkerSeq: number,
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
	LastUploadTime: number,
	LastTeleportTime: number,
	LastActionTime: number,
	ActionLocked: boolean,
}

local ACTION_COOLDOWN = 0.25
local UPLOAD_COOLDOWN = 2.0
local TELEPORT_COOLDOWN = 1.5

local EconomyService = {}

local profiles: { [number]: PlayerProfile } = {}
local loadingUsers: { [number]: boolean } = {}
local removingUsers: { [number]: boolean } = {}
local started = false

local function cloneCustomPCs(src: { [string]: PCPartCatalog.CustomPCRecord }): { [string]: PCPartCatalog.CustomPCRecord }
	local out: { [string]: PCPartCatalog.CustomPCRecord } = {}
	for pcId, rec in src do
		out[pcId] = {
			Id = rec.Id,
			Name = rec.Name,
			Parts = table.clone(rec.Parts) :: PCPartCatalog.PCBuildSlots,
		}
	end
	return out
end

local function isCustomPC(profile: PlayerProfile, itemId: any): boolean
	return PCPartCatalog.GetCustomPC(profile.CustomPCs, itemId) ~= nil
end

local function isCustomPCPlacedAnywhere(profile: PlayerProfile, pcId: string): boolean
	for _, slotItemId in profile.GridSlots do
		if slotItemId == pcId then
			return true
		end
	end
	return false
end

local function buildSnapshot(profile: PlayerProfile): { [string]: any }
	local serializedGrid: { [string]: string } = {}
	for slotIndex, itemId in profile.GridSlots do
		serializedGrid[tostring(slotIndex)] = itemId
	end
	local serializedWorkers: { [string]: string } = {}
	for slotIndex, workerId in profile.SlotWorkers do
		serializedWorkers[tostring(slotIndex)] = workerId
	end
	local serializedRoster: { [string]: WorkerConfig.WorkerRecord } = {}
	for wId, rec in profile.Workers do
		serializedRoster[wId] = table.clone(rec)
	end
	local serializedBroken: { [string]: boolean } = {}
	for slotIndex, broken in profile.BrokenSlots do
		if broken == true then
			serializedBroken[tostring(slotIndex)] = true
		end
	end
	local llmTier = LLMConfig.GetTier(profile.LLMLevel)
	local skillLevels = SkillTreeConfig.SanitizeLevels(profile.SkillLevels)
	return {
		Ready = true,
		Cash = profile.Cash,
		Slop = profile.Slop,
		MaxSlop = profile.MaxSlop,
		SlopPerSecond = profile.SlopPerSecond,
		TrendMultiplier = TrendService.GetMultiplier(),
		Rebirths = profile.Rebirths,
		RebirthMultiplier = RebirthConfig.GetMoneyMultiplier(profile.Rebirths),
		NextRebirthCost = RebirthConfig.GetRebirthCost(profile.Rebirths),
		OverclockMode = profile.OverclockMode,
		LLMLevel = llmTier.Level,
		LLMName = llmTier.Name,
		LLMValueMultiplier = llmTier.ValueMultiplier,
		LLMSlopMultiplier = LLMConfig.GetSlopMultiplier(llmTier.Level),
		SkillLevels = skillLevels,
		SkillMoneyMultiplier = SkillTreeConfig.GetMoneyMultiplier(skillLevels),
		SkillSlopMultiplier = SkillTreeConfig.GetSlopMultiplier(skillLevels),
		SkillClickMultiplier = SkillTreeConfig.GetClickMultiplier(skillLevels),
		SkillStorageMultiplier = SkillTreeConfig.GetStorageMultiplier(skillLevels),
		SkillSpeedMultiplier = SkillTreeConfig.GetSpeedMultiplier(skillLevels),
		MaxPCSlots = SkillTreeConfig.GetMaxPCSlots(skillLevels),
		MaxWorkers = SkillTreeConfig.GetMaxWorkers(skillLevels),
		BrokenSlots = serializedBroken,
		ClaimedMilestones = table.clone(profile.ClaimedMilestones),
		OnboardingStep = profile.OnboardingStep,
		PlotName = profile.PlotName,
		GridSlots = serializedGrid,
		SlotWorkers = serializedWorkers,
		Workers = serializedRoster,
		NextWorkerSeq = profile.NextWorkerSeq,
		Inventory = table.clone(profile.Inventory),
		PartInventory = table.clone(profile.PartInventory),
		PotionInventory = table.clone(profile.PotionInventory),
		ActivePotions = PotionService.SerializeActivePotionsForClient(profile, workspace:GetServerTimeNow()),
		PotionCashMultiplier = PotionConfig.GetCashMultiplier(profile.ActivePotions),
		PotionSlopMultiplier = PotionConfig.GetSlopMultiplier(profile.ActivePotions),
		PotionSpeedMultiplier = PotionConfig.GetSpeedMakerProductionMultiplier(profile.ActivePotions),
		PotionLuckMultiplier = PotionConfig.GetLuckMultiplier(profile.ActivePotions),
		AchievementCashMultiplier = AchievementConfig.GetCashMultiplier(profile.Achievements),
		Missions = QuestService.BuildSnapshot(profile, workspace:GetServerTimeNow(), profile.UserId),
		CustomPCs = cloneCustomPCs(profile.CustomPCs),
		NextPCSeq = profile.NextPCSeq,
		WorkbenchPC = {
			EditingPCId = profile.WorkbenchPC.EditingPCId,
			EditingName = profile.WorkbenchPC.EditingName,
			Parts = table.clone(profile.WorkbenchPC.Parts) :: PCPartCatalog.PCBuildSlots,
		},
		UploadCooldownEndsAt = if profile.LastUploadTime > 0 then (profile.LastUploadTime + UPLOAD_COOLDOWN) else 0,
	}
end

local function updateLeaderstats(player: Player, profile: PlayerProfile)
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		return
	end
	local cashVal = leaderstats:FindFirstChild("Cash")
	if cashVal and cashVal:IsA("IntValue") then
		cashVal.Value = math.floor(profile.Cash)
	end
	local slopRateVal = leaderstats:FindFirstChild("Slop/s")
	if slopRateVal and slopRateVal:IsA("NumberValue") then
		slopRateVal.Value = profile.SlopPerSecond
	end
	local rebirthVal = leaderstats:FindFirstChild("Rebirths")
	if rebirthVal and rebirthVal:IsA("IntValue") then
		rebirthVal.Value = math.floor(profile.Rebirths)
	end
end

local function syncPlayer(player: Player, profile: PlayerProfile)
	Remotes.StateSync:FireClient(player, buildSnapshot(profile))
end

local function recordQuestEvent(
	player: Player,
	profile: PlayerProfile,
	eventType: QuestConfig.QuestEventType,
	amountOpt: number?
)
	local changed, newlyCompleted = QuestService.RecordEvent(profile, profile.UserId, eventType, amountOpt)
	if changed then
		DataService.MarkDirty(player.UserId)
	end
	for _, def in newlyCompleted do
		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Toast",
			Message = "Daily Quest Ready: " .. def.Title .. "! Claim in MISSIONS [M]",
			IsError = false,
		})
	end
end

local function applyWalkSpeedToCharacter(character: Model, walkSpeed: number)
	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = walkSpeed
		return
	end
	task.spawn(function()
		local loaded = character:WaitForChild("Humanoid", 3)
		if loaded and loaded:IsA("Humanoid") then
			loaded.WalkSpeed = walkSpeed
		end
	end)
end

function EconomyService.ApplyPlayerSkillSpeed(player: Player, characterOpt: Model?)
	local profile = profiles[player.UserId]
	if not profile then
		return
	end
	local char = characterOpt or player.Character
	if char then
		local walkSpeed = math.min(
			48,
			SkillTreeConfig.GetWalkSpeed(profile.SkillLevels) * PotionConfig.GetWalkSpeedMultiplier(profile.ActivePotions)
		)
		applyWalkSpeedToCharacter(char, walkSpeed)
	end
end

local function refreshProductionAndSync(player: Player, profile: PlayerProfile, updatePlotCash: boolean)
	local baseRate, maxSlop = GridService.ComputeProduction(
		profile.GridSlots,
		profile.SlotWorkers,
		profile.Workers,
		profile.CustomPCs,
		profile.OverclockMode,
		profile.BrokenSlots,
		profile.LLMLevel,
		profile.SkillLevels
	)
	local slopPerSec = math.floor(baseRate * PotionConfig.GetCombinedSlopMultiplier(profile.ActivePotions) * 100 + 0.5) / 100
	profile.SlopPerSecond = slopPerSec
	profile.MaxSlop = maxSlop
	profile.Slop = math.min(profile.Slop, maxSlop)

	DataService.MarkDirty(player.UserId)
	updateLeaderstats(player, profile)
	if updatePlotCash then
		PlotService.UpdatePlotCash(player, profile.Cash)
	end
	syncPlayer(player, profile)
end

local function isPlayerNearOperatorDesk(player: Player): boolean
	local plot = PlotService.GetPlayerPlot(player)
	if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
		return false
	end
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not hrp or not hrp:IsA("BasePart") then
		return false
	end
	local building = plot:FindFirstChild("Building")
	local opDesk = if building then building:FindFirstChild("OperatorDesk") else nil
	if not opDesk or not opDesk:IsA("Model") then
		return false
	end
	local target = opDesk:FindFirstChild("PromptAnchor") or opDesk.PrimaryPart
	if target and target:IsA("BasePart") then
		return (hrp.Position - target.Position).Magnitude <= OverclockConfig.MaxOperatorDistance
	end
	return (hrp.Position - opDesk:GetPivot().Position).Magnitude <= OverclockConfig.MaxOperatorDistance
end

local function isPlayerNearSlot(player: Player, slotIndex: number): boolean
	local plot = PlotService.GetPlayerPlot(player)
	if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
		return false
	end
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not hrp or not hrp:IsA("BasePart") then
		return false
	end
	local slotPart = PlotService.GetSlotPart(plot, slotIndex)
	if not slotPart then
		return false
	end
	return (hrp.Position - slotPart.Position).Magnitude <= OverclockConfig.MaxRepairDistance
end

local function getScaledRepairHold(baseSeconds: number, minSeconds: number, skillLevels: { [string]: number }?): number
	local mult = SkillTreeConfig.GetRepairDurationMultiplier(skillLevels)
	return math.max(minSeconds, math.floor(baseSeconds * mult * 100 + 0.5) / 100)
end

local function triggerPCFault(
	player: Player?,
	userId: number,
	profile: PlayerProfile,
	plot: Model?,
	slotIndex: number
): boolean
	if not isCustomPC(profile, profile.GridSlots[slotIndex]) then
		return false
	end
	if profile.BrokenSlots[slotIndex] == true then
		return false
	end
	profile.BrokenSlots[slotIndex] = true
	PCWorkService.ForceExitSlot(userId, slotIndex)
	if plot then
		GridService.SetSlotFaultVisual(
			plot,
			slotIndex,
			true,
			"Broken VGA",
			"Repair GPU",
			getScaledRepairHold(OverclockConfig.PlayerRepairHoldSeconds, 0.4, profile.SkillLevels)
		)
	end
	if player then
		refreshProductionAndSync(player, profile, false)
		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Toast",
			Message = "VGA overheated on Slot " .. tostring(slotIndex) .. "! Hold [E] to repair!",
			IsError = true,
		})
	end
	return true
end

local function triggerServerFault(
	player: Player?,
	userId: number,
	profile: PlayerProfile,
	plot: Model?,
	slotIndex: number
): boolean
	local itemId = profile.GridSlots[slotIndex]
	if not ItemCatalog.IsServer(itemId) then
		return false
	end
	if profile.BrokenSlots[slotIndex] == true then
		return false
	end
	profile.BrokenSlots[slotIndex] = true
	if plot then
		GridService.SetSlotFaultVisual(
			plot,
			slotIndex,
			true,
			"Server Fault",
			"Maintain Server",
			getScaledRepairHold(OverclockConfig.PlayerServerMaintainHoldSeconds, 0.5, profile.SkillLevels),
			"SERVER DOWN!"
		)
	end
	if player then
		refreshProductionAndSync(player, profile, false)
		PCWorkService.RefreshSessionStats(player)
		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Toast",
			Message = "Server fault on Slot " .. tostring(slotIndex) .. "! Hold [E] to maintain!",
			IsError = true,
		})
	else
		DataService.MarkDirty(userId)
	end
	return true
end

function EconomyService.ApplyManualClick(player: Player, slotIndex: number): (boolean, number, boolean, string?)
	local profile = profiles[player.UserId]
	if not profile then
		return false, 0, false, "Profile is still loading"
	end
	local itemId = profile.GridSlots[slotIndex]
	if not isCustomPC(profile, itemId) then
		return false, 0, false, "No PC on this slot"
	end
	if profile.BrokenSlots[slotIndex] == true then
		return false, 0, false, "VGA is broken! Repair this PC first!"
	end
	if profile.SlotWorkers[slotIndex] ~= nil then
		return false, 0, false, "PC is automated by a Worker"
	end
	if profile.Slop >= profile.MaxSlop then
		Remotes.FeedbackEvent:FireClient(player, {
			Type = "WorkFull",
			SlotIndex = slotIndex,
		})
		return false, 0, true, "Storage is full! Press UPLOAD"
	end

	local baseGain = GridConfig.ComputeSlotManualClick(
		profile.GridSlots,
		profile.SlotWorkers,
		slotIndex,
		profile.CustomPCs,
		profile.OverclockMode,
		profile.BrokenSlots,
		profile.LLMLevel,
		profile.SkillLevels
	)
	local gain = math.floor(baseGain * PotionConfig.GetCombinedSlopMultiplier(profile.ActivePotions) * 100 + 0.5) / 100
	if gain <= 0 then
		return false, 0, false, "Cannot work on this PC"
	end

	local nextSlop = math.min(profile.MaxSlop, profile.Slop + gain)
	local gained = nextSlop - profile.Slop
	profile.Slop = nextSlop

	DataService.MarkDirty(player.UserId)
	syncPlayer(player, profile)
	local isFull = profile.Slop >= profile.MaxSlop
	Remotes.FeedbackEvent:FireClient(player, {
		Type = "ManualWork",
		Amount = gained,
		SlotIndex = slotIndex,
		IsFull = isFull,
	})

	local breakRiskMult = SkillTreeConfig.GetBreakChanceMultiplier(profile.SkillLevels)
	if profile.OverclockMode ~= "Off" then
		local tier = OverclockConfig.GetTier(profile.OverclockMode)
		if tier and math.random() < (tier.BreakChancePerTick * OverclockConfig.ManualClickBreakMultiplier * breakRiskMult) then
			triggerPCFault(player, player.UserId, profile, PlotService.GetPlayerPlot(player), slotIndex)
		end
	end

	local serverBreakChance = OverclockConfig.GetServerBreakChance(profile.OverclockMode) * 0.25 * breakRiskMult
	if serverBreakChance > 0 then
		for _, srvIdx in GridConfig.GetSlotsByType("Server") do
			local srvId = profile.GridSlots[srvIdx]
			if srvId and ItemCatalog.IsServer(srvId) and not profile.BrokenSlots[srvIdx] then
				if math.random() < serverBreakChance then
					triggerServerFault(player, player.UserId, profile, PlotService.GetPlayerPlot(player), srvIdx)
					break
				end
			end
		end
	end

	return true, gained, isFull, nil
end

local function withPlayerLock(player: Player, fn: (PlayerProfile) -> { [string]: any }): { [string]: any }
	local profile = profiles[player.UserId]
	if not profile then
		return { Success = false, Message = "Profile is still loading" }
	end

	local now = os.clock()
	if (now - profile.LastActionTime) < ACTION_COOLDOWN then
		return { Success = false, Message = "Please wait a moment" }
	end
	if profile.ActionLocked then
		return { Success = false, Message = "Action in progress" }
	end

	profile.ActionLocked = true
	profile.LastActionTime = now

	local ok, result = pcall(fn, profile)
	profile.ActionLocked = false

	if not ok then
		warn("[EconomyService] Action error for", player.Name, result)
		return { Success = false, Message = "Server error, please retry" }
	end
	return result
end

local function isPlayerNearTownStation(player: Player, stationModelName: string): boolean
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not hrp or not hrp:IsA("BasePart") then
		return false
	end

	local wb = workspace:FindFirstChild("WorldBlockout")
	local hub = if wb then wb:FindFirstChild("CentralHub") else nil
	local shell = if hub then hub:FindFirstChild("ShopBuildingShell") else nil
	if not hub then
		return false
	end

	local station = if shell then shell:FindFirstChild(stationModelName) else nil
	if not station then
		station = hub:FindFirstChild(stationModelName)
	end
	local targetPart: BasePart? = nil
	if station and station:IsA("Model") then
		local desk = station.PrimaryPart or station:FindFirstChild("Desk")
		if desk and desk:IsA("BasePart") then
			targetPart = desk
		end
	end
	if targetPart then
		return (hrp.Position - targetPart.Position).Magnitude <= 28
	end

	if stationModelName == "PotionShopCounter" then
		return false
	end

	local shopFloor = if shell then shell:FindFirstChild("ShopFloor") else nil
	if shopFloor and shopFloor:IsA("BasePart") then
		return (hrp.Position - shopFloor.Position).Magnitude <= 36
	end
	return false
end

function EconomyService.HandleStarterPlace(_player: Player): { [string]: any }
	return {
		Success = false,
		Code = "DEPRECATED_STARTER",
		Message = "Build your first PC at the Workstation next door!",
	}
end

function EconomyService.HandleUpload(player: Player): { [string]: any }
	return withPlayerLock(player, function(profile)
		local plot = PlotService.GetPlayerPlot(player)
		if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
			return { Success = false, Code = "NO_PLOT", Message = "You do not own this office" }
		end

		local building = plot:FindFirstChild("Building")
		local uploadPad = if building then building:FindFirstChild("UploadPad") else nil
		if not uploadPad or not uploadPad:IsA("BasePart") then
			return { Success = false, Code = "NO_PAD", Message = "Upload Pad not ready yet" }
		end

		local char = player.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if not hrp or not hrp:IsA("BasePart") then
			return { Success = false, Code = "NOT_ON_PAD", Message = "Step on your office Upload Pad!" }
		end

		local dx = hrp.Position.X - uploadPad.Position.X
		local dz = hrp.Position.Z - uploadPad.Position.Z
		local dy = math.abs(hrp.Position.Y - uploadPad.Position.Y)
		if math.sqrt(dx * dx + dz * dz) > 7.5 or dy > 8 then
			return { Success = false, Code = "NOT_ON_PAD", Message = "Step on your office Upload Pad!" }
		end

		local serverNow = workspace:GetServerTimeNow()
		if profile.LastUploadTime > 0 then
			local remaining = (profile.LastUploadTime + UPLOAD_COOLDOWN) - serverNow
			if remaining > 0.01 then
				return {
					Success = false,
					Code = "COOLDOWN",
					Remaining = remaining,
					CooldownEndsAt = profile.LastUploadTime + UPLOAD_COOLDOWN,
					Message = string.format("Upload cooldown: %.1fs", remaining),
				}
			end
		end

		if profile.Slop < 1 then
			return { Success = false, Code = "NO_SLOP", Message = "Use a PC or hire a Worker to make Slop" }
		end

		local activeMultiplier = TrendService.GetMultiplier()
		local rebirthMult = RebirthConfig.GetMoneyMultiplier(profile.Rebirths)
		local llmValueMult = LLMConfig.GetValueMultiplier(profile.LLMLevel)
		local skillMoneyMult = SkillTreeConfig.GetMoneyMultiplier(profile.SkillLevels)
		local potionCashMult = PotionConfig.GetCashMultiplier(profile.ActivePotions)
		local achCashMult = AchievementConfig.GetCashMultiplier(profile.Achievements)
		local totalMultiplier = activeMultiplier * rebirthMult * llmValueMult * skillMoneyMult * potionCashMult * achCashMult
		profile.TrendMultiplier = activeMultiplier
		local payout = math.floor(profile.Slop * totalMultiplier)
		profile.Slop = 0
		profile.Cash += payout
		profile.LastUploadTime = serverNow
		if profile.OnboardingStep == 2 then
			profile.OnboardingStep = 3
		end

		QuestService.RecordAchievementStat(profile, "TotalUploads", 1)
		recordQuestEvent(player, profile, "Upload", 1)
		DataService.MarkDirty(player.UserId)
		updateLeaderstats(player, profile)
		PlotService.UpdatePlotCash(player, profile.Cash)
		syncPlayer(player, profile)
		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Upload",
			Amount = payout,
			Multiplier = totalMultiplier,
			AtUploadPad = true,
			SlotIndex = 1,
		})

		return {
			Success = true,
			Payout = payout,
			Multiplier = totalMultiplier,
			CooldownEndsAt = serverNow + UPLOAD_COOLDOWN,
			State = buildSnapshot(profile),
		}
	end)
end

function EconomyService.HandleBuyItem(player: Player, itemId: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid purchase request" }
		end
		if typeof(itemId) ~= "string" or #itemId == 0 or #itemId > 40 then
			return { Success = false, Code = "INVALID_ITEM", Message = "Invalid item" }
		end

		local itemDef = ItemCatalog.GetItem(itemId)
		if not itemDef or typeof(itemDef.Price) ~= "number" or itemDef.Price <= 0 then
			return { Success = false, Code = "UNKNOWN_ITEM", Message = "Unknown item" }
		end
		if not ItemCatalog.IsServer(itemDef.Id) then
			return {
				Success = false,
				Code = "DEPRECATED_PC",
				Message = "Buy PC Parts and build PCs at your Workstation!",
			}
		end

		local stationName = "ServerShopCounter"
		if not isPlayerNearTownStation(player, stationName) then
			return { Success = false, Code = "TOO_FAR", Message = "Walk to the Town Shop Hub to buy!" }
		end

		if profile.Cash < itemDef.Price then
			local missing = itemDef.Price - profile.Cash
			return {
				Success = false,
				Code = "INSUFFICIENT_CASH",
				Missing = missing,
				Message = "Need " .. ItemCatalog.FormatNumber(missing) .. " more Cash",
			}
		end

		profile.Cash -= itemDef.Price
		local newCount = (profile.Inventory[itemDef.Id] or 0) + 1
		profile.Inventory[itemDef.Id] = newCount

		recordQuestEvent(player, profile, "BuyHardware", 1)
		DataService.MarkDirty(player.UserId)
		updateLeaderstats(player, profile)
		PlotService.UpdatePlotCash(player, profile.Cash)
		syncPlayer(player, profile)

		return {
			Success = true,
			ItemId = itemDef.Id,
			NewCount = newCount,
			State = buildSnapshot(profile),
		}
	end)
end

function EconomyService.HandleBuyPCPart(player: Player, partId: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid purchase request" }
		end
		if not isPlayerNearTownStation(player, "PCShopCounter") then
			return {
				Success = false,
				Code = "TOO_FAR",
				Message = "Walk to PC Parts Store at Town Shop Hub!",
			}
		end

		local ok, errCode, def, newCount, errMsg = PCBuilderService.BuyPart(profile, partId)
		if not ok or not def then
			return {
				Success = false,
				Code = errCode,
				Message = errMsg or "Could not buy PC part",
			}
		end

		if profile.OnboardingStep == 3 then
			profile.OnboardingStep = 4
		end

		recordQuestEvent(player, profile, "BuyHardware", 1)
		DataService.MarkDirty(player.UserId)
		updateLeaderstats(player, profile)
		PlotService.UpdatePlotCash(player, profile.Cash)
		syncPlayer(player, profile)

		return {
			Success = true,
			PartId = def.Id,
			NewCount = newCount,
			State = buildSnapshot(profile),
		}
	end)
end

local function isPlayerNearOwnWorkstation(player: Player): boolean
	local plot = PlotService.GetPlayerPlot(player)
	if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
		return false
	end
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not hrp or not hrp:IsA("BasePart") then
		return false
	end
	local ws = plot:FindFirstChild("Workstation")
	if not ws or not ws:IsA("Model") then
		return false
	end
	local buildDesk = ws:FindFirstChild("BuildDesk")
	local caseAnchor = if buildDesk then buildDesk:FindFirstChild("CaseAnchor") else nil
	local targetPos = if caseAnchor and caseAnchor:IsA("BasePart")
		then caseAnchor.Position
		else ws:GetPivot().Position
	return (hrp.Position - targetPos).Magnitude <= 26
end

function EconomyService.HandleWorkbenchInstall(player: Player, partId: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid install request" }
		end
		if not isPlayerNearOwnWorkstation(player) then
			return { Success = false, Code = "TOO_FAR", Message = "Walk to your Workstation desk first!" }
		end

		local ok, errCode, def, errMsg = PCBuilderService.InstallPart(profile, partId)
		if not ok or not def then
			return { Success = false, Code = errCode, Message = errMsg or "Could not install part" }
		end

		DataService.MarkDirty(player.UserId)
		syncPlayer(player, profile)
		return {
			Success = true,
			PartId = def.Id,
			Category = def.Category,
			State = buildSnapshot(profile),
		}
	end)
end

function EconomyService.HandleWorkbenchRemove(player: Player, category: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid remove request" }
		end
		if not isPlayerNearOwnWorkstation(player) then
			return { Success = false, Code = "TOO_FAR", Message = "Walk to your Workstation desk first!" }
		end

		local ok, errCode, removedIds, errMsg = PCBuilderService.RemovePart(profile, category)
		if not ok then
			return { Success = false, Code = errCode, Message = errMsg or "Could not remove part" }
		end

		DataService.MarkDirty(player.UserId)
		syncPlayer(player, profile)
		return {
			Success = true,
			RemovedIds = removedIds,
			State = buildSnapshot(profile),
		}
	end)
end

function EconomyService.HandleWorkbenchFinish(player: Player, customName: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid finish request" }
		end
		if not isPlayerNearOwnWorkstation(player) then
			return { Success = false, Code = "TOO_FAR", Message = "Walk to your Workstation desk first!" }
		end

		local ok, errCode, record, isUpdate, errMsg = PCBuilderService.FinishBuild(profile, customName, player.UserId)
		if not ok or not record then
			return { Success = false, Code = errCode, Message = errMsg or "PC build is incomplete" }
		end

		if profile.OnboardingStep == 1 then
			profile.OnboardingStep = 2
		elseif profile.OnboardingStep == 3 then
			profile.OnboardingStep = 4
		end

		QuestService.RecordAchievementStat(profile, "TotalPCBuilds", 1)
		recordQuestEvent(player, profile, "FinishPC", 1)
		DataService.MarkDirty(player.UserId)
		syncPlayer(player, profile)

		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Toast",
			Message = (if isUpdate then "Updated " else "Built ") .. record.Name .. "!",
			IsError = false,
		})

		return {
			Success = true,
			PCId = record.Id,
			Name = record.Name,
			IsUpdate = isUpdate == true,
			State = buildSnapshot(profile),
		}
	end)
end

function EconomyService.HandleWorkbenchLoadPC(player: Player, pcId: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid load request" }
		end
		if not isPlayerNearOwnWorkstation(player) then
			return { Success = false, Code = "TOO_FAR", Message = "Walk to your Workstation desk first!" }
		end

		local ok, errCode, record, errMsg = PCBuilderService.LoadPCForEdit(profile, pcId)
		if not ok or not record then
			return { Success = false, Code = errCode, Message = errMsg or "Could not load PC" }
		end

		DataService.MarkDirty(player.UserId)
		syncPlayer(player, profile)

		return {
			Success = true,
			PCId = record.Id,
			Name = record.Name,
			State = buildSnapshot(profile),
		}
	end)
end

function EconomyService.HandlePlaceItem(player: Player, itemId: any, slotIndex: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid placement request" }
		end
		if typeof(itemId) ~= "string" then
			return { Success = false, Code = "INVALID_ITEM", Message = "Unknown item" }
		end

		local customPC = PCPartCatalog.GetCustomPC(profile.CustomPCs, itemId)
		local serverDef = if not customPC then ItemCatalog.GetItem(itemId) else nil
		if not customPC and (not serverDef or not ItemCatalog.IsServer(serverDef.Id)) then
			return { Success = false, Code = "INVALID_ITEM", Message = "Unknown item" }
		end

		if not GridConfig.IsValidSlot(slotIndex) then
			return { Success = false, Code = "INVALID_SLOT", Message = "Invalid slot" }
		end
		if not GridConfig.CanSlotAcceptItem(slotIndex, itemId, profile.CustomPCs) then
			return {
				Success = false,
				Code = "WRONG_SLOT_TYPE",
				Message = if customPC
					then "Place PCs on side-wall PC slots"
					else "Place Servers on center Server slots",
			}
		end
		if not SkillTreeConfig.IsSlotUnlocked(slotIndex, profile.SkillLevels) then
			return {
				Success = false,
				Code = "SLOT_LOCKED",
				Message = string.format(
					"Slot locked! Unlock PC Slot Expansion Lv.%d in SKILLS [K].",
					SkillTreeConfig.GetRequiredPCSlotLevel(slotIndex)
				),
			}
		end

		local plot = PlotService.GetPlayerPlot(player)
		if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
			return { Success = false, Code = "NO_PLOT", Message = "You do not own this office" }
		end

		if profile.GridSlots[slotIndex] ~= nil then
			return { Success = false, Code = "SLOT_OCCUPIED", Message = "Tile occupied — tap Move/Store" }
		end

		if customPC then
			if isCustomPCPlacedAnywhere(profile, itemId) then
				return { Success = false, Code = "ALREADY_PLACED", Message = "This PC is already placed in your office!" }
			end
		else
			local owned = profile.Inventory[itemId] or 0
			if owned < 1 then
				return { Success = false, Code = "NOT_OWNED", Message = "Item not in Inventory" }
			end
			if owned - 1 <= 0 then
				profile.Inventory[itemId] = nil
			else
				profile.Inventory[itemId] = owned - 1
			end
		end

		profile.GridSlots[slotIndex] = itemId
		if customPC and profile.OnboardingStep < 2 then
			profile.OnboardingStep = 2
		end

		GridService.SpawnItemOnSlot(plot, slotIndex, itemId, nil, player.UserId, nil, customPC)
		PCWorkService.BindSlotPrompt(plot, slotIndex)
		refreshProductionAndSync(player, profile, false)
		PCWorkService.RefreshSessionStats(player)

		return { Success = true, State = buildSnapshot(profile) }
	end)
end

function EconomyService.HandleMoveItem(player: Player, fromSlot: any, toSlot: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid move request" }
		end
		if not GridConfig.IsValidSlot(fromSlot) or not GridConfig.IsValidSlot(toSlot) or fromSlot == toSlot then
			return { Success = false, Code = "INVALID_SLOT", Message = "Invalid move target" }
		end

		local plot = PlotService.GetPlayerPlot(player)
		if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
			return { Success = false, Code = "NO_PLOT", Message = "You do not own this office" }
		end

		local itemId = profile.GridSlots[fromSlot]
		if not itemId then
			return { Success = false, Code = "SOURCE_EMPTY", Message = "Nothing on source tile" }
		end
		local customPC = PCPartCatalog.GetCustomPC(profile.CustomPCs, itemId)
		if not GridConfig.CanSlotAcceptItem(toSlot, itemId, profile.CustomPCs) then
			return {
				Success = false,
				Code = "WRONG_SLOT_TYPE",
				Message = if customPC
					then "Move PCs to a side-wall PC slot"
					else "Move Servers to a center Server slot",
			}
		end
		if not SkillTreeConfig.IsSlotUnlocked(toSlot, profile.SkillLevels) then
			return {
				Success = false,
				Code = "SLOT_LOCKED",
				Message = string.format(
					"Target slot locked! Unlock PC Slot Expansion Lv.%d in SKILLS [K].",
					SkillTreeConfig.GetRequiredPCSlotLevel(toSlot)
				),
			}
		end
		if profile.GridSlots[toSlot] ~= nil then
			return { Success = false, Code = "SLOT_OCCUPIED", Message = "Target tile is occupied" }
		end

		PCWorkService.ForceExitSlot(player.UserId, fromSlot)

		local attachedWorkerId = profile.SlotWorkers[fromSlot]
		local attachedWorker = if attachedWorkerId then profile.Workers[attachedWorkerId] else nil
		local isBroken = profile.BrokenSlots[fromSlot] == true
		profile.GridSlots[fromSlot] = nil
		profile.GridSlots[toSlot] = itemId
		profile.SlotWorkers[fromSlot] = nil
		profile.SlotWorkers[toSlot] = if attachedWorker then attachedWorkerId else nil
		profile.BrokenSlots[fromSlot] = nil
		profile.BrokenSlots[toSlot] = if isBroken then true else nil

		GridService.RemoveItemOnSlot(plot, fromSlot)
		GridService.SpawnItemOnSlot(
			plot,
			toSlot,
			itemId,
			if attachedWorker then attachedWorker.RoleId else nil,
			player.UserId,
			if attachedWorker then WorkerService.FormatBadge(attachedWorker) else nil,
			customPC,
			isBroken
		)
		PCWorkService.BindSlotPrompt(plot, toSlot)

		refreshProductionAndSync(player, profile, false)
		PCWorkService.RefreshSessionStats(player)

		return { Success = true, State = buildSnapshot(profile) }
	end)
end

function EconomyService.HandleStoreItem(player: Player, slotIndex: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid store request" }
		end
		if not GridConfig.IsValidSlot(slotIndex) then
			return { Success = false, Code = "INVALID_SLOT", Message = "Invalid slot" }
		end

		local plot = PlotService.GetPlayerPlot(player)
		if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
			return { Success = false, Code = "NO_PLOT", Message = "You do not own this office" }
		end

		local itemId = profile.GridSlots[slotIndex]
		if not itemId then
			return { Success = false, Code = "SLOT_EMPTY", Message = "Tile is already empty" }
		end
		if profile.BrokenSlots[slotIndex] == true then
			local isServer = (GridConfig.GetSlotType(slotIndex) == "Server")
			return {
				Success = false,
				Code = if isServer then "SERVER_BROKEN" else "PC_BROKEN",
				Message = if isServer then "Maintain this broken Server before storing it!" else "Repair this broken PC before storing it!",
			}
		end

		PCWorkService.ForceExitSlot(player.UserId, slotIndex)

		profile.GridSlots[slotIndex] = nil
		if ItemCatalog.GetItem(itemId) ~= nil then
			profile.Inventory[itemId] = (profile.Inventory[itemId] or 0) + 1
		end
		profile.SlotWorkers[slotIndex] = nil
		profile.BrokenSlots[slotIndex] = nil

		GridService.RemoveItemOnSlot(plot, slotIndex)
		refreshProductionAndSync(player, profile, false)
		PCWorkService.RefreshSessionStats(player)

		return { Success = true, State = buildSnapshot(profile) }
	end)
end

function EconomyService.HandleSetOverclock(player: Player, mode: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid overclock request" }
		end
		if not OverclockConfig.IsValidMode(mode) then
			return { Success = false, Code = "INVALID_MODE", Message = "Invalid overclock mode" }
		end

		local plot = PlotService.GetPlayerPlot(player)
		if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
			return { Success = false, Code = "NO_PLOT", Message = "You do not own this office" }
		end
		if not isPlayerNearOperatorDesk(player) then
			return { Success = false, Code = "TOO_FAR", Message = "Walk to your Operator Desk first!" }
		end

		local validMode = mode :: OverclockConfig.OverclockMode
		profile.OverclockMode = validMode
		refreshProductionAndSync(player, profile, false)
		PCWorkService.RefreshSessionStats(player)

		local tier = OverclockConfig.GetTier(validMode)
		local tierName = if tier then tier.Name else validMode
		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Toast",
			Message = "Overclock set to " .. tierName .. "!",
			IsError = false,
		})

		return {
			Success = true,
			Mode = validMode,
			State = buildSnapshot(profile),
		}
	end)
end

function EconomyService.HandleUpgradeLLM(player: Player, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid LLM upgrade request" }
		end

		local plot = PlotService.GetPlayerPlot(player)
		if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
			return { Success = false, Code = "NO_PLOT", Message = "You do not own this office" }
		end
		if not isPlayerNearOperatorDesk(player) then
			return { Success = false, Code = "TOO_FAR", Message = "Walk to your Operator Desk first!" }
		end

		local nextTier = LLMConfig.GetNextTier(profile.LLMLevel)
		if not nextTier then
			return { Success = false, Code = "MAX_LEVEL", Message = "Company LLM is already at max tier!" }
		end

		if profile.Cash < nextTier.Cost then
			local missing = nextTier.Cost - profile.Cash
			return {
				Success = false,
				Code = "INSUFFICIENT_CASH",
				Missing = missing,
				Message = "Need " .. ItemCatalog.FormatNumber(missing) .. " more Cash",
			}
		end

		profile.Cash -= nextTier.Cost
		profile.LLMLevel = nextTier.Level
		recordQuestEvent(player, profile, "UpgradeTech", 1)
		refreshProductionAndSync(player, profile, true)
		PCWorkService.RefreshSessionStats(player)

		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Toast",
			Message = string.format("LLM Upgraded to %s! (x%.2f Cash/Slop)", nextTier.Name, nextTier.ValueMultiplier),
			IsError = false,
		})
		Remotes.FeedbackEvent:FireClient(player, {
			Type = "LLMUpgrade",
			Level = nextTier.Level,
			Name = nextTier.Name,
		})

		return {
			Success = true,
			Level = nextTier.Level,
			Name = nextTier.Name,
			State = buildSnapshot(profile),
		}
	end)
end

function EconomyService.HandleUpgradeSkill(player: Player, nodeId: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid skill upgrade request" }
		end
		if typeof(nodeId) ~= "string" then
			return { Success = false, Code = "INVALID_NODE", Message = "Invalid skill node" }
		end
		local node = SkillTreeConfig.GetNode(nodeId)
		if not node then
			return { Success = false, Code = "INVALID_NODE", Message = "Unknown skill node" }
		end
		if node.IsComingSoon == true then
			return { Success = false, Code = "COMING_SOON", Message = "Coming soon in a future update!" }
		end
		local curLevel = SkillTreeConfig.GetLevel(profile.SkillLevels, nodeId)
		if node.IsRoot == true or curLevel >= node.MaxLevel then
			return { Success = false, Code = "MAX_LEVEL", Message = "Skill is already at max level!" }
		end

		local reqMet, reqMsg = SkillTreeConfig.AreRequirementsMet(profile.SkillLevels, nodeId)
		if not reqMet then
			return {
				Success = false,
				Code = "REQUIREMENTS_NOT_MET",
				Message = reqMsg or "Unlock prerequisite skill first!",
			}
		end

		local cost = SkillTreeConfig.GetNextCost(profile.SkillLevels, nodeId)
		if not cost then
			return { Success = false, Code = "MAX_LEVEL", Message = "Skill is already at max level!" }
		end
		if profile.Cash < cost then
			local missing = cost - profile.Cash
			return {
				Success = false,
				Code = "INSUFFICIENT_CASH",
				Missing = missing,
				Message = "Need " .. ItemCatalog.FormatNumber(missing) .. " more Cash",
			}
		end

		profile.Cash -= cost
		local newLevel = curLevel + 1
		profile.SkillLevels[nodeId] = newLevel

		if node.Branch == "Mobility" then
			EconomyService.ApplyPlayerSkillSpeed(player)
		end
		recordQuestEvent(player, profile, "UpgradeTech", 1)
		refreshProductionAndSync(player, profile, true)
		PCWorkService.RefreshSessionStats(player)

		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Toast",
			Message = string.format("%s upgraded to Lv.%d! (%s)", node.Name, newLevel, node.FormatEffect(newLevel)),
			IsError = false,
		})
		Remotes.FeedbackEvent:FireClient(player, {
			Type = "SkillUpgrade",
			NodeId = nodeId,
			Name = node.Name,
			Level = newLevel,
		})

		return {
			Success = true,
			NodeId = nodeId,
			Level = newLevel,
			State = buildSnapshot(profile),
		}
	end)
end

function EconomyService.HandleBuyPotion(player: Player, potionId: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid potion purchase" }
		end
		if not isPlayerNearTownStation(player, "PotionShopCounter") then
			return {
				Success = false,
				Code = "TOO_FAR",
				Message = "Walk to the Potion Lab in Town Hub!",
			}
		end

		local ok, errCode, def, errMsg = PotionService.BuyPotion(profile, potionId)
		if not ok or not def then
			return {
				Success = false,
				Code = errCode,
				Message = errMsg or "Could not buy potion",
			}
		end

		if profile.OnboardingStep == 3 then
			profile.OnboardingStep = 4
		end

		DataService.MarkDirty(player.UserId)
		updateLeaderstats(player, profile)
		PlotService.UpdatePlotCash(player, profile.Cash)
		syncPlayer(player, profile)

		return {
			Success = true,
			PotionId = def.Id,
			NewCount = profile.PotionInventory[def.Id] or 0,
			State = buildSnapshot(profile),
		}
	end)
end

function EconomyService.HandleUsePotion(player: Player, potionId: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid potion request" }
		end

		local ok, errCode, def, errMsg = PotionService.UsePotion(profile, potionId)
		if not ok or not def then
			return {
				Success = false,
				Code = errCode,
				Message = errMsg or "Could not use potion",
			}
		end

		EconomyService.ApplyPlayerSkillSpeed(player)
		recordQuestEvent(player, profile, "UsePotion", 1)
		refreshProductionAndSync(player, profile, false)
		PCWorkService.RefreshSessionStats(player)

		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Toast",
			Message = "Activated " .. def.Name .. " (" .. def.StatLabel .. ")!",
			IsError = false,
		})

		return {
			Success = true,
			PotionId = def.Id,
			State = buildSnapshot(profile),
		}
	end)
end

function EconomyService.HandleTeleport(player: Player, target: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid teleport request" }
		end
		if target ~= "Base" and target ~= "Lobby" then
			return { Success = false, Code = "INVALID_TARGET", Message = "Invalid teleport destination" }
		end

		local serverNow = workspace:GetServerTimeNow()
		if profile.LastTeleportTime > 0 then
			local remaining = (profile.LastTeleportTime + TELEPORT_COOLDOWN) - serverNow
			if remaining > 0.01 then
				return {
					Success = false,
					Code = "COOLDOWN",
					Remaining = remaining,
					Message = string.format("Teleport cooldown: %.1fs", remaining),
				}
			end
		end

		PCWorkService.ForceExitPlayer(player)

		local ok: boolean, errMsg: string?
		if target == "Base" then
			ok, errMsg = PlotService.TeleportPlayerToBase(player)
		else
			ok, errMsg = PlotService.TeleportPlayerToLobby(player)
		end

		if not ok then
			return {
				Success = false,
				Code = "TELEPORT_FAILED",
				Message = errMsg or "Could not teleport right now",
			}
		end

		profile.LastTeleportTime = serverNow
		return {
			Success = true,
			Target = target,
		}
	end)
end

function EconomyService.HandleClaimDailyLogin(player: Player, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid claim request" }
		end

		local ok, errCode, def, cashAward, errMsg = QuestService.ClaimDailyLogin(profile)
		if not ok or not def or not cashAward then
			return {
				Success = false,
				Code = errCode,
				Message = errMsg or "Could not claim daily reward",
			}
		end

		DataService.MarkDirty(player.UserId)
		updateLeaderstats(player, profile)
		PlotService.UpdatePlotCash(player, profile.Cash)
		syncPlayer(player, profile)

		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Toast",
			Message = string.format("Claimed Day %d Reward! +%s Cash", def.Day, ItemCatalog.FormatNumber(cashAward)),
			IsError = false,
		})

		return {
			Success = true,
			Day = def.Day,
			CashAwarded = cashAward,
			State = buildSnapshot(profile),
		}
	end)
end

function EconomyService.HandleClaimDailyQuest(player: Player, questId: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid quest claim request" }
		end
		if typeof(questId) ~= "string" or #questId == 0 or #questId > 40 then
			return { Success = false, Code = "INVALID_QUEST", Message = "Invalid quest ID" }
		end

		local ok, errCode, title, cashAward, errMsg = QuestService.ClaimDailyQuest(profile, player.UserId, questId)
		if not ok or not cashAward then
			return {
				Success = false,
				Code = errCode,
				Message = errMsg or "Could not claim daily quest reward",
			}
		end

		DataService.MarkDirty(player.UserId)
		updateLeaderstats(player, profile)
		PlotService.UpdatePlotCash(player, profile.Cash)
		syncPlayer(player, profile)

		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Toast",
			Message = string.format("Claimed %s! +%s Cash", tostring(title or "Quest"), ItemCatalog.FormatNumber(cashAward)),
			IsError = false,
		})

		return {
			Success = true,
			QuestId = questId,
			CashAwarded = cashAward,
			State = buildSnapshot(profile),
		}
	end)
end

function EconomyService.HandleClaimAchievement(player: Player, achId: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid achievement claim request" }
		end
		if typeof(achId) ~= "string" or #achId == 0 or #achId > 40 then
			return { Success = false, Code = "INVALID_ACHIEVEMENT", Message = "Invalid achievement ID" }
		end

		local ok, errCode, def, tierDef, cashAward, newMult, errMsg = QuestService.ClaimAchievement(profile, achId)
		if not ok or not def or not tierDef or not cashAward or not newMult then
			return {
				Success = false,
				Code = errCode,
				Message = errMsg or "Could not claim achievement reward",
			}
		end

		DataService.MarkDirty(player.UserId)
		updateLeaderstats(player, profile)
		PlotService.UpdatePlotCash(player, profile.Cash)
		syncPlayer(player, profile)

		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Toast",
			Message = string.format(
				"Unlocked %s (%s)! +%s Cash (x%.2f Perm Cash)",
				def.Title,
				tierDef.Label,
				ItemCatalog.FormatNumber(cashAward),
				newMult
			),
			IsError = false,
		})

		return {
			Success = true,
			AchievementId = def.Id,
			Tier = tierDef.Tier,
			CashAwarded = cashAward,
			CashMultiplier = newMult,
			State = buildSnapshot(profile),
		}
	end)
end

function EconomyService.HandleRepairSlot(player: Player, slotIndex: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid repair request" }
		end
		if not GridConfig.IsValidSlot(slotIndex) then
			return { Success = false, Code = "INVALID_SLOT", Message = "Invalid slot" }
		end

		local slotType = GridConfig.GetSlotType(slotIndex)
		local isServer = (slotType == "Server")

		local plot = PlotService.GetPlayerPlot(player)
		if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
			return { Success = false, Code = "NO_PLOT", Message = "You do not own this office" }
		end
		if profile.BrokenSlots[slotIndex] ~= true then
			return {
				Success = false,
				Code = "NOT_BROKEN",
				Message = if isServer then "This Server is already healthy" else "This PC is not broken",
			}
		end
		if not isPlayerNearSlot(player, slotIndex) then
			return {
				Success = false,
				Code = "TOO_FAR",
				Message = if isServer then "Walk closer to maintain this Server!" else "Walk closer to repair this PC!",
			}
		end

		profile.BrokenSlots[slotIndex] = nil
		GridService.SetSlotFaultVisual(plot, slotIndex, false)
		PCWorkService.BindSlotPrompt(plot, slotIndex)
		QuestService.RecordAchievementStat(profile, "TotalRepairs", 1)
		recordQuestEvent(player, profile, "RepairSlot", 1)
		refreshProductionAndSync(player, profile, false)
		PCWorkService.RefreshSessionStats(player)

		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Toast",
			Message = (if isServer then "Server maintained on Slot " else "VGA Repaired on Slot ")
				.. tostring(slotIndex)
				.. "!",
			IsError = false,
		})
		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Repaired",
			SlotIndex = slotIndex,
			SlotType = slotType,
		})

		return {
			Success = true,
			SlotIndex = slotIndex,
			State = buildSnapshot(profile),
		}
	end)
end

local function handleAutoRepairSlot(userId: number, slotIndex: number, workerId: string): boolean
	local profile = profiles[userId]
	local plot = PlotService.GetPlayerPlotByUserId(userId)
	if not profile or not plot then
		return false
	end
	if profile.BrokenSlots[slotIndex] ~= true then
		return false
	end
	local slotType = GridConfig.GetSlotType(slotIndex)
	local worker = profile.Workers[workerId]
	if not worker then
		return false
	end
	if slotType == "Server" then
		if not WorkerConfig.IsServerEngineer(worker.RoleId) then
			return false
		end
	elseif slotType == "PC" then
		if not WorkerConfig.IsPCTechnician(worker.RoleId) then
			return false
		end
	else
		return false
	end

	profile.BrokenSlots[slotIndex] = nil
	GridService.SetSlotFaultVisual(plot, slotIndex, false)
	PCWorkService.BindSlotPrompt(plot, slotIndex)

	local didLevel = WorkerConfig.AddXp(worker, WorkerConfig.XpPerRepair)
	if didLevel then
		RoamingStaffService.RefreshWorkerBadge(userId, workerId)
	end

	local player = Players:GetPlayerByUserId(userId)
	if player then
		refreshProductionAndSync(player, profile, false)
		PCWorkService.RefreshSessionStats(player)
		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Toast",
			Message = worker.Name
				.. (if slotType == "Server" then " maintained Server on Slot " else " repaired VGA on Slot ")
				.. tostring(slotIndex)
				.. "!",
			IsError = false,
		})
		if didLevel then
			local fixSec = WorkerConfig.GetRepairDuration(worker.RoleId, worker.Level)
			Remotes.FeedbackEvent:FireClient(player, {
				Type = "Toast",
				Message = string.format("%s reached Lv.%d! (%.1fs Fix)", worker.Name, worker.Level, fixSec),
				IsError = false,
			})
		end
		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Repaired",
			SlotIndex = slotIndex,
			SlotType = slotType,
			ByWorker = worker.Name,
		})
	else
		DataService.MarkDirty(userId)
	end
	return true
end

function EconomyService.HandleHireWorker(player: Player, roleId: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid hire request" }
		end
		if not isPlayerNearTownStation(player, "WorkerHireCounter") then
			return { Success = false, Code = "TOO_FAR", Message = "Walk to Hire Staff at Town Shop Hub!" }
		end

		local ok, errCode, record, errMsg = WorkerService.HireWorker(profile, roleId)
		if not ok or not record then
			return { Success = false, Code = errCode, Message = errMsg or "Could not hire Worker" }
		end

		if profile.OnboardingStep == 3 then
			profile.OnboardingStep = 4
		end

		local plot = PlotService.GetPlayerPlot(player)
		RoamingStaffService.SyncPlotStaff(player.UserId, player, plot, profile)

		DataService.MarkDirty(player.UserId)
		updateLeaderstats(player, profile)
		PlotService.UpdatePlotCash(player, profile.Cash)
		syncPlayer(player, profile)

		local role = WorkerConfig.GetRole(record.RoleId)
		local roleName = if role then role.Name else record.RoleId
		local msg = if WorkerConfig.IsRoamingRole(record.RoleId)
			then ("Hired " .. record.Name .. " (" .. roleName .. ") — now patrolling your office!")
			else ("Hired " .. record.Name .. " (" .. roleName .. ")!")
		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Toast",
			Message = msg,
			IsError = false,
		})

		return {
			Success = true,
			Worker = table.clone(record),
			State = buildSnapshot(profile),
		}
	end)
end

function EconomyService.HandleAssignWorker(player: Player, workerId: any, slotIndex: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid worker assignment" }
		end
		if not GridConfig.IsValidSlot(slotIndex) then
			return { Success = false, Code = "INVALID_SLOT", Message = "Invalid slot" }
		end

		local plot = PlotService.GetPlayerPlot(player)
		if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
			return { Success = false, Code = "NO_PLOT", Message = "You do not own this office" }
		end

		if profile.SlotWorkers[slotIndex] ~= workerId then
			PCWorkService.ForceExitSlot(player.UserId, slotIndex)
		end

		local ok, errCode, errMsg, previousSlot = WorkerService.AssignWorker(profile, plot, player, workerId, slotIndex)
		if not ok then
			return { Success = false, Code = errCode, Message = errMsg or "Could not assign Worker" }
		end

		if previousSlot then
			PCWorkService.BindSlotPrompt(plot, previousSlot)
		end
		if profile.OnboardingStep == 3 then
			profile.OnboardingStep = 4
		end

		refreshProductionAndSync(player, profile, false)

		local worker = profile.Workers[workerId]
		local workerName = if worker then worker.Name else "Worker"
		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Toast",
			Message = workerName .. " assigned! Auto Slop active!",
			IsError = false,
		})

		return { Success = true, State = buildSnapshot(profile) }
	end)
end

function EconomyService.HandleUnassignWorker(player: Player, slotIndex: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid unassign request" }
		end

		local plot = PlotService.GetPlayerPlot(player)
		if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
			return { Success = false, Code = "NO_PLOT", Message = "You do not own this office" }
		end

		local ok, errCode, errMsg = WorkerService.UnassignWorker(profile, plot, player, slotIndex)
		if not ok then
			return { Success = false, Code = errCode, Message = errMsg or "Could not unassign Worker" }
		end

		PCWorkService.BindSlotPrompt(plot, slotIndex)
		refreshProductionAndSync(player, profile, false)

		return { Success = true, State = buildSnapshot(profile) }
	end)
end

function EconomyService.HandleFireWorker(player: Player, workerId: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid fire request" }
		end

		local plot = PlotService.GetPlayerPlot(player)
		if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
			return { Success = false, Code = "NO_PLOT", Message = "You do not own this office" }
		end

		local ok, errCode, errMsg, freedSlot, firedName = WorkerService.FireWorker(profile, plot, player, workerId)
		if not ok then
			return { Success = false, Code = errCode, Message = errMsg or "Could not fire Worker" }
		end

		if freedSlot ~= nil then
			PCWorkService.BindSlotPrompt(plot, freedSlot)
		end

		RoamingStaffService.SyncPlotStaff(player.UserId, player, plot, profile)
		refreshProductionAndSync(player, profile, false)

		local safeName = firedName or "Worker"
		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Toast",
			Message = "Fired " .. safeName .. ".",
			IsError = false,
		})

		return { Success = true, FiredName = safeName, State = buildSnapshot(profile) }
	end)
end

function EconomyService.HandleRebirth(player: Player, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid rebirth request" }
		end

		local plot = PlotService.GetPlayerPlot(player)
		if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
			return { Success = false, Code = "NO_PLOT", Message = "You do not own this office" }
		end

		local cost = RebirthConfig.GetRebirthCost(profile.Rebirths)
		if profile.Cash < cost then
			local missing = cost - profile.Cash
			return {
				Success = false,
				Code = "INSUFFICIENT_CASH",
				Missing = missing,
				Message = "Need " .. ItemCatalog.FormatNumber(missing) .. " more Cash",
			}
		end

		local oldTier = RebirthConfig.GetBuildingTier(profile.Rebirths).Tier
		profile.Cash = 0
		profile.Slop = 0
		profile.Rebirths += 1

		local newTierDef = RebirthConfig.GetBuildingTier(profile.Rebirths)
		local unlockedUpgrade = newTierDef.Tier > oldTier
		local isMilestone = RebirthConfig.IsMilestone(profile.Rebirths)
		if isMilestone then
			profile.ClaimedMilestones["r_" .. tostring(profile.Rebirths)] = true
		end

		local newMult = RebirthConfig.GetMoneyMultiplier(profile.Rebirths)
		DataService.MarkDirty(player.UserId)
		updateLeaderstats(player, profile)
		PlotService.UpdatePlotStats(player, profile.Cash, profile.Rebirths)
		syncPlayer(player, profile)

		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Rebirth",
			Rebirths = profile.Rebirths,
			Multiplier = newMult,
			BuildingUpgraded = unlockedUpgrade,
			BuildingName = newTierDef.Name,
			IsMilestone = isMilestone,
		})

		return {
			Success = true,
			Rebirths = profile.Rebirths,
			Multiplier = newMult,
			BuildingUpgraded = unlockedUpgrade,
			IsMilestone = isMilestone,
			State = buildSnapshot(profile),
		}
	end)
end

function EconomyService.OnPlayerAdded(player: Player)
	local userId = player.UserId
	if profiles[userId] or loadingUsers[userId] then
		return
	end
	loadingUsers[userId] = true

	local plot = PlotService.AssignPlot(player)
	local loadedData, canSave, warningMsg = DataService.LoadProfile(player)
	loadingUsers[userId] = nil

	-- If player disconnected while DataStore was yielding, release lock cleanly
	if not player.Parent or removingUsers[userId] then
		if canSave then
			DataService.SaveProfile(userId, loadedData, true)
		end
		PlotService.ReleasePlot(player)
		return
	end

	local baseRate, maxSlop = GridService.ComputeProduction(
		loadedData.GridSlots,
		loadedData.SlotWorkers,
		loadedData.Workers,
		loadedData.CustomPCs,
		loadedData.OverclockMode,
		{},
		loadedData.LLMLevel,
		loadedData.SkillLevels
	)
	local slopPerSec = math.floor(baseRate * PotionConfig.GetCombinedSlopMultiplier(loadedData.ActivePotions) * 100 + 0.5) / 100
	local profile: PlayerProfile = {
		UserId = userId,
		Cash = loadedData.Cash,
		Slop = math.clamp(loadedData.Slop, 0, maxSlop),
		MaxSlop = maxSlop,
		SlopPerSecond = slopPerSec,
		TrendMultiplier = TrendService.GetMultiplier(),
		Rebirths = loadedData.Rebirths,
		OverclockMode = loadedData.OverclockMode,
		LLMLevel = loadedData.LLMLevel,
		SkillLevels = loadedData.SkillLevels,
		BrokenSlots = {},
		ClaimedMilestones = loadedData.ClaimedMilestones,
		OnboardingStep = loadedData.OnboardingStep,
		PlotName = if plot then plot.Name else "",
		GridSlots = loadedData.GridSlots,
		SlotWorkers = loadedData.SlotWorkers,
		Workers = loadedData.Workers,
		NextWorkerSeq = loadedData.NextWorkerSeq,
		Inventory = loadedData.Inventory,
		PartInventory = loadedData.PartInventory,
		PotionInventory = loadedData.PotionInventory,
		ActivePotions = loadedData.ActivePotions,
		DailyLogin = loadedData.DailyLogin,
		DailyQuests = loadedData.DailyQuests,
		Achievements = loadedData.Achievements,
		CustomPCs = loadedData.CustomPCs,
		NextPCSeq = loadedData.NextPCSeq,
		WorkbenchPC = loadedData.WorkbenchPC,
		LastUploadTime = 0,
		LastTeleportTime = 0,
		LastActionTime = 0,
		ActionLocked = false,
	}
	if QuestService.EnsureDailyQuestsFresh(profile, userId) then
		DataService.MarkDirty(userId)
	end
	profiles[userId] = profile

	if plot then
		for slotIndex, itemId in profile.GridSlots do
			local workerId = profile.SlotWorkers[slotIndex]
			local worker = if workerId then profile.Workers[workerId] else nil
			local customPC = PCPartCatalog.GetCustomPC(profile.CustomPCs, itemId)
			GridService.SpawnItemOnSlot(
				plot,
				slotIndex,
				itemId,
				if worker then worker.RoleId else nil,
				userId,
				if worker then WorkerService.FormatBadge(worker) else nil,
				customPC,
				profile.BrokenSlots[slotIndex] == true
			)
			PCWorkService.BindSlotPrompt(plot, slotIndex)
		end
		RoamingStaffService.SyncPlotStaff(userId, player, plot, profile)
	end

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local cashStat = Instance.new("IntValue")
	cashStat.Name = "Cash"
	cashStat.Value = math.floor(profile.Cash)
	cashStat.Parent = leaderstats

	local rateStat = Instance.new("NumberValue")
	rateStat.Name = "Slop/s"
	rateStat.Value = profile.SlopPerSecond
	rateStat.Parent = leaderstats

	local rebirthStat = Instance.new("IntValue")
	rebirthStat.Name = "Rebirths"
	rebirthStat.Value = math.floor(profile.Rebirths)
	rebirthStat.Parent = leaderstats

	updateLeaderstats(player, profile)
	PlotService.UpdatePlotStats(player, profile.Cash, profile.Rebirths)
	EconomyService.ApplyPlayerSkillSpeed(player)
	syncPlayer(player, profile)

	if warningMsg then
		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Toast",
			Message = warningMsg,
			IsError = true,
		})
	end
end

function EconomyService.OnPlayerRemoving(player: Player)
	local userId = player.UserId
	removingUsers[userId] = true

	PCWorkService.ForceExitPlayer(player)
	RoamingStaffService.ClearUser(userId, PlotService.GetPlayerPlot(player))

	local profile = profiles[userId]
	if profile then
		DataService.SaveProfile(userId, profile, true)
		profiles[userId] = nil
	end

	PlotService.ReleasePlot(player)
	removingUsers[userId] = nil
end

function EconomyService.ForceSave(player: Player): boolean
	local profile = profiles[player.UserId]
	if not profile then
		return false
	end
	return DataService.SaveProfile(player.UserId, profile, false)
end

function EconomyService.Init()
	DataService.RegisterActiveGetter(function(userId: number)
		return profiles[userId]
	end)
	DataService.BindShutdown()

	PCWorkService.Init({
		GetProfile = function(userId: number)
			return profiles[userId]
		end,
		ApplyManualClick = EconomyService.ApplyManualClick,
	})

	RoamingStaffService.Init({
		GetProfile = function(userId: number)
			return profiles[userId]
		end,
		GetPlotByUserId = PlotService.GetPlayerPlotByUserId,
		OnAutoRepairSlot = handleAutoRepairSlot,
	})

	TrendService.OnTrendChanged(function(snapshot)
		for _, profile in profiles do
			profile.TrendMultiplier = snapshot.Multiplier
		end
	end)

	Remotes.RequestState.OnServerInvoke = function(player: Player)
		local profile = profiles[player.UserId]
		if not profile then
			return { Ready = false }
		end
		return buildSnapshot(profile)
	end

	Remotes.RequestStarterPlace.OnServerInvoke = function(player: Player)
		return EconomyService.HandleStarterPlace(player)
	end

	Remotes.RequestUpload.OnServerInvoke = function(player: Player)
		return EconomyService.HandleUpload(player)
	end

	Remotes.RequestBuyItem.OnServerInvoke = function(player: Player, itemId: any, extraArg: any)
		return EconomyService.HandleBuyItem(player, itemId, extraArg)
	end

	Remotes.RequestBuyPCPart.OnServerInvoke = function(player: Player, partId: any, extraArg: any)
		return EconomyService.HandleBuyPCPart(player, partId, extraArg)
	end

	Remotes.RequestBuyPotion.OnServerInvoke = function(player: Player, potionId: any, extraArg: any)
		return EconomyService.HandleBuyPotion(player, potionId, extraArg)
	end

	Remotes.RequestUsePotion.OnServerInvoke = function(player: Player, potionId: any, extraArg: any)
		return EconomyService.HandleUsePotion(player, potionId, extraArg)
	end

	Remotes.RequestTeleport.OnServerInvoke = function(player: Player, target: any, extraArg: any)
		return EconomyService.HandleTeleport(player, target, extraArg)
	end

	Remotes.RequestClaimDailyLogin.OnServerInvoke = function(player: Player, extraArg: any)
		return EconomyService.HandleClaimDailyLogin(player, extraArg)
	end

	Remotes.RequestClaimDailyQuest.OnServerInvoke = function(player: Player, questId: any, extraArg: any)
		return EconomyService.HandleClaimDailyQuest(player, questId, extraArg)
	end

	Remotes.RequestClaimAchievement.OnServerInvoke = function(player: Player, achId: any, extraArg: any)
		return EconomyService.HandleClaimAchievement(player, achId, extraArg)
	end

	Remotes.RequestWorkbenchInstall.OnServerInvoke = function(player: Player, partId: any, extraArg: any)
		return EconomyService.HandleWorkbenchInstall(player, partId, extraArg)
	end

	Remotes.RequestWorkbenchRemove.OnServerInvoke = function(player: Player, category: any, extraArg: any)
		return EconomyService.HandleWorkbenchRemove(player, category, extraArg)
	end

	Remotes.RequestWorkbenchFinish.OnServerInvoke = function(player: Player, customName: any, extraArg: any)
		return EconomyService.HandleWorkbenchFinish(player, customName, extraArg)
	end

	Remotes.RequestWorkbenchLoadPC.OnServerInvoke = function(player: Player, pcId: any, extraArg: any)
		return EconomyService.HandleWorkbenchLoadPC(player, pcId, extraArg)
	end

	Remotes.RequestPlaceItem.OnServerInvoke = function(player: Player, itemId: any, slotIndex: any, extraArg: any)
		return EconomyService.HandlePlaceItem(player, itemId, slotIndex, extraArg)
	end

	Remotes.RequestMoveItem.OnServerInvoke = function(player: Player, fromSlot: any, toSlot: any, extraArg: any)
		return EconomyService.HandleMoveItem(player, fromSlot, toSlot, extraArg)
	end

	Remotes.RequestStoreItem.OnServerInvoke = function(player: Player, slotIndex: any, extraArg: any)
		return EconomyService.HandleStoreItem(player, slotIndex, extraArg)
	end

	Remotes.RequestAssignWorker.OnServerInvoke = function(player: Player, workerId: any, slotIndex: any, extraArg: any)
		return EconomyService.HandleAssignWorker(player, workerId, slotIndex, extraArg)
	end

	Remotes.RequestUnassignWorker.OnServerInvoke = function(player: Player, slotIndex: any, extraArg: any)
		return EconomyService.HandleUnassignWorker(player, slotIndex, extraArg)
	end

	Remotes.RequestHireWorker.OnServerInvoke = function(player: Player, roleId: any, extraArg: any)
		return EconomyService.HandleHireWorker(player, roleId, extraArg)
	end

	Remotes.RequestFireWorker.OnServerInvoke = function(player: Player, workerId: any, extraArg: any)
		return EconomyService.HandleFireWorker(player, workerId, extraArg)
	end

	Remotes.RequestRebirth.OnServerInvoke = function(player: Player, extraArg: any)
		return EconomyService.HandleRebirth(player, extraArg)
	end

	Remotes.RequestSetOverclock.OnServerInvoke = function(player: Player, mode: any, extraArg: any)
		return EconomyService.HandleSetOverclock(player, mode, extraArg)
	end

	Remotes.RequestRepairSlot.OnServerInvoke = function(player: Player, slotIndex: any, extraArg: any)
		return EconomyService.HandleRepairSlot(player, slotIndex, extraArg)
	end

	Remotes.RequestUpgradeLLM.OnServerInvoke = function(player: Player, extraArg: any)
		return EconomyService.HandleUpgradeLLM(player, extraArg)
	end

	Remotes.RequestUpgradeSkill.OnServerInvoke = function(player: Player, nodeId: any, extraArg: any)
		return EconomyService.HandleUpgradeSkill(player, nodeId, extraArg)
	end

	if RunService:IsStudio() then
		local existingTest = ServerScriptService:FindFirstChild("TestOverclock")
		if existingTest then
			existingTest:Destroy()
		end
		local testFn = Instance.new("BindableFunction")
		testFn.Name = "TestOverclock"
		testFn.OnInvoke = function(action: any, targetPlayer: any, arg2: any)
			if typeof(targetPlayer) ~= "Instance" or not targetPlayer:IsA("Player") then
				return { Success = false, Error = "Invalid player" }
			end
			local profile = profiles[targetPlayer.UserId]
			if not profile then
				return { Success = false, Error = "Profile not loaded" }
			end
			if action == "breakSlot" then
				local slotIdx = tonumber(arg2) or 1
				local plot = PlotService.GetPlayerPlot(targetPlayer)
				local didBreak = if GridConfig.GetSlotType(slotIdx) == "Server"
					then triggerServerFault(targetPlayer, targetPlayer.UserId, profile, plot, slotIdx)
					else triggerPCFault(targetPlayer, targetPlayer.UserId, profile, plot, slotIdx)
				return { Success = didBreak, Broken = profile.BrokenSlots[slotIdx] == true }
			elseif action == "status" then
				local brokenList = {}
				for k, v in profile.BrokenSlots do
					if v == true then
						brokenList[tostring(k)] = true
					end
				end
				return {
					OverclockMode = profile.OverclockMode,
					LLMLevel = profile.LLMLevel,
					BrokenSlots = brokenList,
					SlopPerSecond = profile.SlopPerSecond,
				}
			elseif action == "roamingStatus" then
				return RoamingStaffService.GetDebugSummary(targetPlayer.UserId)
			elseif action == "questEvent" and typeof(arg2) == "string" then
				recordQuestEvent(targetPlayer, profile, arg2 :: QuestConfig.QuestEventType, 1)
				syncPlayer(targetPlayer, profile)
				return { Success = true }
			end
			return nil
		end
		testFn.Parent = ServerScriptService
	end

	Remotes.CompleteShopOnboarding.OnServerEvent:Connect(function(player: Player)
		local profile = profiles[player.UserId]
		if not profile then
			return
		end
		if profile.OnboardingStep == 3 then
			profile.OnboardingStep = 4
			DataService.MarkDirty(player.UserId)
			syncPlayer(player, profile)
		end
	end)
end

function EconomyService.Start()
	if started then
		return
	end
	started = true
	RoamingStaffService.Start()

	task.spawn(function()
		while true do
			task.wait(ItemCatalog.TickInterval)
			for userId, profile in profiles do
				local player = Players:GetPlayerByUserId(userId)
				local anyExpired, expiredTypes, anyActive = PotionService.TickActivePotions(profile, ItemCatalog.TickInterval)
				if anyActive or anyExpired then
					DataService.MarkDirty(userId)
				end
				if anyExpired then
					local newRate, newMax = GridService.ComputeProduction(
						profile.GridSlots,
						profile.SlotWorkers,
						profile.Workers,
						profile.CustomPCs,
						profile.OverclockMode,
						profile.BrokenSlots,
						profile.LLMLevel,
						profile.SkillLevels
					)
					profile.SlopPerSecond = math.floor(
						newRate * PotionConfig.GetCombinedSlopMultiplier(profile.ActivePotions) * 100 + 0.5
					) / 100
					profile.MaxSlop = newMax
					profile.Slop = math.min(profile.Slop, newMax)
					if player then
						updateLeaderstats(player, profile)
						EconomyService.ApplyPlayerSkillSpeed(player)
						PCWorkService.RefreshSessionStats(player)
						syncPlayer(player, profile)
						for _, boostType in expiredTypes do
							local label = PotionConfig.GetShortBoostLabel(boostType :: PotionConfig.BoostType)
							Remotes.FeedbackEvent:FireClient(player, {
								Type = "Toast",
								Message = label .. " Potion expired!",
								IsError = false,
							})
						end
					end
				end

				if profile.SlopPerSecond > 0 and profile.Slop < profile.MaxSlop then
					local nextSlop = math.min(profile.MaxSlop, profile.Slop + profile.SlopPerSecond)
					local gained = nextSlop - profile.Slop
					if gained > 0 then
						profile.Slop = nextSlop
						DataService.MarkDirty(userId)
						local plot = if player then PlotService.GetPlayerPlot(player) else nil
						local leveledUp = WorkerService.TickWorkingXp(profile, plot)
						if #leveledUp > 0 then
							local newRate, newMax = GridService.ComputeProduction(
								profile.GridSlots,
								profile.SlotWorkers,
								profile.Workers,
								profile.CustomPCs,
								profile.OverclockMode,
								profile.BrokenSlots,
								profile.LLMLevel,
								profile.SkillLevels
							)
							profile.SlopPerSecond = math.floor(
								newRate * PotionConfig.GetCombinedSlopMultiplier(profile.ActivePotions) * 100 + 0.5
							) / 100
							profile.MaxSlop = newMax
							if player then
								updateLeaderstats(player, profile)
							end
						end
						if player then
							local feedbackSlot = 1
							for idx = 1, GridConfig.TotalSlots do
								local sid = profile.GridSlots[idx]
								if isCustomPC(profile, sid) and profile.SlotWorkers[idx] ~= nil and not profile.BrokenSlots[idx] then
									feedbackSlot = idx
									break
								end
							end
							syncPlayer(player, profile)
							Remotes.FeedbackEvent:FireClient(player, {
								Type = "SlopTick",
								Amount = gained,
								SlotIndex = feedbackSlot,
							})
							for _, w in leveledUp do
								local mult = WorkerConfig.GetEffectiveMultiplier(w.RoleId, w.Level)
								Remotes.FeedbackEvent:FireClient(player, {
									Type = "Toast",
									Message = string.format("%s reached Lv.%d! (x%.2g Auto)", w.Name, w.Level, mult),
									IsError = false,
								})
							end
						end

						local breakRiskMult = SkillTreeConfig.GetBreakChanceMultiplier(profile.SkillLevels)
						if profile.OverclockMode ~= "Off" then
							local tier = OverclockConfig.GetTier(profile.OverclockMode)
							if tier and tier.BreakChancePerTick > 0 then
								for idx = 1, GridConfig.TotalSlots do
									local sid = profile.GridSlots[idx]
									if
										isCustomPC(profile, sid)
										and profile.SlotWorkers[idx] ~= nil
										and not profile.BrokenSlots[idx]
									then
										if math.random() < (tier.BreakChancePerTick * breakRiskMult) then
											triggerPCFault(player, userId, profile, plot, idx)
											break
										end
									end
								end
							end
						end

						local serverBreakChance = OverclockConfig.GetServerBreakChance(profile.OverclockMode) * breakRiskMult
						if serverBreakChance > 0 then
							for _, srvIdx in GridConfig.GetSlotsByType("Server") do
								local srvId = profile.GridSlots[srvIdx]
								if srvId and ItemCatalog.IsServer(srvId) and not profile.BrokenSlots[srvIdx] then
									if math.random() < serverBreakChance then
										triggerServerFault(player, userId, profile, plot, srvIdx)
										break
									end
								end
							end
						end
					end
				end
			end
		end
	end)
end

return EconomyService