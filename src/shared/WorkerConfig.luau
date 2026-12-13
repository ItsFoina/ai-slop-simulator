--!strict
local WorkerConfig = {}

export type WorkerRoleDef = {
	Id: string,
	Name: string,
	HirePrice: number,
	BaseMultiplier: number,
	SkillBonusPerLevel: number,
	Order: number,
	AccentHex: string,
	IconText: string,
}

export type WorkerRecord = {
	Id: string,
	RoleId: string,
	Name: string,
	Level: number,
	XP: number,
}

WorkerConfig.MaxLevel = 20
WorkerConfig.MaxRosterSize = 15
WorkerConfig.XpPerWorkTick = 1

local NAME_POOL = {
	"Alex",
	"Maya",
	"Kai",
	"Zoe",
	"Leo",
	"Aria",
	"Sam",
	"Nova",
	"Eli",
	"Juno",
	"Max",
	"Nia",
	"Owen",
	"Luna",
	"Toby",
	"Kira",
}

WorkerConfig.Roles = {
	intern = {
		Id = "intern",
		Name = "Intern",
		HirePrice = 300,
		BaseMultiplier = 1.0,
		SkillBonusPerLevel = 0.15,
		Order = 1,
		AccentHex = "#FFD147",
		IconText = "INT",
	},
	prompt_engineer = {
		Id = "prompt_engineer",
		Name = "Prompt Engineer",
		HirePrice = 1100,
		BaseMultiplier = 2.0,
		SkillBonusPerLevel = 0.25,
		Order = 2,
		AccentHex = "#38E8FF",
		IconText = "PRO",
	},
	ai_architect = {
		Id = "ai_architect",
		Name = "AI Architect",
		HirePrice = 3500,
		BaseMultiplier = 3.5,
		SkillBonusPerLevel = 0.40,
		Order = 3,
		AccentHex = "#FF4FD8",
		IconText = "ARC",
	},
} :: { [string]: WorkerRoleDef }

local function round2(value: number): number
	return math.floor(value * 100 + 0.5) / 100
end

function WorkerConfig.GetRole(roleId: string?): WorkerRoleDef?
	if typeof(roleId) ~= "string" then
		return nil
	end
	return WorkerConfig.Roles[roleId]
end

function WorkerConfig.IsValidRole(roleId: string?): boolean
	return WorkerConfig.GetRole(roleId) ~= nil
end

function WorkerConfig.GetSortedRoles(): { WorkerRoleDef }
	local list: { WorkerRoleDef } = {}
	for _, role in WorkerConfig.Roles do
		table.insert(list, role)
	end
	table.sort(list, function(a, b)
		return a.Order < b.Order
	end)
	return list
end

function WorkerConfig.GetEffectiveMultiplier(roleId: string, level: number): number
	local role = WorkerConfig.GetRole(roleId)
	if not role then
		return 1.0
	end
	local cleanLevel = math.clamp(math.floor(level), 1, WorkerConfig.MaxLevel)
	return round2(role.BaseMultiplier + (cleanLevel - 1) * role.SkillBonusPerLevel)
end

function WorkerConfig.GetXpForNextLevel(level: number): number
	local cleanLevel = math.clamp(math.floor(level), 1, WorkerConfig.MaxLevel)
	if cleanLevel >= WorkerConfig.MaxLevel then
		return 0
	end
	return 20 + (cleanLevel - 1) * 15
end

function WorkerConfig.AddXp(worker: WorkerRecord, amount: number): boolean
	if typeof(amount) ~= "number" or amount <= 0 then
		return false
	end
	if worker.Level >= WorkerConfig.MaxLevel then
		worker.Level = WorkerConfig.MaxLevel
		worker.XP = 0
		return false
	end

	worker.XP = math.max(0, math.floor(worker.XP + amount))
	local leveledUp = false
	while worker.Level < WorkerConfig.MaxLevel do
		local req = WorkerConfig.GetXpForNextLevel(worker.Level)
		if req <= 0 or worker.XP < req then
			break
		end
		worker.XP -= req
		worker.Level += 1
		leveledUp = true
	end
	if worker.Level >= WorkerConfig.MaxLevel then
		worker.Level = WorkerConfig.MaxLevel
		worker.XP = 0
	end
	return leveledUp
end

function WorkerConfig.PickWorkerName(seq: number): string
	local cleanSeq = math.max(1, math.floor(seq))
	return NAME_POOL[((cleanSeq - 1) % #NAME_POOL) + 1]
end

return WorkerConfig
