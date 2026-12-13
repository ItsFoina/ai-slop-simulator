--!strict
local WorkerConfig = {}

export type WorkerJobType = "PC" | "PCTech" | "ServerTech"

export type WorkerRoleDef = {
	Id: string,
	Name: string,
	HirePrice: number,
	BaseMultiplier: number,
	SkillBonusPerLevel: number,
	JobType: WorkerJobType,
	WalkSpeed: number?,
	BaseRepairSeconds: number?,
	RepairSpeedPerLevel: number?,
	Description: string?,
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
WorkerConfig.XpPerRepair = 8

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
		HirePrice = 500,
		BaseMultiplier = 1.0,
		SkillBonusPerLevel = 0.08,
		JobType = "PC",
		Order = 1,
		AccentHex = "#FFD147",
		IconText = "INT",
	},
	prompt_engineer = {
		Id = "prompt_engineer",
		Name = "Prompt Engineer",
		HirePrice = 5500,
		BaseMultiplier = 1.75,
		SkillBonusPerLevel = 0.12,
		JobType = "PC",
		Order = 2,
		AccentHex = "#38E8FF",
		IconText = "PRO",
	},
	ai_architect = {
		Id = "ai_architect",
		Name = "AI Architect",
		HirePrice = 28000,
		BaseMultiplier = 2.80,
		SkillBonusPerLevel = 0.18,
		JobType = "PC",
		Order = 3,
		AccentHex = "#FF4FD8",
		IconText = "ARC",
	},
	pc_technician = {
		Id = "pc_technician",
		Name = "PC Technician",
		HirePrice = 12000,
		BaseMultiplier = 1.0,
		SkillBonusPerLevel = 0.0,
		JobType = "PCTech",
		WalkSpeed = 11,
		BaseRepairSeconds = 3.0,
		RepairSpeedPerLevel = 0.10,
		Description = "Roams office & auto-repairs broken PCs",
		Order = 4,
		AccentHex = "#FF9F1C",
		IconText = "TEC",
	},
	server_engineer = {
		Id = "server_engineer",
		Name = "Server Engineer",
		HirePrice = 22000,
		BaseMultiplier = 1.0,
		SkillBonusPerLevel = 0.0,
		JobType = "ServerTech",
		WalkSpeed = 11.5,
		BaseRepairSeconds = 3.2,
		RepairSpeedPerLevel = 0.11,
		Description = "Roams office & maintains broken Servers",
		Order = 5,
		AccentHex = "#39FF88",
		IconText = "SRV",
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

function WorkerConfig.IsRoamingRole(roleId: string?): boolean
	local role = WorkerConfig.GetRole(roleId)
	return role ~= nil and role.JobType ~= "PC"
end

function WorkerConfig.IsPCTechnician(roleId: string?): boolean
	local role = WorkerConfig.GetRole(roleId)
	return role ~= nil and role.JobType == "PCTech"
end

function WorkerConfig.IsServerEngineer(roleId: string?): boolean
	local role = WorkerConfig.GetRole(roleId)
	return role ~= nil and role.JobType == "ServerTech"
end

function WorkerConfig.GetRepairDuration(roleId: string, level: number): number
	local role = WorkerConfig.GetRole(roleId)
	local base = if role and role.BaseRepairSeconds then role.BaseRepairSeconds else 3.0
	local step = if role and role.RepairSpeedPerLevel then role.RepairSpeedPerLevel else 0.10
	local cleanLevel = math.clamp(math.floor(level), 1, WorkerConfig.MaxLevel)
	return math.max(1.0, round2(base - (cleanLevel - 1) * step))
end

function WorkerConfig.GetWalkSpeed(roleId: string, level: number): number
	local role = WorkerConfig.GetRole(roleId)
	local base = if role and role.WalkSpeed then role.WalkSpeed else 11
	local cleanLevel = math.clamp(math.floor(level), 1, WorkerConfig.MaxLevel)
	return round2(base + (cleanLevel - 1) * 0.25)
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
	local d = cleanLevel - 1
	return 30 + d * 25 + d * d * 2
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
