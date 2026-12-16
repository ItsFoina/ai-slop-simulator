--!strict
local AchievementConfig = {}

export type AchievementStatKey =
	"TotalUploads"
	| "Rebirths"
	| "MaxLLMLevel"
	| "TotalPCBuilds"
	| "MaxWorkerLevel"
	| "TotalRepairs"

export type AchievementTierDef = {
	Tier: number,
	Label: string,
	ColorHex: string,
	Target: number,
	CashBonus: number,
	BaseCash: number,
	ScaleMult: number,
	Potion: { Id: string, Qty: number },
}

export type AchievementDef = {
	Id: string,
	Title: string,
	Description: string,
	Stat: AchievementStatKey,
	AccentHex: string,
	Tiers: { AchievementTierDef },
}

export type AchievementsState = {
	Stats: { [string]: number },
	ClaimedTiers: { [string]: number },
}

local VALID_STATS: { [AchievementStatKey]: boolean } = {
	TotalUploads = true,
	Rebirths = true,
	MaxLLMLevel = true,
	TotalPCBuilds = true,
	MaxWorkerLevel = true,
	TotalRepairs = true,
}

AchievementConfig.List = {
	{
		Id = "ach_uploads",
		Title = "Slop Tycoon",
		Description = "Upload Slop to Cash",
		Stat = "TotalUploads",
		AccentHex = "#FFD147",
		Tiers = {
			{
				Tier = 1,
				Label = "Bronze",
				ColorHex = "#CD7F32",
				Target = 5,
				CashBonus = 0.03,
				BaseCash = 5000,
				ScaleMult = 15,
				Potion = { Id = "potion_cash_1", Qty = 1 },
			},
			{
				Tier = 2,
				Label = "Silver",
				ColorHex = "#CBD5E1",
				Target = 25,
				CashBonus = 0.05,
				BaseCash = 25000,
				ScaleMult = 30,
				Potion = { Id = "potion_cash_2", Qty = 1 },
			},
			{
				Tier = 3,
				Label = "Gold",
				ColorHex = "#FFD147",
				Target = 100,
				CashBonus = 0.10,
				BaseCash = 120000,
				ScaleMult = 60,
				Potion = { Id = "potion_cash_3", Qty = 1 },
			},
		},
	},
	{
		Id = "ach_rebirths",
		Title = "Serial Founder",
		Description = "Reach Rebirth milestones",
		Stat = "Rebirths",
		AccentHex = "#FF4FD8",
		Tiers = {
			{
				Tier = 1,
				Label = "Bronze",
				ColorHex = "#CD7F32",
				Target = 1,
				CashBonus = 0.03,
				BaseCash = 10000,
				ScaleMult = 20,
				Potion = { Id = "potion_slop_1", Qty = 1 },
			},
			{
				Tier = 2,
				Label = "Silver",
				ColorHex = "#CBD5E1",
				Target = 5,
				CashBonus = 0.05,
				BaseCash = 50000,
				ScaleMult = 40,
				Potion = { Id = "potion_slop_2", Qty = 1 },
			},
			{
				Tier = 3,
				Label = "Gold",
				ColorHex = "#FFD147",
				Target = 15,
				CashBonus = 0.10,
				BaseCash = 250000,
				ScaleMult = 80,
				Potion = { Id = "potion_slop_3", Qty = 1 },
			},
		},
	},
	{
		Id = "ach_llm",
		Title = "AI Singularity",
		Description = "Upgrade Company LLM tier",
		Stat = "MaxLLMLevel",
		AccentHex = "#A78BFA",
		Tiers = {
			{
				Tier = 1,
				Label = "Bronze",
				ColorHex = "#CD7F32",
				Target = 3,
				CashBonus = 0.03,
				BaseCash = 8000,
				ScaleMult = 18,
				Potion = { Id = "potion_speed_1", Qty = 1 },
			},
			{
				Tier = 2,
				Label = "Silver",
				ColorHex = "#CBD5E1",
				Target = 8,
				CashBonus = 0.05,
				BaseCash = 60000,
				ScaleMult = 38,
				Potion = { Id = "potion_speed_2", Qty = 1 },
			},
			{
				Tier = 3,
				Label = "Gold",
				ColorHex = "#FFD147",
				Target = 15,
				CashBonus = 0.10,
				BaseCash = 300000,
				ScaleMult = 75,
				Potion = { Id = "potion_speed_3", Qty = 1 },
			},
		},
	},
	{
		Id = "ach_builds",
		Title = "PC Architect",
		Description = "Build Custom PCs at Workstation",
		Stat = "TotalPCBuilds",
		AccentHex = "#38E8FF",
		Tiers = {
			{
				Tier = 1,
				Label = "Bronze",
				ColorHex = "#CD7F32",
				Target = 1,
				CashBonus = 0.03,
				BaseCash = 4000,
				ScaleMult = 14,
				Potion = { Id = "potion_slop_1", Qty = 1 },
			},
			{
				Tier = 2,
				Label = "Silver",
				ColorHex = "#CBD5E1",
				Target = 5,
				CashBonus = 0.05,
				BaseCash = 30000,
				ScaleMult = 32,
				Potion = { Id = "potion_cash_2", Qty = 1 },
			},
			{
				Tier = 3,
				Label = "Gold",
				ColorHex = "#FFD147",
				Target = 15,
				CashBonus = 0.10,
				BaseCash = 150000,
				ScaleMult = 65,
				Potion = { Id = "potion_cash_3", Qty = 1 },
			},
		},
	},
	{
		Id = "ach_workers",
		Title = "Dream Team",
		Description = "Level up any Worker",
		Stat = "MaxWorkerLevel",
		AccentHex = "#39FF88",
		Tiers = {
			{
				Tier = 1,
				Label = "Bronze",
				ColorHex = "#CD7F32",
				Target = 3,
				CashBonus = 0.03,
				BaseCash = 6000,
				ScaleMult = 16,
				Potion = { Id = "potion_luck_1", Qty = 1 },
			},
			{
				Tier = 2,
				Label = "Silver",
				ColorHex = "#CBD5E1",
				Target = 10,
				CashBonus = 0.05,
				BaseCash = 40000,
				ScaleMult = 35,
				Potion = { Id = "potion_luck_2", Qty = 1 },
			},
			{
				Tier = 3,
				Label = "Gold",
				ColorHex = "#FFD147",
				Target = 20,
				CashBonus = 0.10,
				BaseCash = 200000,
				ScaleMult = 70,
				Potion = { Id = "potion_luck_3", Qty = 1 },
			},
		},
	},
	{
		Id = "ach_repairs",
		Title = "Zero Downtime",
		Description = "Repair broken PCs or Servers",
		Stat = "TotalRepairs",
		AccentHex = "#FF9F1C",
		Tiers = {
			{
				Tier = 1,
				Label = "Bronze",
				ColorHex = "#CD7F32",
				Target = 1,
				CashBonus = 0.03,
				BaseCash = 5000,
				ScaleMult = 15,
				Potion = { Id = "potion_speed_1", Qty = 1 },
			},
			{
				Tier = 2,
				Label = "Silver",
				ColorHex = "#CBD5E1",
				Target = 10,
				CashBonus = 0.05,
				BaseCash = 35000,
				ScaleMult = 32,
				Potion = { Id = "potion_speed_2", Qty = 1 },
			},
			{
				Tier = 3,
				Label = "Gold",
				ColorHex = "#FFD147",
				Target = 35,
				CashBonus = 0.10,
				BaseCash = 160000,
				ScaleMult = 60,
				Potion = { Id = "potion_luck_3", Qty = 1 },
			},
		},
	},
} :: { AchievementDef }

local byId: { [string]: AchievementDef } = {}
local totalTiers = 0
for _, def in AchievementConfig.List do
	byId[def.Id] = def
	totalTiers += #def.Tiers
end

local function isFiniteNumber(val: any): boolean
	return typeof(val) == "number" and val == val and val < math.huge and val > -math.huge
end

function AchievementConfig.GetAchievement(id: string): AchievementDef?
	return byId[id]
end

function AchievementConfig.GetTotalTierCount(): number
	return totalTiers
end

function AchievementConfig.CreateDefaultState(): AchievementsState
	return {
		Stats = {},
		ClaimedTiers = {},
	}
end

function AchievementConfig.SanitizeState(raw: any): AchievementsState
	local clean = AchievementConfig.CreateDefaultState()
	if typeof(raw) ~= "table" then
		return clean
	end

	if typeof(raw.Stats) == "table" then
		for k, v in raw.Stats do
			if typeof(k) == "string" and VALID_STATS[k :: AchievementStatKey] and isFiniteNumber(v) and v >= 0 then
				clean.Stats[k] = math.floor(v)
			end
		end
	end

	if typeof(raw.ClaimedTiers) == "table" then
		for achId, tierVal in raw.ClaimedTiers do
			local def = if typeof(achId) == "string" then byId[achId] else nil
			if def and isFiniteNumber(tierVal) and tierVal >= 1 then
				clean.ClaimedTiers[achId] = math.clamp(math.floor(tierVal), 0, #def.Tiers)
			end
		end
	end

	return clean
end

function AchievementConfig.GetStatValue(profile: any, statKey: AchievementStatKey): number
	if typeof(profile) ~= "table" then
		return 0
	end
	local persisted = 0
	if typeof(profile.Achievements) == "table" and typeof(profile.Achievements.Stats) == "table" then
		local rawVal = profile.Achievements.Stats[statKey]
		if isFiniteNumber(rawVal) and rawVal > 0 then
			persisted = math.floor(rawVal)
		end
	end

	local live = 0
	if statKey == "Rebirths" then
		if isFiniteNumber(profile.Rebirths) and profile.Rebirths > 0 then
			live = math.floor(profile.Rebirths)
		end
	elseif statKey == "MaxLLMLevel" then
		if isFiniteNumber(profile.LLMLevel) and profile.LLMLevel > 0 then
			live = math.floor(profile.LLMLevel)
		end
	elseif statKey == "TotalPCBuilds" then
		if typeof(profile.CustomPCs) == "table" then
			local cnt = 0
			for _ in profile.CustomPCs do
				cnt += 1
			end
			live = cnt
		end
	elseif statKey == "MaxWorkerLevel" then
		if typeof(profile.Workers) == "table" then
			for _, w in profile.Workers do
				if typeof(w) == "table" and isFiniteNumber(w.Level) and w.Level > live then
					live = math.floor(w.Level)
				end
			end
		end
	end

	return math.max(persisted, live)
end

function AchievementConfig.GetCashMultiplier(achState: AchievementsState?): number
	if typeof(achState) ~= "table" or typeof(achState.ClaimedTiers) ~= "table" then
		return 1
	end
	local bonus = 0
	for achId, claimedCount in achState.ClaimedTiers do
		local def = byId[achId]
		if def and isFiniteNumber(claimedCount) and claimedCount > 0 then
			local maxTier = math.clamp(math.floor(claimedCount), 0, #def.Tiers)
			for i = 1, maxTier do
				bonus += def.Tiers[i].CashBonus
			end
		end
	end
	return math.floor((1 + bonus) * 100 + 0.5) / 100
end

return AchievementConfig
