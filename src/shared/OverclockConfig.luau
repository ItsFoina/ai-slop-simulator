--!strict
local OverclockConfig = {}

export type OverclockMode = "Off" | "Turbo" | "Extreme"

export type OverclockTierDef = {
	Id: OverclockMode,
	Name: string,
	SlopBonus: number,
	BreakChancePerTick: number,
	AccentHex: string,
	OutputLabel: string,
	RiskLabel: string,
	Description: string,
	Order: number,
}

OverclockConfig.ManualClickBreakMultiplier = 0.35
OverclockConfig.PlayerRepairHoldSeconds = 1.5
OverclockConfig.PlayerServerMaintainHoldSeconds = 1.8
OverclockConfig.MaxOperatorDistance = 18
OverclockConfig.MaxRepairDistance = 16
OverclockConfig.ServerBreakChancePerTick = 0.007
OverclockConfig.ServerOverclockBreakMultiplier = {
	Off = 1.0,
	Turbo = 1.4,
	Extreme = 2.0,
} :: { [string]: number }

OverclockConfig.Tiers = {
	Off = {
		Id = "Off",
		Name = "Standard (Off)",
		SlopBonus = 0,
		BreakChancePerTick = 0,
		AccentHex = "#94A3B8",
		OutputLabel = "+0% Output",
		RiskLabel = "Safe (0% Risk)",
		Description = "Standard clock speeds. GPUs stay cool and never overheat.",
		Order = 1,
	},
	Turbo = {
		Id = "Turbo",
		Name = "Turbo Overclock",
		SlopBonus = 0.40,
		BreakChancePerTick = 0.012,
		AccentHex = "#FFD147",
		OutputLabel = "+40% Output",
		RiskLabel = "Low GPU Risk",
		Description = "Boosts all PCs +40%. Occasional VGA overheating requires repair.",
		Order = 2,
	},
	Extreme = {
		Id = "Extreme",
		Name = "Extreme Overclock",
		SlopBonus = 0.85,
		BreakChancePerTick = 0.030,
		AccentHex = "#FF5A5F",
		OutputLabel = "+85% Output",
		RiskLabel = "High GPU Risk",
		Description = "Supercharges all PCs +85%! High risk of VGA breakdown.",
		Order = 3,
	},
} :: { [string]: OverclockTierDef }

function OverclockConfig.GetTier(mode: any): OverclockTierDef?
	if typeof(mode) ~= "string" then
		return nil
	end
	return OverclockConfig.Tiers[mode]
end

function OverclockConfig.IsValidMode(mode: any): boolean
	return OverclockConfig.GetTier(mode) ~= nil
end

function OverclockConfig.GetMultiplier(mode: any): number
	local tier = OverclockConfig.GetTier(mode)
	if not tier then
		return 1.0
	end
	return 1.0 + tier.SlopBonus
end

function OverclockConfig.GetServerBreakChance(mode: any): number
	local mult = if typeof(mode) == "string"
		then (OverclockConfig.ServerOverclockBreakMultiplier[mode] or 1.0)
		else 1.0
	return OverclockConfig.ServerBreakChancePerTick * mult
end

function OverclockConfig.GetSortedTiers(): { OverclockTierDef }
	local list: { OverclockTierDef } = {}
	for _, tier in OverclockConfig.Tiers do
		table.insert(list, tier)
	end
	table.sort(list, function(a, b)
		return a.Order < b.Order
	end)
	return list
end

return OverclockConfig
