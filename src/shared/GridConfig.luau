--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemCatalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemCatalog"))

local GridConfig = {}

export type SlotType = "PC" | "Part"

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
	-- Center row (front to back): Part slots 11..15
	[11] = { Index = 11, Row = 1, Col = 2, SlotType = "Part" },
	[12] = { Index = 12, Row = 2, Col = 2, SlotType = "Part" },
	[13] = { Index = 13, Row = 3, Col = 2, SlotType = "Part" },
	[14] = { Index = 14, Row = 4, Col = 2, SlotType = "Part" },
	[15] = { Index = 15, Row = 5, Col = 2, SlotType = "Part" },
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

function GridConfig.CanSlotAcceptItem(slotIndex: number, itemId: string?): boolean
	if not GridConfig.IsValidSlot(slotIndex) or typeof(itemId) ~= "string" then
		return false
	end
	local slotType = GridConfig.GetSlotType(slotIndex)
	if slotType == "PC" then
		return ItemCatalog.IsPC(itemId)
	elseif slotType == "Part" then
		return ItemCatalog.IsPart(itemId)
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

local function normalizeWorkerMap(slotWorkers: { [any]: string }?): { [number]: string }
	local normalized: { [number]: string } = {}
	if typeof(slotWorkers) ~= "table" then
		return normalized
	end
	for k, workerId in slotWorkers do
		local idx = if typeof(k) == "number" then k else tonumber(k)
		if idx and GridConfig.IsValidSlot(idx) and typeof(workerId) == "string" and ItemCatalog.IsWorker(workerId) then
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

function GridConfig.GetGlobalSpeedBonus(gridSlots: { [any]: string }?, ignoreSlot: number?): number
	local clean = normalizeGrid(gridSlots)
	local bonus = 0
	for slotIdx = 1, GridConfig.TotalSlots do
		if slotIdx ~= ignoreSlot then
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
	slotIndex: number
): number
	if not GridConfig.IsValidSlot(slotIndex) then
		return 0
	end
	local clean = normalizeGrid(gridSlots)
	local cleanWorkers = normalizeWorkerMap(slotWorkers)
	if cleanWorkers[slotIndex] ~= nil then
		return 0
	end

	local itemId = clean[slotIndex]
	local def = if itemId then ItemCatalog.GetItem(itemId) else nil
	if not def or def.Category ~= "PCs" or not def.SlopPerClick or def.SlopPerClick <= 0 then
		return 0
	end

	local speedBonus = GridConfig.GetGlobalSpeedBonus(clean)
	return round2(def.SlopPerClick * (1 + speedBonus))
end

function GridConfig.ComputeSlotAutoRate(
	gridSlots: { [any]: string }?,
	slotWorkers: { [any]: string }?,
	slotIndex: number
): number
	if not GridConfig.IsValidSlot(slotIndex) then
		return 0
	end
	local clean = normalizeGrid(gridSlots)
	local cleanWorkers = normalizeWorkerMap(slotWorkers)

	local pcId = clean[slotIndex]
	local pcDef = if pcId then ItemCatalog.GetItem(pcId) else nil
	if not pcDef or pcDef.Category ~= "PCs" or not pcDef.AutoBaseSlopPerSecond or pcDef.AutoBaseSlopPerSecond <= 0 then
		return 0
	end

	local workerId = cleanWorkers[slotIndex]
	local workerDef = if workerId then ItemCatalog.GetItem(workerId) else nil
	if
		not workerDef
		or workerDef.Category ~= "Workers"
		or not workerDef.WorkerAutoMultiplier
		or workerDef.WorkerAutoMultiplier <= 0
	then
		return 0
	end

	local speedBonus = GridConfig.GetGlobalSpeedBonus(clean)
	return round2(pcDef.AutoBaseSlopPerSecond * (1 + speedBonus) * workerDef.WorkerAutoMultiplier)
end

function GridConfig.PreviewWorkerAutoRate(gridSlots: { [any]: string }?, slotIndex: number, workerId: string): number
	if not GridConfig.IsValidSlot(slotIndex) then
		return 0
	end
	local clean = normalizeGrid(gridSlots)
	local pcId = clean[slotIndex]
	local pcDef = if pcId then ItemCatalog.GetItem(pcId) else nil
	if not pcDef or pcDef.Category ~= "PCs" or not pcDef.AutoBaseSlopPerSecond or pcDef.AutoBaseSlopPerSecond <= 0 then
		return 0
	end

	local workerDef = ItemCatalog.GetItem(workerId)
	if
		not workerDef
		or workerDef.Category ~= "Workers"
		or not workerDef.WorkerAutoMultiplier
		or workerDef.WorkerAutoMultiplier <= 0
	then
		return 0
	end

	local speedBonus = GridConfig.GetGlobalSpeedBonus(clean)
	return round2(pcDef.AutoBaseSlopPerSecond * (1 + speedBonus) * workerDef.WorkerAutoMultiplier)
end

function GridConfig.ComputeProduction(
	gridSlots: { [any]: string }?,
	slotWorkers: { [any]: string }?
): (number, number, { SynergyLink })
	local clean = normalizeGrid(gridSlots)
	local cleanWorkers = normalizeWorkerMap(slotWorkers)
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
			if def.GlobalSpeedBonus and def.GlobalSpeedBonus > 0 then
				table.insert(activeLinks, {
					FromSlot = slotIdx,
					ToSlot = slotIdx,
					Label = formatSpeedLabel(def.GlobalSpeedBonus) .. " ALL",
				})
			end
			if def.Category == "PCs" then
				totalSlopPerSec += GridConfig.ComputeSlotAutoRate(clean, cleanWorkers, slotIdx)
			end
		end
	end

	totalSlopPerSec = round2(totalSlopPerSec)
	return totalSlopPerSec, maxSlop, activeLinks
end

function GridConfig.GetPlacementSynergyPreview(
	_gridSlots: { [any]: string }?,
	_itemId: string?,
	_targetSlot: number,
	_ignoreSlot: number?
): SynergyPreview
	-- Speed and storage Parts apply globally across the entire plot
	return { HasSynergy = false, Label = "", LinkedSlots = {} }
end

return GridConfig