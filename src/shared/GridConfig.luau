--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local WorkerConfig = require(Shared:WaitForChild("WorkerConfig"))
local PCPartCatalog = require(Shared:WaitForChild("PCPartCatalog"))
local OverclockConfig = require(Shared:WaitForChild("OverclockConfig"))
local LLMConfig = require(Shared:WaitForChild("LLMConfig"))
local SkillTreeConfig = require(Shared:WaitForChild("SkillTreeConfig"))

local GridConfig = {}

export type SlotType = "PC" | "Server"

export type SlotMeta = {
	Index: number,
	Row: number,
	Col: number,
	SlotType: SlotType,
}

export type SynergyLink = {
	FromSlot: number,
	ToSlot: number,
	Label: string,
}

export type SynergyPreview = {
	HasSynergy: boolean,
	Label: string,
	LinkedSlots: { number },
}

GridConfig.TotalSlots = 15
GridConfig.CenterSlotIndex = 13

GridConfig.Slots = {
	-- Left wall row (front to back): PC slots 1..5
	[1] = { Index = 1, Row = 1, Col = 1, SlotType = "PC" },
	[2] = { Index = 2, Row = 2, Col = 1, SlotType = "PC" },
	[3] = { Index = 3, Row = 3, Col = 1, SlotType = "PC" },
	[4] = { Index = 4, Row = 4, Col = 1, SlotType = "PC" },
	[5] = { Index = 5, Row = 5, Col = 1, SlotType = "PC" },
	-- Right wall row (front to back): PC slots 6..10
	[6] = { Index = 6, Row = 1, Col = 3, SlotType = "PC" },
	[7] = { Index = 7, Row = 2, Col = 3, SlotType = "PC" },
	[8] = { Index = 8, Row = 3, Col = 3, SlotType = "PC" },
	[9] = { Index = 9, Row = 4, Col = 3, SlotType = "PC" },
	[10] = { Index = 10, Row = 5, Col = 3, SlotType = "PC" },
	-- Center row (front to back): Server slots 11..15
	[11] = { Index = 11, Row = 1, Col = 2, SlotType = "Server" },
	[12] = { Index = 12, Row = 2, Col = 2, SlotType = "Server" },
	[13] = { Index = 13, Row = 3, Col = 2, SlotType = "Server" },
	[14] = { Index = 14, Row = 4, Col = 2, SlotType = "Server" },
	[15] = { Index = 15, Row = 5, Col = 2, SlotType = "Server" },
} :: { [number]: SlotMeta }

function GridConfig.IsValidSlot(slotIndex: any): boolean
	return typeof(slotIndex) == "number"
		and slotIndex >= 1
		and slotIndex <= GridConfig.TotalSlots
		and math.floor(slotIndex) == slotIndex
end

function GridConfig.GetSlotType(slotIndex: number): SlotType?
	local meta = GridConfig.Slots[slotIndex]
	return if meta then meta.SlotType else nil
end

function GridConfig.CanSlotAcceptItem(
	slotIndex: number,
	itemId: string?,
	customPCs: { [string]: PCPartCatalog.CustomPCRecord }?
): boolean
	if not GridConfig.IsValidSlot(slotIndex) or typeof(itemId) ~= "string" then
		return false
	end
	local slotType = GridConfig.GetSlotType(slotIndex)
	if slotType == "PC" then
		if typeof(customPCs) == "table" then
			return PCPartCatalog.GetCustomPC(customPCs, itemId) ~= nil
		end
		return PCPartCatalog.IsCustomPCId(itemId)
	elseif slotType == "Server" then
		return ItemCatalog.IsServer(itemId)
	end
	return false
end

function GridConfig.GetSlotsByType(slotType: SlotType): { number }
	local result: { number } = {}
	for idx = 1, GridConfig.TotalSlots do
		local meta = GridConfig.Slots[idx]
		if meta and meta.SlotType == slotType then
			table.insert(result, idx)
		end
	end
	return result
end

function GridConfig.AreAdjacent(slotA: number, slotB: number): boolean
	local a = GridConfig.Slots[slotA]
	local b = GridConfig.Slots[slotB]
	if not a or not b then
		return false
	end
	return math.abs(a.Row - b.Row) + math.abs(a.Col - b.Col) == 1
end

local function normalizeGrid(gridSlots: { [any]: string }?): { [number]: string }
	local normalized: { [number]: string } = {}
	if typeof(gridSlots) ~= "table" then
		return normalized
	end
	for k, itemId in gridSlots do
		local idx = if typeof(k) == "number" then k else tonumber(k)
		if idx and GridConfig.IsValidSlot(idx) and typeof(itemId) == "string" then
			normalized[idx] = itemId
		end
	end
	return normalized
end

local function normalizeSlotWorkers(slotWorkers: { [any]: string }?): { [number]: string }
	local normalized: { [number]: string } = {}
	if typeof(slotWorkers) ~= "table" then
		return normalized
	end
	for k, workerId in slotWorkers do
		local idx = if typeof(k) == "number" then k else tonumber(k)
		if idx and GridConfig.IsValidSlot(idx) and typeof(workerId) == "string" and #workerId > 0 then
			normalized[idx] = workerId
		end
	end
	return normalized
end

local function round2(value: number): number
	return math.floor(value * 100 + 0.5) / 100
end

local function formatSpeedLabel(bonus: number): string
	return "+" .. tostring(math.floor(bonus * 100 + 0.5)) .. "%"
end

function GridConfig.IsSlotBroken(brokenSlots: { [any]: boolean }?, slotIndex: number): boolean
	if typeof(brokenSlots) ~= "table" then
		return false
	end
	return brokenSlots[slotIndex] == true or brokenSlots[tostring(slotIndex)] == true
end

function GridConfig.GetGlobalSpeedBonus(
	gridSlots: { [any]: string }?,
	ignoreSlot: number?,
	brokenSlots: { [any]: boolean }?
): number
	local clean = normalizeGrid(gridSlots)
	local bonus = 0
	for slotIdx = 1, GridConfig.TotalSlots do
		if slotIdx ~= ignoreSlot and not GridConfig.IsSlotBroken(brokenSlots, slotIdx) then
			local itemId = clean[slotIdx]
			local def = if itemId then ItemCatalog.GetItem(itemId) else nil
			if def and def.GlobalSpeedBonus and def.GlobalSpeedBonus > 0 then
				bonus += def.GlobalSpeedBonus
			end
		end
	end
	return bonus
end

function GridConfig.ComputeSlotManualClick(
	gridSlots: { [any]: string }?,
	slotWorkers: { [any]: string }?,
	slotIndex: number,
	customPCs: { [string]: PCPartCatalog.CustomPCRecord }?,
	overclockMode: OverclockConfig.OverclockMode?,
	brokenSlots: { [any]: boolean }?,
	llmLevel: number?,
	skillLevels: { [string]: number }?
): number
	if not GridConfig.IsValidSlot(slotIndex) then
		return 0
	end
	if GridConfig.IsSlotBroken(brokenSlots, slotIndex) then
		return 0
	end
	local clean = normalizeGrid(gridSlots)
	local cleanWorkers = normalizeSlotWorkers(slotWorkers)
	if cleanWorkers[slotIndex] ~= nil then
		return 0
	end

	local itemId = clean[slotIndex]
	local pcRec = PCPartCatalog.GetCustomPC(customPCs, itemId)
	if not pcRec then
		return 0
	end
	local stats = PCPartCatalog.ComputePCStats(pcRec.Parts)
	if not stats.IsComplete or stats.SlopPerClick <= 0 then
		return 0
	end

	local speedBonus = GridConfig.GetGlobalSpeedBonus(clean, nil, brokenSlots)
	local ocMult = OverclockConfig.GetMultiplier(overclockMode)
	local llmMult = LLMConfig.GetSlopMultiplier(llmLevel)
	local skillClickMult = SkillTreeConfig.GetClickMultiplier(skillLevels)
	return round2(stats.SlopPerClick * (1 + speedBonus) * ocMult * llmMult * skillClickMult)
end

function GridConfig.ComputeSlotAutoRate(
	gridSlots: { [any]: string }?,
	slotWorkers: { [any]: string }?,
	workers: { [string]: WorkerConfig.WorkerRecord }?,
	slotIndex: number,
	customPCs: { [string]: PCPartCatalog.CustomPCRecord }?,
	overclockMode: OverclockConfig.OverclockMode?,
	brokenSlots: { [any]: boolean }?,
	llmLevel: number?,
	skillLevels: { [string]: number }?
): number
	if not GridConfig.IsValidSlot(slotIndex) or typeof(workers) ~= "table" then
		return 0
	end
	if GridConfig.IsSlotBroken(brokenSlots, slotIndex) then
		return 0
	end
	local clean = normalizeGrid(gridSlots)
	local cleanWorkers = normalizeSlotWorkers(slotWorkers)

	local pcId = clean[slotIndex]
	local pcRec = PCPartCatalog.GetCustomPC(customPCs, pcId)
	if not pcRec then
		return 0
	end
	local stats = PCPartCatalog.ComputePCStats(pcRec.Parts)
	if not stats.IsComplete or stats.AutoBaseSlopPerSecond <= 0 then
		return 0
	end

	local workerId = cleanWorkers[slotIndex]
	local worker = if workerId then workers[workerId] else nil
	if not worker or typeof(worker) ~= "table" or not WorkerConfig.IsValidRole(worker.RoleId) then
		return 0
	end

	local speedBonus = GridConfig.GetGlobalSpeedBonus(clean, nil, brokenSlots)
	local workerMult = WorkerConfig.GetEffectiveMultiplier(worker.RoleId, worker.Level or 1)
	local ocMult = OverclockConfig.GetMultiplier(overclockMode)
	local llmMult = LLMConfig.GetSlopMultiplier(llmLevel)
	local skillAutoMult = SkillTreeConfig.GetWorkerMultiplier(skillLevels) * SkillTreeConfig.GetSlopMultiplier(skillLevels)
	return round2(stats.AutoBaseSlopPerSecond * (1 + speedBonus) * workerMult * ocMult * llmMult * skillAutoMult)
end

function GridConfig.PreviewWorkerAutoRate(
	gridSlots: { [any]: string }?,
	slotIndex: number,
	roleId: string,
	level: number?,
	customPCs: { [string]: PCPartCatalog.CustomPCRecord }?,
	overclockMode: OverclockConfig.OverclockMode?,
	brokenSlots: { [any]: boolean }?,
	llmLevel: number?,
	skillLevels: { [string]: number }?
): number
	if not GridConfig.IsValidSlot(slotIndex) then
		return 0
	end
	local clean = normalizeGrid(gridSlots)
	local pcId = clean[slotIndex]
	local pcRec = PCPartCatalog.GetCustomPC(customPCs, pcId)
	if not pcRec then
		return 0
	end
	local stats = PCPartCatalog.ComputePCStats(pcRec.Parts)
	if not stats.IsComplete or stats.AutoBaseSlopPerSecond <= 0 then
		return 0
	end
	if not WorkerConfig.IsValidRole(roleId) then
		return 0
	end

	local speedBonus = GridConfig.GetGlobalSpeedBonus(clean, nil, brokenSlots)
	local workerMult = WorkerConfig.GetEffectiveMultiplier(roleId, level or 1)
	local ocMult = OverclockConfig.GetMultiplier(overclockMode)
	local llmMult = LLMConfig.GetSlopMultiplier(llmLevel)
	local skillAutoMult = SkillTreeConfig.GetWorkerMultiplier(skillLevels) * SkillTreeConfig.GetSlopMultiplier(skillLevels)
	return round2(stats.AutoBaseSlopPerSecond * (1 + speedBonus) * workerMult * ocMult * llmMult * skillAutoMult)
end

function GridConfig.ComputeProduction(
	gridSlots: { [any]: string }?,
	slotWorkers: { [any]: string }?,
	workers: { [string]: WorkerConfig.WorkerRecord }?,
	customPCs: { [string]: PCPartCatalog.CustomPCRecord }?,
	overclockMode: OverclockConfig.OverclockMode?,
	brokenSlots: { [any]: boolean }?,
	llmLevel: number?,
	skillLevels: { [string]: number }?
): (number, number, { SynergyLink })
	local clean = normalizeGrid(gridSlots)
	local cleanWorkers = normalizeSlotWorkers(slotWorkers)
	local totalSlopPerSec = 0
	local maxSlop = ItemCatalog.BaseMaxSlop
	local activeLinks: { SynergyLink } = {}

	for slotIdx = 1, GridConfig.TotalSlots do
		local itemId = clean[slotIdx]
		local def = if itemId then ItemCatalog.GetItem(itemId) else nil
		if def then
			if def.StorageBonus then
				maxSlop += def.StorageBonus
			end
			if def.GlobalSpeedBonus and def.GlobalSpeedBonus > 0 and not GridConfig.IsSlotBroken(brokenSlots, slotIdx) then
				table.insert(activeLinks, {
					FromSlot = slotIdx,
					ToSlot = slotIdx,
					Label = formatSpeedLabel(def.GlobalSpeedBonus) .. " ALL",
				})
			end
		elseif PCPartCatalog.GetCustomPC(customPCs, itemId) then
			totalSlopPerSec += GridConfig.ComputeSlotAutoRate(clean, cleanWorkers, workers, slotIdx, customPCs, overclockMode, brokenSlots, llmLevel, skillLevels)
		end
	end

	totalSlopPerSec = round2(totalSlopPerSec)
	maxSlop = math.floor(maxSlop * LLMConfig.GetStorageMultiplier(llmLevel) * SkillTreeConfig.GetStorageMultiplier(skillLevels))
	return totalSlopPerSec, maxSlop, activeLinks
end

function GridConfig.GetPlacementSynergyPreview(
	_gridSlots: { [any]: string }?,
	_itemId: string?,
	_targetSlot: number,
	_ignoreSlot: number?
): SynergyPreview
	-- Server speed and storage buffs apply globally across the entire plot
	return { HasSynergy = false, Label = "", LinkedSlots = {} }
end

return GridConfig