--!strict
local RebirthConfig = {}

export type BuildingTierDef = {
	Tier: number,
	MinRebirths: number,
	Name: string,
	HeaderText: string,
	AccentHex: string,
	WallHex: string,
	GlassHex: string,
	FloorHex: string,
	ExtraDecor: number,
}

export type MilestoneInfo = {
	Milestone: number,
	IsMajor: boolean,
	BuildingTier: BuildingTierDef,
	GiftLabel: string,
	RewardId: string,
}

RebirthConfig.BaseMultiplier = 1.0
RebirthConfig.MultiplierPerRebirth = 0.5
RebirthConfig.BaseCost = 10000
RebirthConfig.CostGrowth = 1.65
RebirthConfig.MilestoneInterval = 5

RebirthConfig.BuildingTiers = {
	{
		Tier = 0,
		MinRebirths = 0,
		Name = "Starter Office",
		HeaderText = "AI SLOP HQ — FLOOR 1",
		AccentHex = "#38E8FF",
		WallHex = "#141923",
		GlassHex = "#38E8FF",
		FloorHex = "#1E2636",
		ExtraDecor = 0,
	},
	{
		Tier = 1,
		MinRebirths = 5,
		Name = "Neon Studio HQ",
		HeaderText = "AI SLOP HQ — NEON STUDIO (R5)",
		AccentHex = "#39FF88",
		WallHex = "#13221C",
		GlassHex = "#39FF88",
		FloorHex = "#1B2B25",
		ExtraDecor = 1,
	},
	{
		Tier = 2,
		MinRebirths = 10,
		Name = "Executive Gold Tower",
		HeaderText = "AI SLOP HQ — GOLD TOWER (R10)",
		AccentHex = "#FFD147",
		WallHex = "#221D11",
		GlassHex = "#FFD147",
		FloorHex = "#2B2416",
		ExtraDecor = 2,
	},
	{
		Tier = 3,
		MinRebirths = 15,
		Name = "Cyber Megacorp",
		HeaderText = "AI SLOP HQ — CYBER CORP (R15)",
		AccentHex = "#FF4FD8",
		WallHex = "#211226",
		GlassHex = "#FF4FD8",
		FloorHex = "#271930",
		ExtraDecor = 3,
	},
	{
		Tier = 4,
		MinRebirths = 20,
		Name = "Quantum Empire HQ",
		HeaderText = "AI SLOP HQ — QUANTUM EMPIRE (R20+)",
		AccentHex = "#A855F7",
		WallHex = "#17112B",
		GlassHex = "#A855F7",
		FloorHex = "#21193B",
		ExtraDecor = 4,
	},
} :: { BuildingTierDef }

function RebirthConfig.GetMoneyMultiplier(rebirths: number): number
	local clean = math.max(0, math.floor(rebirths))
	return RebirthConfig.BaseMultiplier + clean * RebirthConfig.MultiplierPerRebirth
end

function RebirthConfig.GetRebirthCost(currentRebirths: number): number
	local clean = math.max(0, math.floor(currentRebirths))
	local raw = RebirthConfig.BaseCost * (RebirthConfig.CostGrowth ^ clean)
	return math.floor(raw / 100 + 0.5) * 100
end

function RebirthConfig.IsMilestone(rebirths: number): boolean
	local clean = math.floor(rebirths)
	return clean > 0 and (clean % RebirthConfig.MilestoneInterval == 0)
end

function RebirthConfig.IsMajorMilestone(rebirths: number): boolean
	local clean = math.floor(rebirths)
	return clean > 0 and (clean % (RebirthConfig.MilestoneInterval * 2) == 0)
end

function RebirthConfig.GetNextMilestone(currentRebirths: number): number
	local clean = math.max(0, math.floor(currentRebirths))
	return (math.floor(clean / RebirthConfig.MilestoneInterval) + 1) * RebirthConfig.MilestoneInterval
end

function RebirthConfig.GetBuildingTier(rebirths: number): BuildingTierDef
	local clean = math.max(0, math.floor(rebirths))
	local chosen = RebirthConfig.BuildingTiers[1]
	for _, tierDef in RebirthConfig.BuildingTiers do
		if clean >= tierDef.MinRebirths then
			chosen = tierDef
		end
	end
	return chosen
end

function RebirthConfig.GetMilestoneInfo(milestoneRebirth: number): MilestoneInfo
	local clean = math.max(RebirthConfig.MilestoneInterval, math.floor(milestoneRebirth))
	local isMajor = RebirthConfig.IsMajorMilestone(clean)
	local giftLabel = if isMajor then "Major Milestone Gift (Coming Soon)" else "Small Milestone Gift (Coming Soon)"
	return {
		Milestone = clean,
		IsMajor = isMajor,
		BuildingTier = RebirthConfig.GetBuildingTier(clean),
		GiftLabel = giftLabel,
		RewardId = "r_" .. tostring(clean),
	}
end

return RebirthConfig
