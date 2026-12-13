--!strict
local ItemCatalog = require(script.Parent:WaitForChild("ItemCatalog"))
local PCPartData = require(script.Parent:WaitForChild("PCPartData"))

local PCPartCatalog = {}

export type PartCategory = "Case" | "Motherboard" | "CPU" | "VGA" | "RAM" | "PSU"

export type PCPartDef = {
	Id: string,
	Name: string,
	Category: PartCategory,
	Tier: number,
	Price: number,
	Watts: number,
	SlopPerClick: number?,
	AutoBaseSlopPerSecond: number?,
	SpeedBonus: number?,
	MoboBonus: number?,
	CaseBonus: number?,
	WattCapacity: number?,
	StatLabel: string,
	AccentHex: string,
	VisualColorHex: string,
	IconText: string,
}

export type PCBuildSlots = {
	Case: string?,
	Motherboard: string?,
	CPU: string?,
	VGA: string?,
	RAM: string?,
	PSU: string?,
}

export type CustomPCRecord = {
	Id: string,
	Name: string,
	Parts: PCBuildSlots,
}

export type WorkbenchState = {
	EditingPCId: string?,
	EditingName: string?,
	Parts: PCBuildSlots,
}

export type ComputedPCStats = {
	BaseClick: number,
	BaseAuto: number,
	BonusMultiplier: number,
	SlopPerClick: number,
	AutoBaseSlopPerSecond: number,
	TotalWatts: number,
	WattCapacity: number,
	MissingCategories: { PartCategory },
	IsPowerValid: boolean,
	IsComplete: boolean,
}

PCPartCatalog.Categories = {
	"Case",
	"Motherboard",
	"CPU",
	"VGA",
	"RAM",
	"PSU",
} :: { PartCategory }

PCPartCatalog.CategoryLabels = {
	Case = "Case",
	Motherboard = "Mobo",
	CPU = "CPU",
	VGA = "VGA",
	RAM = "RAM",
	PSU = "PSU",
} :: { [PartCategory]: string }

local function paletteForTier(tier: number): PCPartData.TierVisual
	return PCPartData.TierPalette[tier] or PCPartData.TierPalette[1]
end

local partsMap: { [string]: PCPartDef } = {}

for tier, row in PCPartData.Cases do
	local vis = paletteForTier(tier)
	local stat = row.CustomStat or string.format("+%d%% Output", math.floor(row.Bonus * 100 + 0.5))
	partsMap[row.Id] = {
		Id = row.Id,
		Name = row.Name,
		Category = "Case",
		Tier = tier,
		Price = row.Price,
		Watts = 0,
		CaseBonus = row.Bonus,
		StatLabel = stat,
		AccentHex = vis.AccentHex,
		VisualColorHex = vis.ChassisHex,
		IconText = row.Icon,
	}
end

for tier, row in PCPartData.Motherboards do
	local vis = paletteForTier(tier)
	local stat = if row.Bonus > 0
		then string.format("+%d%% Output • %dW", math.floor(row.Bonus * 100 + 0.5), row.Watts)
		else string.format("Base Board • %dW", row.Watts)
	partsMap[row.Id] = {
		Id = row.Id,
		Name = row.Name,
		Category = "Motherboard",
		Tier = tier,
		Price = row.Price,
		Watts = row.Watts,
		MoboBonus = row.Bonus,
		StatLabel = stat,
		AccentHex = vis.AccentHex,
		VisualColorHex = vis.ChassisHex,
		IconText = row.Icon,
	}
end

for tier, row in PCPartData.CPUs do
	local vis = paletteForTier(tier)
	partsMap[row.Id] = {
		Id = row.Id,
		Name = row.Name,
		Category = "CPU",
		Tier = tier,
		Price = row.Price,
		Watts = row.Watts,
		SlopPerClick = row.Click,
		AutoBaseSlopPerSecond = row.Auto,
		StatLabel = string.format("+%s Clk / %s/s • %dW", ItemCatalog.FormatNumber(row.Click), ItemCatalog.FormatNumber(row.Auto), row.Watts),
		AccentHex = vis.AccentHex,
		VisualColorHex = vis.HighlightHex,
		IconText = row.Icon,
	}
end

for tier, row in PCPartData.VGAs do
	local vis = paletteForTier(tier)
	partsMap[row.Id] = {
		Id = row.Id,
		Name = row.Name,
		Category = "VGA",
		Tier = tier,
		Price = row.Price,
		Watts = row.Watts,
		SlopPerClick = row.Click,
		AutoBaseSlopPerSecond = row.Auto,
		StatLabel = string.format("+%s Clk / %s/s • %dW", ItemCatalog.FormatNumber(row.Click), ItemCatalog.FormatNumber(row.Auto), row.Watts),
		AccentHex = vis.AccentHex,
		VisualColorHex = vis.HighlightHex,
		IconText = row.Icon,
	}
end

for tier, row in PCPartData.RAMs do
	local vis = paletteForTier(tier)
	partsMap[row.Id] = {
		Id = row.Id,
		Name = row.Name,
		Category = "RAM",
		Tier = tier,
		Price = row.Price,
		Watts = row.Watts,
		SpeedBonus = row.Bonus,
		StatLabel = string.format("+%d%% Speed • %dW", math.floor(row.Bonus * 100 + 0.5), row.Watts),
		AccentHex = vis.AccentHex,
		VisualColorHex = vis.HighlightHex,
		IconText = row.Icon,
	}
end

for tier, row in PCPartData.PSUs do
	local vis = paletteForTier(tier)
	partsMap[row.Id] = {
		Id = row.Id,
		Name = row.Name,
		Category = "PSU",
		Tier = tier,
		Price = row.Price,
		Watts = 0,
		WattCapacity = row.Cap,
		StatLabel = string.format("%sW Power Supply", ItemCatalog.FormatNumber(row.Cap)),
		AccentHex = vis.AccentHex,
		VisualColorHex = vis.ChassisHex,
		IconText = row.Icon,
	}
end

PCPartCatalog.Parts = partsMap

local VALID_CATEGORIES: { [string]: boolean } = {}
for _, cat in PCPartCatalog.Categories do
	VALID_CATEGORIES[cat] = true
end

local function round2(value: number): number
	return math.floor(value * 100 + 0.5) / 100
end

function PCPartCatalog.GetPart(partId: any): PCPartDef?
	if typeof(partId) ~= "string" then
		return nil
	end
	return PCPartCatalog.Parts[partId]
end

function PCPartCatalog.IsValidCategory(category: any): boolean
	return typeof(category) == "string" and VALID_CATEGORIES[category] == true
end

function PCPartCatalog.IsPartInCategory(partId: any, category: PartCategory): boolean
	local def = PCPartCatalog.GetPart(partId)
	return def ~= nil and def.Category == category
end

function PCPartCatalog.GetByCategory(category: PartCategory): { PCPartDef }
	local list: { PCPartDef } = {}
	for _, def in PCPartCatalog.Parts do
		if def.Category == category then
			table.insert(list, def)
		end
	end
	table.sort(list, function(a, b)
		if a.Tier ~= b.Tier then
			return a.Tier < b.Tier
		end
		return a.Price < b.Price
	end)
	return list
end

function PCPartCatalog.ComputePCStats(parts: PCBuildSlots?): ComputedPCStats
	local clean = if typeof(parts) == "table" then parts else ({} :: PCBuildSlots)
	local baseClick = 0
	local baseAuto = 0
	local caseBonus = 0
	local moboBonus = 0
	local ramBonus = 0
	local totalWatts = 0
	local wattCapacity = 0
	local missing: { PartCategory } = {}

	for _, category in PCPartCatalog.Categories do
		local partId = (clean :: { [string]: any })[category]
		local def = PCPartCatalog.GetPart(partId)
		if not def or def.Category ~= category then
			table.insert(missing, category)
		else
			totalWatts += def.Watts or 0
			baseClick += def.SlopPerClick or 0
			baseAuto += def.AutoBaseSlopPerSecond or 0
			caseBonus += def.CaseBonus or 0
			moboBonus += def.MoboBonus or 0
			ramBonus += def.SpeedBonus or 0
			if def.WattCapacity and def.WattCapacity > wattCapacity then
				wattCapacity = def.WattCapacity
			end
		end
	end

	local bonusMultiplier = round2(1 + caseBonus + moboBonus + ramBonus)
	local slopPerClick = round2(baseClick * bonusMultiplier)
	local autoPerSec = round2(baseAuto * bonusMultiplier)
	local isPowerValid = (wattCapacity > 0 and totalWatts <= wattCapacity)
	local isComplete = (#missing == 0 and isPowerValid)

	return {
		BaseClick = baseClick,
		BaseAuto = baseAuto,
		BonusMultiplier = bonusMultiplier,
		SlopPerClick = slopPerClick,
		AutoBaseSlopPerSecond = autoPerSec,
		TotalWatts = totalWatts,
		WattCapacity = wattCapacity,
		MissingCategories = missing,
		IsPowerValid = isPowerValid,
		IsComplete = isComplete,
	}
end

function PCPartCatalog.IsCustomPCId(itemId: any): boolean
	return typeof(itemId) == "string" and string.match(itemId, "^pc_%d+$") ~= nil
end

function PCPartCatalog.GetCustomPC(
	customPCs: { [string]: CustomPCRecord }?,
	pcId: any
): CustomPCRecord?
	if typeof(customPCs) ~= "table" or typeof(pcId) ~= "string" then
		return nil
	end
	local rec = customPCs[pcId]
	if typeof(rec) == "table" and typeof(rec.Parts) == "table" then
		return rec
	end
	return nil
end

function PCPartCatalog.ValidateBuild(parts: PCBuildSlots?): (boolean, string?, string?)
	local stats = PCPartCatalog.ComputePCStats(parts)
	if #stats.MissingCategories > 0 then
		local names: { string } = {}
		for _, cat in stats.MissingCategories do
			table.insert(names, PCPartCatalog.CategoryLabels[cat] or cat)
		end
		return false, "INCOMPLETE_PARTS", "Missing: " .. table.concat(names, ", ")
	end
	if not stats.IsPowerValid then
		return false,
			"INSUFFICIENT_POWER",
			string.format("Needs %dW, PSU provides %dW", stats.TotalWatts, stats.WattCapacity)
	end
	return true, nil, nil
end

return PCPartCatalog
