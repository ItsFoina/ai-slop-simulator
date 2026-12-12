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

local function formatSpeedLabel(bonus: number): string
	return "+" .. tostring(math.floor(bonus * 100 + 0.5)) .. "%"
end

local function formatMultLabel(mult: number): string
	return "x" .. tostring(mult)
end

function GridConfig.ComputeProduction(gridSlots: { [any]: string }?): (number, number, { SynergyLink })
	local clean = normalizeGrid(gridSlots)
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
			if def.SlopPerSecond and def.SlopPerSecond > 0 then
				local speedBonus = 0
				local workerMult = 1

				for otherIdx = 1, GridConfig.TotalSlots do
					if otherIdx ~= slotIdx and GridConfig.AreAdjacent(slotIdx, otherIdx) then
						local otherId = clean[otherIdx]
						local otherDef = if otherId then ItemCatalog.GetItem(otherId) else nil
						if otherDef then
							if otherDef.AdjacentSpeedBonus and otherDef.AdjacentSpeedBonus > 0 then
								speedBonus += otherDef.AdjacentSpeedBonus
								table.insert(activeLinks, {
									FromSlot = otherIdx,
									ToSlot = slotIdx,
									Label = formatSpeedLabel(otherDef.AdjacentSpeedBonus),
								})
							end
							if otherDef.AdjacentMultiplier and otherDef.AdjacentMultiplier > 1 then
								workerMult *= otherDef.AdjacentMultiplier
								table.insert(activeLinks, {
									FromSlot = otherIdx,
									ToSlot = slotIdx,
									Label = formatMultLabel(otherDef.AdjacentMultiplier),
								})
							end
						end
					end
				end

				totalSlopPerSec += def.SlopPerSecond * (1 + speedBonus) * workerMult
			end
		end
	end

	totalSlopPerSec = math.floor(totalSlopPerSec * 100 + 0.5) / 100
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
				if otherDef and otherDef.SlopPerSecond and otherDef.SlopPerSecond > 0 then
					table.insert(linked, otherIdx)
				end
			end
		end
		if #linked > 0 then
			return { HasSynergy = true, Label = formatSpeedLabel(def.AdjacentSpeedBonus), LinkedSlots = linked }
		end
	elseif def.AdjacentMultiplier and def.AdjacentMultiplier > 1 then
		for otherIdx = 1, GridConfig.TotalSlots do
			if otherIdx ~= targetSlot and otherIdx ~= ignoreSlot and GridConfig.AreAdjacent(targetSlot, otherIdx) then
				local otherDef = if clean[otherIdx] then ItemCatalog.GetItem(clean[otherIdx]) else nil
				if otherDef and otherDef.SlopPerSecond and otherDef.SlopPerSecond > 0 then
					table.insert(linked, otherIdx)
				end
			end
		end
		if #linked > 0 then
			return { HasSynergy = true, Label = formatMultLabel(def.AdjacentMultiplier), LinkedSlots = linked }
		end
	elseif def.SlopPerSecond and def.SlopPerSecond > 0 then
		local speedBonus = 0
		local workerMult = 1
		for otherIdx = 1, GridConfig.TotalSlots do
			if otherIdx ~= targetSlot and otherIdx ~= ignoreSlot and GridConfig.AreAdjacent(targetSlot, otherIdx) then
				local otherDef = if clean[otherIdx] then ItemCatalog.GetItem(clean[otherIdx]) else nil
				if otherDef then
					if otherDef.AdjacentSpeedBonus and otherDef.AdjacentSpeedBonus > 0 then
						speedBonus += otherDef.AdjacentSpeedBonus
						table.insert(linked, otherIdx)
					elseif otherDef.AdjacentMultiplier and otherDef.AdjacentMultiplier > 1 then
						workerMult *= otherDef.AdjacentMultiplier
						table.insert(linked, otherIdx)
					end
				end
			end
		end
		if #linked > 0 then
			local netMult = math.floor((1 + speedBonus) * workerMult * 100 + 0.5) / 100
			return { HasSynergy = true, Label = "x" .. tostring(netMult), LinkedSlots = linked }
		end
	end

	return { HasSynergy = false, Label = "", LinkedSlots = {} }
end

return GridConfig