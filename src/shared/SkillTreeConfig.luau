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

SkillTreeConfig.WorkerCaps = {
	[0] = 2,
	[1] = 4,
	[2] = 7,
	[3] = 11,
	[4] = 15,
} :: { [number]: number }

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
		Costs = { 800, 3000, 12000, 45000, 160000 },
		Requires = { core_startup = 1 },
		PosX = 0.22,
		PosY = 0.44,
		Description = "Permanently increases Cash earned from every Slop upload (+12% per level).",
		FormatEffect = function(lvl: number): string
			return string.format("+%d%% Cash/Slop", lvl * 12)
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
		Costs = { 120000, 450000, 1500000 },
		Requires = { money_mult = 3 },
		PosX = 0.20,
		PosY = 0.78,
		Description = "Supercharges viral monetization for massive permanent Cash payouts (+20% per level).",
		FormatEffect = function(lvl: number): string
			return string.format("+%d%% Extra Cash", lvl * 20)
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
		Costs = { 1500, 7500, 35000, 150000 },
		Requires = { core_startup = 1 },
		PosX = 0.78,
		PosY = 0.42,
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
		Costs = { 2000, 10000, 48000, 200000 },
		Requires = { pc_slots = 1 },
		PosX = 0.80,
		PosY = 0.76,
		Description = "Expands your maximum company team roster (2 -> 4 -> 7 -> 11 -> 15 workers).",
		FormatEffect = function(lvl: number): string
			local cap = SkillTreeConfig.WorkerCaps[math.clamp(lvl, 0, 4)] or 15
			return string.format("%d Max Workers", cap)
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
	return 1.0 + multLvl * 0.12 + surgeLvl * 0.20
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
