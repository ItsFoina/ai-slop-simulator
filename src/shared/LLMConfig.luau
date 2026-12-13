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

LLMConfig.MaxLevel = 15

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
	[7] = {
		Level = 7,
		Id = "slop_titan_7",
		Name = "SlopTitan-7 Prime",
		ParamTag = "2.5T",
		Cost = 7500000,
		ValueMultiplier = 4.40,
		SlopBonus = 1.10,
		StorageMultiplier = 6.00,
		AccentHex = "#60A5FA",
		Description = "Scaled Mixture-of-Memes weights. x4.40 Cash payout, +110% Slop speed & x6.00 storage.",
	},
	[8] = {
		Level = 8,
		Id = "brainrot_hyper_8",
		Name = "Brainrot-8 Hyper",
		ParamTag = "10T",
		Cost = 30000000,
		ValueMultiplier = 5.50,
		SlopBonus = 1.40,
		StorageMultiplier = 8.00,
		AccentHex = "#2DD4BF",
		Description = "Hyper-virality tokenizer. x5.50 Cash payout, +140% Slop speed & x8.00 storage.",
	},
	[9] = {
		Level = 9,
		Id = "hallucina_nova_9",
		Name = "Hallucina-9 Nova",
		ParamTag = "40T",
		Cost = 120000000,
		ValueMultiplier = 6.80,
		SlopBonus = 1.70,
		StorageMultiplier = 10.50,
		AccentHex = "#FB923C",
		Description = "Self-reinforcing feed synthesizer. x6.80 Cash payout, +170% Slop speed & x10.50 storage.",
	},
	[10] = {
		Level = 10,
		Id = "slop_singularity_10",
		Name = "Slopularity-10 Core",
		ParamTag = "150T",
		Cost = 480000000,
		ValueMultiplier = 8.20,
		SlopBonus = 2.05,
		StorageMultiplier = 13.50,
		AccentHex = "#A855F7",
		Description = "Post-benchmark algorithmic core. x8.20 Cash payout, +205% Slop speed & x13.50 storage.",
	},
	[11] = {
		Level = 11,
		Id = "memegod_11",
		Name = "MemeGod-11 Neural",
		ParamTag = "500T",
		Cost = 1900000000,
		ValueMultiplier = 9.80,
		SlopBonus = 2.40,
		StorageMultiplier = 17.00,
		AccentHex = "#34D399",
		Description = "Neural trend oracle. x9.80 Cash payout, +240% Slop speed & x17.00 storage.",
	},
	[12] = {
		Level = 12,
		Id = "slop_aether_12",
		Name = "AetherSlop-12",
		ParamTag = "2Q",
		Cost = 7500000000,
		ValueMultiplier = 11.60,
		SlopBonus = 2.80,
		StorageMultiplier = 21.00,
		AccentHex = "#818CF8",
		Description = "Orbital inference swarm. x11.60 Cash payout, +280% Slop speed & x21.00 storage.",
	},
	[13] = {
		Level = 13,
		Id = "chronos_llm_13",
		Name = "ChronosLLM-13",
		ParamTag = "10Q",
		Cost = 30000000000,
		ValueMultiplier = 13.50,
		SlopBonus = 3.20,
		StorageMultiplier = 25.50,
		AccentHex = "#FBBF24",
		Description = "Pre-renders tomorrow's memes today. x13.50 Cash payout, +320% Slop speed & x25.50 storage.",
	},
	[14] = {
		Level = 14,
		Id = "multiverse_agi_14",
		Name = "Multiverse-14 AGI",
		ParamTag = "50Q",
		Cost = 120000000000,
		ValueMultiplier = 15.60,
		SlopBonus = 3.60,
		StorageMultiplier = 31.00,
		AccentHex = "#F472B6",
		Description = "Cross-reality engagement engine. x15.60 Cash payout, +360% Slop speed & x31.00 storage.",
	},
	[15] = {
		Level = 15,
		Id = "slop_infinity_15",
		Name = "SlopGPT-Infinity",
		ParamTag = "∞ OMNI",
		Cost = 500000000000,
		ValueMultiplier = 18.00,
		SlopBonus = 4.00,
		StorageMultiplier = 40.00,
		AccentHex = "#FFD147",
		Description = "Apex omniverse slop singularity. x18.00 Cash payout, +400% Slop speed & x40.00 storage!",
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
