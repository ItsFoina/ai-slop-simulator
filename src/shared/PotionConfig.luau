--!strict
local PotionConfig = {}

export type BoostType = "Cash" | "Slop" | "SpeedMaker" | "Luck"

export type PotionDef = {
	Id: string,
	Name: string,
	BoostType: BoostType,
	Tier: number,
	Order: number,
	Price: number,
	DurationSeconds: number,
	Multiplier: number,
	WalkSpeedMult: number,
	StatLabel: string,
	Description: string,
	IconText: string,
	AccentHex: string,
}

export type ActivePotionState = {
	PotionId: string,
	BoostType: BoostType,
	Multiplier: number,
	WalkSpeedMult: number,
	RemainingSeconds: number,
}

PotionConfig.MaxDurationSeconds = 3600

PotionConfig.BoostOrder = { "Cash", "Slop", "SpeedMaker", "Luck" } :: { BoostType }

local SHORT_LABELS: { [BoostType]: string } = {
	Cash = "Cash",
	Slop = "Slop",
	SpeedMaker = "Speed",
	Luck = "Luck",
}

local ACCENT_BY_TYPE: { [BoostType]: string } = {
	Cash = "#39FF88",
	Slop = "#38E8FF",
	SpeedMaker = "#FFD147",
	Luck = "#FF4FD8",
}

local POTIONS: { PotionDef } = {
	{
		Id = "potion_cash_1",
		Name = "Cash Potion I",
		BoostType = "Cash",
		Tier = 1,
		Order = 1,
		Price = 500,
		DurationSeconds = 180,
		Multiplier = 2,
		WalkSpeedMult = 1,
		StatLabel = "2x Cash",
		Description = "Doubles Cash earned from Upload Pad payouts.",
		IconText = "2x$",
		AccentHex = "#39FF88",
	},
	{
		Id = "potion_cash_2",
		Name = "Cash Potion II",
		BoostType = "Cash",
		Tier = 2,
		Order = 2,
		Price = 8000,
		DurationSeconds = 300,
		Multiplier = 3,
		WalkSpeedMult = 1,
		StatLabel = "3x Cash",
		Description = "Triples Cash earned from Upload Pad payouts.",
		IconText = "3x$",
		AccentHex = "#39FF88",
	},
	{
		Id = "potion_cash_3",
		Name = "Cash Potion III",
		BoostType = "Cash",
		Tier = 3,
		Order = 3,
		Price = 150000,
		DurationSeconds = 480,
		Multiplier = 5,
		WalkSpeedMult = 1,
		StatLabel = "5x Cash",
		Description = "Massive 5x Cash multiplier on Upload Pad payouts.",
		IconText = "5x$",
		AccentHex = "#39FF88",
	},
	{
		Id = "potion_slop_1",
		Name = "Slop Potion I",
		BoostType = "Slop",
		Tier = 1,
		Order = 4,
		Price = 400,
		DurationSeconds = 180,
		Multiplier = 2,
		WalkSpeedMult = 1,
		StatLabel = "2x Slop",
		Description = "Doubles manual click & auto worker Slop output.",
		IconText = "2xS",
		AccentHex = "#38E8FF",
	},
	{
		Id = "potion_slop_2",
		Name = "Slop Potion II",
		BoostType = "Slop",
		Tier = 2,
		Order = 5,
		Price = 6500,
		DurationSeconds = 300,
		Multiplier = 3,
		WalkSpeedMult = 1,
		StatLabel = "3x Slop",
		Description = "Triples manual click & auto worker Slop output.",
		IconText = "3xS",
		AccentHex = "#38E8FF",
	},
	{
		Id = "potion_slop_3",
		Name = "Slop Potion III",
		BoostType = "Slop",
		Tier = 3,
		Order = 6,
		Price = 120000,
		DurationSeconds = 480,
		Multiplier = 5,
		WalkSpeedMult = 1,
		StatLabel = "5x Slop",
		Description = "Massive 5x Slop output for clicks and workers.",
		IconText = "5xS",
		AccentHex = "#38E8FF",
	},
	{
		Id = "potion_speed_1",
		Name = "Speed Maker I",
		BoostType = "SpeedMaker",
		Tier = 1,
		Order = 7,
		Price = 600,
		DurationSeconds = 180,
		Multiplier = 1.5,
		WalkSpeedMult = 1.2,
		StatLabel = "1.5x Speed +20% Move",
		Description = "Boosts PC production speed by 1.5x and walk speed by 20%.",
		IconText = "SPD1",
		AccentHex = "#FFD147",
	},
	{
		Id = "potion_speed_2",
		Name = "Speed Maker II",
		BoostType = "SpeedMaker",
		Tier = 2,
		Order = 8,
		Price = 10000,
		DurationSeconds = 300,
		Multiplier = 2,
		WalkSpeedMult = 1.35,
		StatLabel = "2x Speed +35% Move",
		Description = "Boosts PC production speed by 2x and walk speed by 35%.",
		IconText = "SPD2",
		AccentHex = "#FFD147",
	},
	{
		Id = "potion_speed_3",
		Name = "Speed Maker III",
		BoostType = "SpeedMaker",
		Tier = 3,
		Order = 9,
		Price = 180000,
		DurationSeconds = 480,
		Multiplier = 3,
		WalkSpeedMult = 1.5,
		StatLabel = "3x Speed +50% Move",
		Description = "Boosts PC production speed by 3x and walk speed by 50%.",
		IconText = "SPD3",
		AccentHex = "#FFD147",
	},
	{
		Id = "potion_luck_1",
		Name = "Luck Potion I",
		BoostType = "Luck",
		Tier = 1,
		Order = 10,
		Price = 750,
		DurationSeconds = 180,
		Multiplier = 1.5,
		WalkSpeedMult = 1,
		StatLabel = "1.5x Luck (Future)",
		Description = "Increases luck odds by 1.5x for upcoming RNG drops.",
		IconText = "LCK1",
		AccentHex = "#FF4FD8",
	},
	{
		Id = "potion_luck_2",
		Name = "Luck Potion II",
		BoostType = "Luck",
		Tier = 2,
		Order = 11,
		Price = 12000,
		DurationSeconds = 300,
		Multiplier = 2,
		WalkSpeedMult = 1,
		StatLabel = "2x Luck (Future)",
		Description = "Doubles luck odds for upcoming RNG drops.",
		IconText = "LCK2",
		AccentHex = "#FF4FD8",
	},
	{
		Id = "potion_luck_3",
		Name = "Luck Potion III",
		BoostType = "Luck",
		Tier = 3,
		Order = 12,
		Price = 200000,
		DurationSeconds = 480,
		Multiplier = 3,
		WalkSpeedMult = 1,
		StatLabel = "3x Luck (Future)",
		Description = "Triples luck odds for upcoming RNG drops.",
		IconText = "LCK3",
		AccentHex = "#FF4FD8",
	},
}

local BY_ID: { [string]: PotionDef } = {}
for _, def in POTIONS do
	BY_ID[def.Id] = def
end

local function isFinitePositive(val: any): boolean
	return typeof(val) == "number" and val == val and val > 0 and val < math.huge
end

function PotionConfig.IsValidBoostType(value: any): boolean
	return typeof(value) == "string" and SHORT_LABELS[value :: BoostType] ~= nil
end

function PotionConfig.GetPotion(id: any): PotionDef?
	if typeof(id) ~= "string" then
		return nil
	end
	return BY_ID[id]
end

function PotionConfig.GetAll(): { PotionDef }
	local out = table.clone(POTIONS)
	table.sort(out, function(a, b)
		return a.Order < b.Order
	end)
	return out
end

function PotionConfig.GetByBoostType(boostType: BoostType): { PotionDef }
	local out: { PotionDef } = {}
	for _, def in POTIONS do
		if def.BoostType == boostType then
			table.insert(out, def)
		end
	end
	table.sort(out, function(a, b)
		return a.Order < b.Order
	end)
	return out
end

function PotionConfig.SanitizeInventory(raw: any): { [string]: number }
	local clean: { [string]: number } = {}
	if typeof(raw) ~= "table" then
		return clean
	end
	for potId, qty in raw do
		if typeof(potId) == "string" and BY_ID[potId] and isFinitePositive(qty) then
			local count = math.floor(qty)
			if count > 0 then
				clean[potId] = count
			end
		end
	end
	return clean
end

function PotionConfig.SanitizeActivePotions(raw: any): { [string]: ActivePotionState }
	local clean: { [string]: ActivePotionState } = {}
	if typeof(raw) ~= "table" then
		return clean
	end
	for key, entry in raw do
		if typeof(entry) == "table" then
			local def = PotionConfig.GetPotion(entry.PotionId)
			local remaining = entry.RemainingSeconds
			if def and isFinitePositive(remaining) then
				local clampedRemaining = math.min(PotionConfig.MaxDurationSeconds, remaining)
				if clampedRemaining > 0 then
					local boostKey = def.BoostType
					-- Allow key lookup to stay normalized by BoostType
					if key == boostKey or PotionConfig.IsValidBoostType(key) then
						local existing = clean[boostKey]
						if not existing or def.Multiplier >= existing.Multiplier then
							clean[boostKey] = {
								PotionId = def.Id,
								BoostType = boostKey,
								Multiplier = def.Multiplier,
								WalkSpeedMult = def.WalkSpeedMult,
								RemainingSeconds = clampedRemaining,
							}
						end
					end
				end
			end
		end
	end
	return clean
end

local function getActiveMultiplier(active: { [string]: ActivePotionState }?, boostType: BoostType): number
	if typeof(active) ~= "table" then
		return 1
	end
	local entry = active[boostType]
	if typeof(entry) == "table" and isFinitePositive(entry.RemainingSeconds) and isFinitePositive(entry.Multiplier) then
		return math.max(1, entry.Multiplier)
	end
	return 1
end

function PotionConfig.GetCashMultiplier(active: { [string]: ActivePotionState }?): number
	return getActiveMultiplier(active, "Cash")
end

function PotionConfig.GetSlopMultiplier(active: { [string]: ActivePotionState }?): number
	return getActiveMultiplier(active, "Slop")
end

function PotionConfig.GetSpeedMakerProductionMultiplier(active: { [string]: ActivePotionState }?): number
	return getActiveMultiplier(active, "SpeedMaker")
end

function PotionConfig.GetCombinedSlopMultiplier(active: { [string]: ActivePotionState }?): number
	return PotionConfig.GetSlopMultiplier(active) * PotionConfig.GetSpeedMakerProductionMultiplier(active)
end

function PotionConfig.GetWalkSpeedMultiplier(active: { [string]: ActivePotionState }?): number
	if typeof(active) ~= "table" then
		return 1
	end
	local entry = active["SpeedMaker"]
	if typeof(entry) == "table" and isFinitePositive(entry.RemainingSeconds) and isFinitePositive(entry.WalkSpeedMult) then
		return math.max(1, entry.WalkSpeedMult)
	end
	return 1
end

function PotionConfig.GetLuckMultiplier(active: { [string]: ActivePotionState }?): number
	return getActiveMultiplier(active, "Luck")
end

function PotionConfig.GetShortBoostLabel(boostType: BoostType): string
	return SHORT_LABELS[boostType] or tostring(boostType)
end

function PotionConfig.GetAccentHex(boostType: BoostType): string
	return ACCENT_BY_TYPE[boostType] or "#FF4FD8"
end

function PotionConfig.FormatDuration(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	local mins = math.floor(whole / 60)
	local secs = whole % 60
	return string.format("%d:%02d", mins, secs)
end

return PotionConfig
