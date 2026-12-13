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
		ValueMultiplier = 1.0,
		SlopBonus = 0.0,
		AccentHex = "#94A3B8",
		Description = "Starter baseline model. Produces simple AI slop at standard value.",
	},
	[2] = {
		Level = 2,
		Id = "slop_1_5",
		Name = "SlopGPT-1.5 Turbo",
		ParamTag = "7B",
		Cost = 1500,
		ValueMultiplier = 1.25,
		SlopBonus = 0.10,
		AccentHex = "#38E8FF",
		Description = "Faster weights & sharper memes. +25% Cash value & +10% Slop speed.",
	},
	[3] = {
		Level = 3,
		Id = "brainrot_3",
		Name = "Brainrot-3 Pro",
		ParamTag = "32B",
		Cost = 6500,
		ValueMultiplier = 1.60,
		SlopBonus = 0.25,
		AccentHex = "#39FF88",
		Description = "Viral attention heads. x1.60 Cash payout & +25% Slop generation.",
	},
	[4] = {
		Level = 4,
		Id = "hallucina_4",
		Name = "Hallucina-4 Ultra",
		ParamTag = "70B",
		Cost = 22000,
		ValueMultiplier = 2.10,
		SlopBonus = 0.45,
		AccentHex = "#FFD147",
		Description = "Confidently fabricates studio-grade slop at 2.1x upload value.",
	},
	[5] = {
		Level = 5,
		Id = "slopverse_5",
		Name = "SlopVerse-5 Max",
		ParamTag = "405B",
		Cost = 75000,
		ValueMultiplier = 2.80,
		SlopBonus = 0.70,
		AccentHex = "#FF9F1C",
		Description = "Multimodal slop cluster. x2.80 Cash payout & +70% Slop rate.",
	},
	[6] = {
		Level = 6,
		Id = "slop_omega",
		Name = "SlopGPT-Omega",
		ParamTag = "1T AGI",
		Cost = 250000,
		ValueMultiplier = 4.00,
		SlopBonus = 1.00,
		AccentHex = "#FF4FD8",
		Description = "Apex company AGI. Quadruples Cash/Slop & doubles PC generation!",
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

function LLMConfig.GetAllTiers(): { LLMTierDef }
	local out: { LLMTierDef } = {}
	for i = 1, LLMConfig.MaxLevel do
		table.insert(out, LLMConfig.Tiers[i])
	end
	return out
end

return LLMConfig
