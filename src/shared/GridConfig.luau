--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemCatalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemCatalog"))

local GridConfig = {}

export type SlotMeta = {
	Index: number,
	Row: number,
	Col: number,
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

GridConfig.TotalSlots = 9

GridConfig.Slots = {
	[1] = { Index = 1, Row = 1, Col = 2 },
	[2] = { Index = 2, Row = 1, Col = 1 },
	[3] = { Index = 3, Row = 1, Col = 3 },
	[4] = { Index = 4, Row = 2, Col = 1 },
	[5] = { Index = 5, Row = 2, Col = 2 },
	[6] = { Index = 6, Row = 2, Col = 3 },
	[7] = { Index = 7, Row = 3, Col = 1 },
	[8] = { Index = 8, Row = 3, Col = 2 },
	[9] = { Index = 9, Row = 3, Col = 3 },
} :: { [number]: SlotMeta }

function GridConfig.IsValidSlot(slotIndex: any): boolean
	return typeof(slotIndex) == "number"
		and slotIndex >= 1
		and slotIndex <= GridConfig.TotalSlots
		and math.floor(slotIndex) == slotIndex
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

function GridConfig.GetAdjacentSpeedBonus(gridSlots: { [any]: string }?, slotIndex: number): number
	if not GridConfig.IsValidSlot(slotIndex) then
		return 0
	end
	local clean = normalizeGrid(gridSlots)
	local bonus = 0
	for otherIdx = 1, GridConfig.TotalSlots do
		if otherIdx ~= slotIndex and GridConfig.AreAdjacent(slotIndex, otherIdx) then
			local otherId = clean[otherIdx]
			local otherDef = if otherId then ItemCatalog.GetItem(otherId) else nil
			if otherDef and otherDef.AdjacentSpeedBonus and otherDef.AdjacentSpeedBonus > 0 then
				bonus += otherDef.AdjacentSpeedBonus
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

	local speedBonus = GridConfig.GetAdjacentSpeedBonus(clean, slotIndex)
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

	local speedBonus = GridConfig.GetAdjacentSpeedBonus(clean, slotIndex)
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

	local speedBonus = GridConfig.GetAdjacentSpeedBonus(clean, slotIndex)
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
			if def.Category == "PCs" then
				for otherIdx = 1, GridConfig.TotalSlots do
					if otherIdx ~= slotIdx and GridConfig.AreAdjacent(slotIdx, otherIdx) then
						local otherId = clean[otherIdx]
						local otherDef = if otherId then ItemCatalog.GetItem(otherId) else nil
						if otherDef and otherDef.AdjacentSpeedBonus and otherDef.AdjacentSpeedBonus > 0 then
							table.insert(activeLinks, {
								FromSlot = otherIdx,
								ToSlot = slotIdx,
								Label = formatSpeedLabel(otherDef.AdjacentSpeedBonus),
							})
						end
					end
				end

				totalSlopPerSec += GridConfig.ComputeSlotAutoRate(clean, cleanWorkers, slotIdx)
			end
		end
	end

	totalSlopPerSec = round2(totalSlopPerSec)
	return totalSlopPerSec, maxSlop, activeLinks
end

function GridConfig.GetPlacementSynergyPreview(
	gridSlots: { [any]: string }?,
	itemId: string?,
	targetSlot: number,
	ignoreSlot: number?
): SynergyPreview
	if not itemId or not GridConfig.IsValidSlot(targetSlot) then
		return { HasSynergy = false, Label = "", LinkedSlots = {} }
	end
	local def = ItemCatalog.GetItem(itemId)
	if not def then
		return { HasSynergy = false, Label = "", LinkedSlots = {} }
	end

	local clean = normalizeGrid(gridSlots)
	local linked: { number } = {}

	if def.AdjacentSpeedBonus and def.AdjacentSpeedBonus > 0 then
		for otherIdx = 1, GridConfig.TotalSlots do
			if otherIdx ~= targetSlot and otherIdx ~= ignoreSlot and GridConfig.AreAdjacent(targetSlot, otherIdx) then
				local otherDef = if clean[otherIdx] then ItemCatalog.GetItem(clean[otherIdx]) else nil
				if otherDef and otherDef.Category == "PCs" then
					table.insert(linked, otherIdx)
				end
			end
		end
		if #linked > 0 then
			return { HasSynergy = true, Label = formatSpeedLabel(def.AdjacentSpeedBonus), LinkedSlots = linked }
		end
	elseif def.Category == "PCs" then
		local speedBonus = 0
		for otherIdx = 1, GridConfig.TotalSlots do
			if otherIdx ~= targetSlot and otherIdx ~= ignoreSlot and GridConfig.AreAdjacent(targetSlot, otherIdx) then
				local otherDef = if clean[otherIdx] then ItemCatalog.GetItem(clean[otherIdx]) else nil
				if otherDef and otherDef.AdjacentSpeedBonus and otherDef.AdjacentSpeedBonus > 0 then
					speedBonus += otherDef.AdjacentSpeedBonus
					table.insert(linked, otherIdx)
				end
			end
		end
		if #linked > 0 then
			return { HasSynergy = true, Label = formatSpeedLabel(speedBonus), LinkedSlots = linked }
		end
	end

	return { HasSynergy = false, Label = "", LinkedSlots = {} }
end

return GridConfig