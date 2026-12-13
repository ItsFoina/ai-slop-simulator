--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemCatalog = require(ReplicatedStorage.Shared.ItemCatalog)
local GridConfig = require(ReplicatedStorage.Shared.GridConfig)
local WorkerConfig = require(ReplicatedStorage.Shared.WorkerConfig)
local PCPartCatalog = require(ReplicatedStorage.Shared.PCPartCatalog)
local SkillTreeConfig = require(ReplicatedStorage.Shared.SkillTreeConfig)

local GridService = require(script.Parent.GridService)

local WorkerService = {}

local function getCustomPC(profile: any, itemId: any): PCPartCatalog.CustomPCRecord?
	if typeof(profile) ~= "table" then
		return nil
	end
	return PCPartCatalog.GetCustomPC(profile.CustomPCs, itemId)
end

function WorkerService.FormatBadge(worker: WorkerConfig.WorkerRecord): string
	return worker.Name .. " • Lv." .. tostring(worker.Level)
end

function WorkerService.CountRoster(workers: { [string]: WorkerConfig.WorkerRecord }): number
	local count = 0
	for _ in workers do
		count += 1
	end
	return count
end

function WorkerService.FindAssignedSlot(slotWorkers: { [number]: string }, workerId: string): number?
	for slotIdx, assignedId in slotWorkers do
		if assignedId == workerId then
			return slotIdx
		end
	end
	return nil
end

function WorkerService.HireWorker(
	profile: any,
	roleId: any
): (boolean, string?, WorkerConfig.WorkerRecord?, string?)
	if typeof(roleId) ~= "string" or not WorkerConfig.IsValidRole(roleId) then
		return false, "INVALID_ROLE", nil, "Unknown worker role"
	end
	local role = WorkerConfig.GetRole(roleId)
	if not role then
		return false, "INVALID_ROLE", nil, "Unknown worker role"
	end

	local maxWorkers = SkillTreeConfig.GetMaxWorkers(profile.SkillLevels)
	local currentRosterCount = WorkerService.CountRoster(profile.Workers)
	if currentRosterCount >= maxWorkers then
		local msg = if maxWorkers < WorkerConfig.MaxRosterSize
			then string.format("Worker cap reached (%d/%d)! Upgrade Worker Capacity in SKILLS [K].", currentRosterCount, maxWorkers)
			else "Roster is full (" .. tostring(WorkerConfig.MaxRosterSize) .. " max)"
		return false, "ROSTER_FULL", nil, msg
	end

	if profile.Cash < role.HirePrice then
		local missing = role.HirePrice - profile.Cash
		return false, "INSUFFICIENT_CASH", nil, "Need " .. ItemCatalog.FormatNumber(missing) .. " more Cash"
	end

	profile.Cash -= role.HirePrice
	local seq = math.max(1, math.floor(profile.NextWorkerSeq or 1))
	local newId = "w_" .. tostring(seq)
	while profile.Workers[newId] ~= nil do
		seq += 1
		newId = "w_" .. tostring(seq)
	end
	local newName = WorkerConfig.PickWorkerName(seq)
	profile.NextWorkerSeq = seq + 1

	local record: WorkerConfig.WorkerRecord = {
		Id = newId,
		RoleId = role.Id,
		Name = newName,
		Level = 1,
		XP = 0,
	}
	profile.Workers[newId] = record
	return true, nil, record, nil
end

function WorkerService.AssignWorker(
	profile: any,
	plot: Model,
	player: Player,
	workerId: any,
	slotIndex: any
): (boolean, string?, string?, number?)
	if typeof(workerId) ~= "string" then
		return false, "INVALID_WORKER", "Select a valid Worker", nil
	end
	local worker = profile.Workers[workerId]
	if not worker or not WorkerConfig.IsValidRole(worker.RoleId) then
		return false, "NOT_OWNED", "Worker not found in roster", nil
	end
	if WorkerConfig.IsRoamingRole(worker.RoleId) then
		local role = WorkerConfig.GetRole(worker.RoleId)
		local roleName = if role then role.Name else "Specialist"
		return false, "ROAMING_WORKER", roleName .. "s automatically patrol your office!", nil
	end
	if not GridConfig.IsValidSlot(slotIndex) then
		return false, "INVALID_SLOT", "Invalid slot", nil
	end

	local pcItemId = profile.GridSlots[slotIndex]
	local customPC = getCustomPC(profile, pcItemId)
	if not customPC then
		return false, "NOT_A_PC", "Assign Workers onto a placed PC", nil
	end
	if profile.SlotWorkers[slotIndex] == workerId then
		return false, "SAME_WORKER", "Worker already assigned here", nil
	end

	local previousSlot = WorkerService.FindAssignedSlot(profile.SlotWorkers, workerId)
	if previousSlot and previousSlot ~= slotIndex then
		profile.SlotWorkers[previousSlot] = nil
		local prevPC = profile.GridSlots[previousSlot]
		local prevCustomPC = getCustomPC(profile, prevPC)
		local prevBroken = typeof(profile.BrokenSlots) == "table" and profile.BrokenSlots[previousSlot] == true
		if prevPC and prevCustomPC then
			GridService.SpawnItemOnSlot(plot, previousSlot, prevPC, nil, player.UserId, nil, prevCustomPC, prevBroken)
		end
	end

	local targetBroken = typeof(profile.BrokenSlots) == "table" and profile.BrokenSlots[slotIndex] == true
	profile.SlotWorkers[slotIndex] = workerId
	GridService.SpawnItemOnSlot(
		plot,
		slotIndex,
		pcItemId,
		worker.RoleId,
		player.UserId,
		WorkerService.FormatBadge(worker),
		customPC,
		targetBroken
	)

	return true, nil, nil, previousSlot
end

function WorkerService.UnassignWorker(
	profile: any,
	plot: Model,
	player: Player,
	slotIndex: any
): (boolean, string?, string?)
	if not GridConfig.IsValidSlot(slotIndex) then
		return false, "INVALID_SLOT", "Invalid slot"
	end
	local workerId = profile.SlotWorkers[slotIndex]
	if not workerId then
		return false, "NO_WORKER", "No Worker assigned to this PC"
	end
	local pcItemId = profile.GridSlots[slotIndex]
	local customPC = getCustomPC(profile, pcItemId)
	if not customPC then
		return false, "NOT_A_PC", "No PC on this slot"
	end

	local isBroken = typeof(profile.BrokenSlots) == "table" and profile.BrokenSlots[slotIndex] == true
	profile.SlotWorkers[slotIndex] = nil
	GridService.SpawnItemOnSlot(plot, slotIndex, pcItemId, nil, player.UserId, nil, customPC, isBroken)
	return true, nil, nil
end

function WorkerService.FireWorker(
	profile: any,
	plot: Model,
	player: Player,
	workerId: any
): (boolean, string?, string?, number?, string?)
	if typeof(workerId) ~= "string" then
		return false, "NOT_FOUND", "Worker not found in roster", nil, nil
	end
	local worker = profile.Workers[workerId]
	if not worker then
		return false, "NOT_FOUND", "Worker not found in roster", nil, nil
	end

	local assignedSlot = WorkerService.FindAssignedSlot(profile.SlotWorkers, workerId)
	if assignedSlot ~= nil then
		profile.SlotWorkers[assignedSlot] = nil
		local pcItemId = profile.GridSlots[assignedSlot]
		local customPC = getCustomPC(profile, pcItemId)
		local isBroken = typeof(profile.BrokenSlots) == "table" and profile.BrokenSlots[assignedSlot] == true
		if pcItemId and customPC then
			GridService.SpawnItemOnSlot(plot, assignedSlot, pcItemId, nil, player.UserId, nil, customPC, isBroken)
		end
	end

	local firedName = worker.Name
	profile.Workers[workerId] = nil
	return true, nil, nil, assignedSlot, firedName
end

function WorkerService.TickWorkingXp(profile: any, plot: Model?): { WorkerConfig.WorkerRecord }
	local leveledUp: { WorkerConfig.WorkerRecord } = {}
	for slotIdx, workerId in profile.SlotWorkers do
		local isBroken = typeof(profile.BrokenSlots) == "table" and profile.BrokenSlots[slotIdx] == true
		if not isBroken and getCustomPC(profile, profile.GridSlots[slotIdx]) then
			local worker = profile.Workers[workerId]
			if worker and WorkerConfig.IsValidRole(worker.RoleId) then
				local didLevel = WorkerConfig.AddXp(worker, WorkerConfig.XpPerWorkTick)
				if didLevel then
					table.insert(leveledUp, worker)
					if plot then
						GridService.UpdateWorkerBadge(plot, slotIdx, WorkerService.FormatBadge(worker))
					end
				end
			end
		end
	end
	return leveledUp
end

return WorkerService
