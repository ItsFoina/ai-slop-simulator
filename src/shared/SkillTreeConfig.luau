--!strict
local SkillTreeConfig = {}

export type SkillBranch = "Core" | "Economy" | "Production" | "Expansion" | "Mobility" | "Operations" | "Future"

export type SkillNodeDef = {
	Id: string,
	Name: string,
	ShortName: string,
	Branch: SkillBranch,
	IconText: string,
	AccentHex: string,
	MaxLevel: number,
	Costs: { number },
	Requires: { [string]: number },
	PosX: number,
	PosY: number,
	IsRoot: boolean?,
	IsComingSoon: boolean?,
	ComingSoonTag: string?,
	Description: string,
	FormatEffect: (level: number) -> string,
}

export type SkillEdge = {
	From: string,
	To: string,
}

SkillTreeConfig.BaseWalkSpeed = 16

SkillTreeConfig.WorkerCaps = {
	[0] = 2,
	[1] = 4,
	[2] = 7,
	[3] = 11,
	[4] = 15,
} :: { [number]: number }

SkillTreeConfig.Nodes = {
	-- Row 1: Root
	core_startup = {
		Id = "core_startup",
		Name = "AI Startup Core",
		ShortName = "Startup Core",
		Branch = "Core",
		IconText = "HQ",
		AccentHex = "#38E8FF",
		MaxLevel = 1,
		Costs = { 0 },
		Requires = {},
		PosX = 0.50,
		PosY = 0.08,
		IsRoot = true,
		Description = "Foundation of your AI company. Unlocks all skill branches.",
		FormatEffect = function(_level: number): string
			return "Core Active"
		end,
	},

	-- Row 2: Tier 1 Core Branches
	money_mult = {
		Id = "money_mult",
		Name = "Money Multiplier",
		ShortName = "Money Mult",
		Branch = "Economy",
		IconText = "$",
		AccentHex = "#FFD147",
		MaxLevel = 5,
		Costs = { 800, 3000, 12000, 45000, 160000 },
		Requires = { core_startup = 1 },
		PosX = 0.18,
		PosY = 0.24,
		Description = "Permanently increases Cash earned from every Slop upload (+12% per level).",
		FormatEffect = function(lvl: number): string
			return string.format("+%d%% Cash/Slop", lvl * 12)
		end,
	},
	player_speed = {
		Id = "player_speed",
		Name = "Player Speed",
		ShortName = "Move Speed",
		Branch = "Mobility",
		IconText = "SPD",
		AccentHex = "#39FF88",
		MaxLevel = 5,
		Costs = { 600, 2200, 8000, 28000, 95000 },
		Requires = { core_startup = 1 },
		PosX = 0.50,
		PosY = 0.24,
		Description = "Boosts your walking speed permanently (+12% WalkSpeed per level).",
		FormatEffect = function(lvl: number): string
			return string.format("+%d%% WalkSpeed (%.1f)", lvl * 12, SkillTreeConfig.BaseWalkSpeed * (1 + lvl * 0.12))
		end,
	},
	pc_slots = {
		Id = "pc_slots",
		Name = "PC Slot Expansion",
		ShortName = "PC Slots",
		Branch = "Expansion",
		IconText = "PC",
		AccentHex = "#38E8FF",
		MaxLevel = 4,
		Costs = { 1500, 7500, 35000, 150000 },
		Requires = { core_startup = 1 },
		PosX = 0.82,
		PosY = 0.24,
		Description = "Unlocks additional PC desk rows in your office (+2 PC slots per level, up to 10).",
		FormatEffect = function(lvl: number): string
			return string.format("%d / 10 PC Slots", math.min(10, 2 + lvl * 2))
		end,
	},

	-- Row 3: Tier 2 Output & Workforce
	slop_boost = {
		Id = "slop_boost",
		Name = "Slop Efficiency",
		ShortName = "Slop Boost",
		Branch = "Production",
		IconText = "SLP",
		AccentHex = "#38E8FF",
		MaxLevel = 5,
		Costs = { 1200, 5000, 20000, 80000, 300000 },
		Requires = { money_mult = 1 },
		PosX = 0.18,
		PosY = 0.41,
		Description = "Optimizes every automated PC pipeline to generate +10% global Slop/s per level.",
		FormatEffect = function(lvl: number): string
			return string.format("+%d%% Global Slop/s", lvl * 10)
		end,
	},
	click_mastery = {
		Id = "click_mastery",
		Name = "Click Overdrive",
		ShortName = "Click Boost",
		Branch = "Production",
		IconText = "CLK",
		AccentHex = "#FF4FD8",
		MaxLevel = 5,
		Costs = { 1000, 4500, 18000, 75000, 280000 },
		Requires = { player_speed = 1 },
		PosX = 0.50,
		PosY = 0.41,
		Description = "Supercharges manual typing when using PCs (+20% Click Slop per level).",
		FormatEffect = function(lvl: number): string
			return string.format("+%d%% Click Slop", lvl * 20)
		end,
	},
	worker_slots = {
		Id = "worker_slots",
		Name = "Worker Capacity",
		ShortName = "Worker Slots",
		Branch = "Expansion",
		IconText = "STF",
		AccentHex = "#A855F7",
		MaxLevel = 4,
		Costs = { 2000, 10000, 48000, 200000 },
		Requires = { pc_slots = 1 },
		PosX = 0.82,
		PosY = 0.41,
		Description = "Expands your maximum company team roster (2 -> 4 -> 7 -> 11 -> 15 workers).",
		FormatEffect = function(lvl: number): string
			local cap = SkillTreeConfig.WorkerCaps[math.clamp(lvl, 0, 4)] or 15
			return string.format("%d Max Workers", cap)
		end,
	},

	-- Row 4: Tier 3 Monetization, Storage & Training
	money_surge = {
		Id = "money_surge",
		Name = "Viral Monetization",
		ShortName = "Viral Profit",
		Branch = "Economy",
		IconText = "$$",
		AccentHex = "#FF9F1C",
		MaxLevel = 5,
		Costs = { 120000, 450000, 1500000, 5000000, 18000000 },
		Requires = { slop_boost = 2 },
		PosX = 0.18,
		PosY = 0.58,
		Description = "Supercharges viral monetization for massive permanent Cash payouts (+20% per level).",
		FormatEffect = function(lvl: number): string
			return string.format("+%d%% Extra Cash", lvl * 20)
		end,
	},
	storage_matrix = {
		Id = "storage_matrix",
		Name = "Cloud Compression",
		ShortName = "Slop Storage",
		Branch = "Production",
		IconText = "CAP",
		AccentHex = "#22D3EE",
		MaxLevel = 5,
		Costs = { 5000, 25000, 120000, 550000, 2500000 },
		Requires = { click_mastery = 1 },
		PosX = 0.50,
		PosY = 0.58,
		Description = "Compresses Slop cache buffers across all servers (+15% Max Slop capacity per level).",
		FormatEffect = function(lvl: number): string
			return string.format("+%d%% Max Slop", lvl * 15)
		end,
	},
	worker_training = {
		Id = "worker_training",
		Name = "Staff Academy",
		ShortName = "Staff Boost",
		Branch = "Expansion",
		IconText = "TRN",
		AccentHex = "#C084FC",
		MaxLevel = 5,
		Costs = { 15000, 65000, 280000, 1200000, 5000000 },
		Requires = { worker_slots = 2 },
		PosX = 0.82,
		PosY = 0.58,
		Description = "Trains all PC Workers to prompt faster (+10% Worker Slop output per level).",
		FormatEffect = function(lvl: number): string
			return string.format("+%d%% Staff Output", lvl * 10)
		end,
	},

	-- Row 5: Tier 4 Endgame & Operations Reliability
	money_apex = {
		Id = "money_apex",
		Name = "Slop Monopoly",
		ShortName = "Slop Monopoly",
		Branch = "Economy",
		IconText = "$$$",
		AccentHex = "#FACC15",
		MaxLevel = 5,
		Costs = { 25000000, 100000000, 400000000, 1600000000, 6500000000 },
		Requires = { money_surge = 3 },
		PosX = 0.18,
		PosY = 0.75,
		Description = "Dominates platform feeds at galactic scale (+30% Apex Cash payout per level).",
		FormatEffect = function(lvl: number): string
			return string.format("+%d%% Apex Cash", lvl * 30)
		end,
	},
	thermal_shield = {
		Id = "thermal_shield",
		Name = "Thermal Cooling",
		ShortName = "Break Shield",
		Branch = "Operations",
		IconText = "CLD",
		AccentHex = "#60A5FA",
		MaxLevel = 5,
		Costs = { 12000, 55000, 240000, 1000000, 4000000 },
		Requires = { storage_matrix = 1 },
		PosX = 0.50,
		PosY = 0.75,
		Description = "Liquid-cooling protection that reduces PC VGA & Server breakdown risk (-10% per level).",
		FormatEffect = function(lvl: number): string
			return string.format("-%d%% Break Risk", lvl * 10)
		end,
	},
	quick_repair = {
		Id = "quick_repair",
		Name = "Rapid Diagnostics",
		ShortName = "Fast Repair",
		Branch = "Operations",
		IconText = "FIX",
		AccentHex = "#34D399",
		MaxLevel = 4,
		Costs = { 10000, 45000, 220000, 1500000 },
		Requires = { worker_training = 1 },
		PosX = 0.82,
		PosY = 0.75,
		Description = "Speeds up both manual hold repairs and roaming technician fixes (-12% repair time per level).",
		FormatEffect = function(lvl: number): string
			return string.format("-%d%% Repair Time", lvl * 12)
		end,
	},

	-- Row 6: Future
	future_branch = {
		Id = "future_branch",
		Name = "Mystery Tech",
		ShortName = "New Feature",
		Branch = "Future",
		IconText = "?",
		AccentHex = "#FF4FD8",
		MaxLevel = 1,
		Costs = { 0 },
		Requires = { thermal_shield = 2 },
		PosX = 0.50,
		PosY = 0.91,
		IsComingSoon = true,
		ComingSoonTag = "COMING SOON",
		Description = "Reserved branch for upcoming major company systems & automation tech.",
		FormatEffect = function(_lvl: number): string
			return "Coming Soon"
		end,
	},
} :: { [string]: SkillNodeDef }

SkillTreeConfig.NodeOrder = {
	"core_startup",
	"money_mult",
	"player_speed",
	"pc_slots",
	"slop_boost",
	"click_mastery",
	"worker_slots",
	"money_surge",
	"storage_matrix",
	"worker_training",
	"money_apex",
	"thermal_shield",
	"quick_repair",
	"future_branch",
}

local edges: { SkillEdge } = {}
for _, nodeId in SkillTreeConfig.NodeOrder do
	local node = SkillTreeConfig.Nodes[nodeId]
	if node then
		for parentId in node.Requires do
			table.insert(edges, { From = parentId, To = nodeId })
		end
	end
end
SkillTreeConfig.Edges = edges

function SkillTreeConfig.CreateDefaultLevels(): { [string]: number }
	return {
		core_startup = 1,
	}
end

function SkillTreeConfig.GetNode(nodeId: any): SkillNodeDef?
	if typeof(nodeId) ~= "string" then
		return nil
	end
	return SkillTreeConfig.Nodes[nodeId]
end

function SkillTreeConfig.SanitizeLevels(raw: any): { [string]: number }
	local clean = SkillTreeConfig.CreateDefaultLevels()
	if typeof(raw) ~= "table" then
		return clean
	end
	for key, val in raw do
		if typeof(key) == "string" then
			local node = SkillTreeConfig.Nodes[key]
			if node and not node.IsRoot and not node.IsComingSoon and typeof(val) == "number" and val == val then
				local clamped = math.clamp(math.floor(val), 0, node.MaxLevel)
				if clamped > 0 then
					clean[key] = clamped
				end
			end
		end
	end
	clean.core_startup = 1
	return clean
end

function SkillTreeConfig.GetLevel(levels: { [string]: number }?, nodeId: string): number
	local node = SkillTreeConfig.Nodes[nodeId]
	if not node then
		return 0
	end
	if node.IsRoot then
		return 1
	end
	if typeof(levels) ~= "table" then
		return 0
	end
	local raw = levels[nodeId]
	if typeof(raw) ~= "number" or raw ~= raw then
		return 0
	end
	return math.clamp(math.floor(raw), 0, node.MaxLevel)
end

function SkillTreeConfig.AreRequirementsMet(levels: { [string]: number }?, nodeId: string): (boolean, string?)
	local node = SkillTreeConfig.Nodes[nodeId]
	if not node then
		return false, "Invalid skill node"
	end
	for _, parentId in SkillTreeConfig.NodeOrder do
		local reqLvl = node.Requires[parentId]
		if reqLvl and reqLvl > 0 then
			local curParent = SkillTreeConfig.GetLevel(levels, parentId)
			if curParent < reqLvl then
				local parentDef = SkillTreeConfig.Nodes[parentId]
				local parentName = if parentDef then parentDef.Name else parentId
				return false, string.format("Requires %s Lv.%d", parentName, reqLvl)
			end
		end
	end
	return true, nil
end

function SkillTreeConfig.GetNextCost(levels: { [string]: number }?, nodeId: string): number?
	local node = SkillTreeConfig.Nodes[nodeId]
	if not node or node.IsRoot or node.IsComingSoon then
		return nil
	end
	local cur = SkillTreeConfig.GetLevel(levels, nodeId)
	if cur >= node.MaxLevel then
		return nil
	end
	return node.Costs[cur + 1]
end

function SkillTreeConfig.CanAffordAny(levels: { [string]: number }?, cash: number): boolean
	if typeof(cash) ~= "number" or cash ~= cash then
		return false
	end
	for _, nodeId in SkillTreeConfig.NodeOrder do
		local cost = SkillTreeConfig.GetNextCost(levels, nodeId)
		if cost and cash >= cost then
			local met = SkillTreeConfig.AreRequirementsMet(levels, nodeId)
			if met then
				return true
			end
		end
	end
	return false
end

function SkillTreeConfig.GetMoneyMultiplier(levels: { [string]: number }?): number
	local multLvl = SkillTreeConfig.GetLevel(levels, "money_mult")
	local surgeLvl = SkillTreeConfig.GetLevel(levels, "money_surge")
	local apexLvl = SkillTreeConfig.GetLevel(levels, "money_apex")
	return 1.0 + multLvl * 0.12 + surgeLvl * 0.20 + apexLvl * 0.30
end

function SkillTreeConfig.GetSlopMultiplier(levels: { [string]: number }?): number
	return 1.0 + SkillTreeConfig.GetLevel(levels, "slop_boost") * 0.10
end

function SkillTreeConfig.GetClickMultiplier(levels: { [string]: number }?): number
	return 1.0 + SkillTreeConfig.GetLevel(levels, "click_mastery") * 0.20
end

function SkillTreeConfig.GetStorageMultiplier(levels: { [string]: number }?): number
	return 1.0 + SkillTreeConfig.GetLevel(levels, "storage_matrix") * 0.15
end

function SkillTreeConfig.GetWorkerMultiplier(levels: { [string]: number }?): number
	return 1.0 + SkillTreeConfig.GetLevel(levels, "worker_training") * 0.10
end

function SkillTreeConfig.GetBreakChanceMultiplier(levels: { [string]: number }?): number
	return math.max(0.25, 1.0 - SkillTreeConfig.GetLevel(levels, "thermal_shield") * 0.10)
end

function SkillTreeConfig.GetRepairDurationMultiplier(levels: { [string]: number }?): number
	return math.max(0.35, 1.0 - SkillTreeConfig.GetLevel(levels, "quick_repair") * 0.12)
end

function SkillTreeConfig.GetSpeedMultiplier(levels: { [string]: number }?): number
	local spdLvl = SkillTreeConfig.GetLevel(levels, "player_speed")
	return 1.0 + spdLvl * 0.12
end

function SkillTreeConfig.GetWalkSpeed(levels: { [string]: number }?): number
	return SkillTreeConfig.BaseWalkSpeed * SkillTreeConfig.GetSpeedMultiplier(levels)
end

function SkillTreeConfig.GetUnlockedPCRows(levels: { [string]: number }?): number
	return math.clamp(1 + SkillTreeConfig.GetLevel(levels, "pc_slots"), 1, 5)
end

function SkillTreeConfig.GetMaxPCSlots(levels: { [string]: number }?): number
	return SkillTreeConfig.GetUnlockedPCRows(levels) * 2
end

function SkillTreeConfig.GetRequiredPCSlotLevel(slotIndex: number): number
	if typeof(slotIndex) ~= "number" or slotIndex < 1 or slotIndex > 10 then
		return 0
	end
	local row = if slotIndex <= 5 then slotIndex else (slotIndex - 5)
	return math.max(0, row - 1)
end

function SkillTreeConfig.IsSlotUnlocked(slotIndex: number, levels: { [string]: number }?): boolean
	if typeof(slotIndex) ~= "number" or slotIndex < 1 or slotIndex > 10 then
		return true
	end
	return SkillTreeConfig.GetLevel(levels, "pc_slots") >= SkillTreeConfig.GetRequiredPCSlotLevel(slotIndex)
end

function SkillTreeConfig.GetMaxWorkers(levels: { [string]: number }?): number
	local lvl = SkillTreeConfig.GetLevel(levels, "worker_slots")
	return SkillTreeConfig.WorkerCaps[lvl] or 15
end

function SkillTreeConfig.GetMinPCSlotLevelForGrid(gridSlots: { [any]: string }?): number
	if typeof(gridSlots) ~= "table" then
		return 0
	end
	local minLvl = 0
	for k in gridSlots do
		local idx = if typeof(k) == "number" then k else tonumber(k)
		if idx and idx >= 1 and idx <= 10 then
			local req = SkillTreeConfig.GetRequiredPCSlotLevel(idx)
			if req > minLvl then
				minLvl = req
			end
		end
	end
	return minLvl
end

function SkillTreeConfig.GetMinWorkerSlotLevelForCount(count: number): number
	if count <= 2 then
		return 0
	elseif count <= 4 then
		return 1
	elseif count <= 7 then
		return 2
	elseif count <= 11 then
		return 3
	end
	return 4
end

return SkillTreeConfig
