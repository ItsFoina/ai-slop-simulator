--!strict
local LLMConfig = {}

export type LLMTierDef = {
	Level: number,
	Id: string,
	Name: string,
	ParamTag: string,
	Cost: number,
	ValueMultiplier: number,
	SlopBonus: number,
	StorageMultiplier: number,
	AccentHex: string,
	Description: string,
}

LLMConfig.MaxLevel = 6

LLMConfig.Tiers = {
	[1] = {
		Level = 1,
		Id = "slop_0_5",
		Name = "SlopGPT-0.5",
		ParamTag = "0.5B",
		Cost = 0,
		ValueMultiplier = 1.00,
		SlopBonus = 0.0,
		StorageMultiplier = 1.00,
		AccentHex = "#94A3B8",
		Description = "Starter baseline model. Produces simple AI slop at standard value.",
	},
	[2] = {
		Level = 2,
		Id = "slop_1_5",
		Name = "SlopGPT-1.5 Turbo",
		ParamTag = "7B",
		Cost = 3500,
		ValueMultiplier = 1.25,
		SlopBonus = 0.10,
		StorageMultiplier = 1.25,
		AccentHex = "#38E8FF",
		Description = "Faster weights & sharper memes. x1.25 Cash value, +10% Slop speed & x1.25 storage.",
	},
	[3] = {
		Level = 3,
		Id = "brainrot_3",
		Name = "Brainrot-3 Pro",
		ParamTag = "32B",
		Cost = 18000,
		ValueMultiplier = 1.55,
		SlopBonus = 0.22,
		StorageMultiplier = 1.65,
		AccentHex = "#39FF88",
		Description = "Viral attention heads. x1.55 Cash payout, +22% Slop speed & x1.65 storage.",
	},
	[4] = {
		Level = 4,
		Id = "hallucina_4",
		Name = "Hallucina-4 Ultra",
		ParamTag = "70B",
		Cost = 85000,
		ValueMultiplier = 2.00,
		SlopBonus = 0.38,
		StorageMultiplier = 2.25,
		AccentHex = "#FFD147",
		Description = "Frontier hallucination engine. x2.00 Cash value, +38% Slop speed & x2.25 storage.",
	},
	[5] = {
		Level = 5,
		Id = "slopverse_5",
		Name = "SlopVerse-5 Max",
		ParamTag = "405B",
		Cost = 380000,
		ValueMultiplier = 2.60,
		SlopBonus = 0.58,
		StorageMultiplier = 3.20,
		AccentHex = "#FF9F1C",
		Description = "Multimodal meme factory. x2.60 Cash payout, +58% Slop speed & x3.20 storage.",
	},
	[6] = {
		Level = 6,
		Id = "slop_omega",
		Name = "SlopGPT-Omega",
		ParamTag = "1T AGI",
		Cost = 1800000,
		ValueMultiplier = 3.50,
		SlopBonus = 0.85,
		StorageMultiplier = 4.50,
		AccentHex = "#FF4FD8",
		Description = "Singularity-class content engine. x3.50 Cash value, +85% Slop speed & x4.50 storage.",
	},
} :: { [number]: LLMTierDef }

function LLMConfig.ClampLevel(level: any): number
	if typeof(level) ~= "number" or level ~= level then
		return 1
	end
	return math.clamp(math.floor(level), 1, LLMConfig.MaxLevel)
end

function LLMConfig.GetTier(level: any): LLMTierDef
	local clean = LLMConfig.ClampLevel(level)
	return LLMConfig.Tiers[clean]
end

function LLMConfig.GetNextTier(level: any): LLMTierDef?
	local clean = LLMConfig.ClampLevel(level)
	if clean >= LLMConfig.MaxLevel then
		return nil
	end
	return LLMConfig.Tiers[clean + 1]
end

function LLMConfig.GetValueMultiplier(level: any): number
	return LLMConfig.GetTier(level).ValueMultiplier
end

function LLMConfig.GetSlopMultiplier(level: any): number
	return 1.0 + LLMConfig.GetTier(level).SlopBonus
end

function LLMConfig.GetStorageMultiplier(level: any): number
	return LLMConfig.GetTier(level).StorageMultiplier
end

function LLMConfig.GetAllTiers(): { LLMTierDef }
	local out: { LLMTierDef } = {}
	for i = 1, LLMConfig.MaxLevel do
		table.insert(out, LLMConfig.Tiers[i])
	end
	return out
end

return LLMConfig
