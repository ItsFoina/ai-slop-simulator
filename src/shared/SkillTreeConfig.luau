--!strict
local SkillTreeConfig = {}

export type SkillBranch = "Core" | "Economy" | "Expansion" | "Mobility" | "Future"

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

SkillTreeConfig.Nodes = {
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
		PosY = 0.14,
		IsRoot = true,
		Description = "Foundation of your AI company. Unlocks all skill branches.",
		FormatEffect = function(_level: number): string
			return "Core Active"
		end,
	},
	money_mult = {
		Id = "money_mult",
		Name = "Money Multiplier",
		ShortName = "Money Mult",
		Branch = "Economy",
		IconText = "$",
		AccentHex = "#FFD147",
		MaxLevel = 5,
		Costs = { 500, 1500, 4500, 12000, 30000 },
		Requires = { core_startup = 1 },
		PosX = 0.22,
		PosY = 0.44,
		Description = "Permanently increases Cash earned from every Slop upload (+15% per level).",
		FormatEffect = function(lvl: number): string
			return string.format("+%d%% Cash/Slop", lvl * 15)
		end,
	},
	money_surge = {
		Id = "money_surge",
		Name = "Viral Monetization",
		ShortName = "Viral Profit",
		Branch = "Economy",
		IconText = "$$",
		AccentHex = "#FF9F1C",
		MaxLevel = 3,
		Costs = { 25000, 75000, 200000 },
		Requires = { money_mult = 3 },
		PosX = 0.20,
		PosY = 0.78,
		Description = "Supercharges viral monetization for massive permanent Cash payouts (+25% per level).",
		FormatEffect = function(lvl: number): string
			return string.format("+%d%% Extra Cash", lvl * 25)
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
		Costs = { 400, 1200, 3500, 9000, 22000 },
		Requires = { core_startup = 1 },
		PosX = 0.50,
		PosY = 0.46,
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
		Costs = { 800, 2500, 8000, 25000 },
		Requires = { core_startup = 1 },
		PosX = 0.78,
		PosY = 0.42,
		IsComingSoon = true,
		ComingSoonTag = "NEXT SLICE",
		Description = "Unlocks additional PC desk rows in your office (+2 PC slots per level, up to 10).",
		FormatEffect = function(lvl: number): string
			return string.format("%d / 10 PC Slots", math.min(10, 2 + lvl * 2))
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
		Costs = { 1000, 3500, 12000, 35000 },
		Requires = { pc_slots = 1 },
		PosX = 0.80,
		PosY = 0.76,
		IsComingSoon = true,
		ComingSoonTag = "NEXT SLICE",
		Description = "Expands your maximum company team roster (2 -> 4 -> 7 -> 11 -> 15 workers).",
		FormatEffect = function(lvl: number): string
			local caps = { [0] = 2, [1] = 4, [2] = 7, [3] = 11, [4] = 15 }
			return string.format("%d Max Workers", caps[math.clamp(lvl, 0, 4)] or 15)
		end,
	},
	future_branch = {
		Id = "future_branch",
		Name = "Mystery Tech",
		ShortName = "New Feature",
		Branch = "Future",
		IconText = "?",
		AccentHex = "#FF4FD8",
		MaxLevel = 1,
		Costs = { 0 },
		Requires = { player_speed = 2 },
		PosX = 0.50,
		PosY = 0.80,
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
	"money_surge",
	"player_speed",
	"pc_slots",
	"worker_slots",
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
	return 1.0 + multLvl * 0.15 + surgeLvl * 0.25
end

function SkillTreeConfig.GetSpeedMultiplier(levels: { [string]: number }?): number
	local spdLvl = SkillTreeConfig.GetLevel(levels, "player_speed")
	return 1.0 + spdLvl * 0.12
end

function SkillTreeConfig.GetWalkSpeed(levels: { [string]: number }?): number
	return SkillTreeConfig.BaseWalkSpeed * SkillTreeConfig.GetSpeedMultiplier(levels)
end

return SkillTreeConfig
