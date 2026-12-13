--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GridConfig = require(Shared:WaitForChild("GridConfig"))
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local PCPartCatalog = require(Shared:WaitForChild("PCPartCatalog"))
local WorkerConfig = require(Shared:WaitForChild("WorkerConfig"))
local SkillTreeConfig = require(Shared:WaitForChild("SkillTreeConfig"))

local RoamingStaffService = {}

local function getScaledRepairDuration(roleId: string, level: number, skillLevels: { [string]: number }?): number
	local baseDur = WorkerConfig.GetRepairDuration(roleId, level)
	local mult = SkillTreeConfig.GetRepairDurationMultiplier(skillLevels)
	return math.max(0.5, math.floor(baseDur * mult * 100 + 0.5) / 100)
end

export type Deps = {
	GetProfile: (number) -> any,
	GetPlotByUserId: (number) -> Model?,
	OnAutoRepairSlot: (number, number, string) -> boolean,
}

type AgentState = "Patrolling" | "MovingToFault" | "Repairing"

type TechModelRefs = {
	Model: Model,
	Head: BasePart,
	LeftLeg: BasePart,
	RightLeg: BasePart,
	LeftArm: BasePart,
	RightArm: BasePart,
	WrenchHandle: BasePart,
	WrenchHead: BasePart,
	NameLabel: TextLabel,
	StatusLabel: TextLabel,
	RepairFX: ParticleEmitter,
}

type RoamingAgent = {
	UserId: number,
	WorkerId: string,
	Refs: TechModelRefs,
	State: AgentState,
	LocalPos: Vector3,
	LookDir: Vector3,
	PatrolIndex: number,
	PauseUntil: number,
	Waypoints: { Vector3 },
	WaypointIdx: number,
	TargetSlot: number?,
	RepairElapsed: number,
	RepairDuration: number,
	WalkPhase: number,
}

local FLOOR_TOP_Y = 0.5
local LEFT_LANE_X = -9.5
local RIGHT_LANE_X = 9.5
local FRONT_CROSS_Z = 14.0
local BACK_CROSS_Z = -18.5
local STEP_INTERVAL = 0.05

local PATROL_LOOP: { Vector3 } = {
	Vector3.new(LEFT_LANE_X, FLOOR_TOP_Y, FRONT_CROSS_Z),
	Vector3.new(LEFT_LANE_X, FLOOR_TOP_Y, BACK_CROSS_Z),
	Vector3.new(RIGHT_LANE_X, FLOOR_TOP_Y, BACK_CROSS_Z),
	Vector3.new(RIGHT_LANE_X, FLOOR_TOP_Y, FRONT_CROSS_Z),
}

local deps: Deps? = nil
local agentsByUserId: { [number]: { [string]: RoamingAgent } } = {}
local started = false
local heartbeatConn: RBXScriptConnection? = nil

local function formatBadge(worker: WorkerConfig.WorkerRecord): string
	return worker.Name .. " • Lv." .. tostring(worker.Level)
end

local function makeBodyPart(
	parent: Instance,
	name: string,
	size: Vector3,
	colorHex: string,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = Color3.fromHex(colorHex)
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.Parent = parent
	return part
end

local function buildTechModel(worker: WorkerConfig.WorkerRecord): TechModelRefs
	local roleDef = WorkerConfig.GetRole(worker.RoleId)
	local isServerEng = WorkerConfig.IsServerEngineer(worker.RoleId)
	local accent = if roleDef then roleDef.AccentHex else "#FF9F1C"
	local toolColor = if isServerEng then "#39FF88" else "#38E8FF"
	local toolBodyHex = if isServerEng then "#1E2636" else "#CBD5E1"

	local model = Instance.new("Model")
	model.Name = "Tech_" .. worker.Id

	local leftLeg = makeBodyPart(model, "LeftLeg", Vector3.new(0.45, 1.35, 0.5), "#1E2636")
	local rightLeg = makeBodyPart(model, "RightLeg", Vector3.new(0.45, 1.35, 0.5), "#1E2636")
	local torso = makeBodyPart(model, "Torso", Vector3.new(1.25, 1.4, 0.65), accent)
	local belt = makeBodyPart(model, "ToolBelt", Vector3.new(1.32, 0.24, 0.72), "#141923")
	local leftArm = makeBodyPart(model, "LeftArm", Vector3.new(0.42, 1.25, 0.42), accent)
	local rightArm = makeBodyPart(model, "RightArm", Vector3.new(0.42, 1.25, 0.42), accent)
	local wrenchHandle = makeBodyPart(
		model,
		"WrenchHandle",
		if isServerEng then Vector3.new(0.45, 0.08, 0.72) else Vector3.new(0.14, 0.14, 0.95),
		toolBodyHex,
		if isServerEng then Enum.Material.SmoothPlastic else Enum.Material.Metal
	)
	local wrenchHead = makeBodyPart(
		model,
		"WrenchHead",
		if isServerEng then Vector3.new(0.36, 0.1, 0.52) else Vector3.new(0.34, 0.14, 0.28),
		toolColor,
		Enum.Material.Neon
	)
	local head = makeBodyPart(model, "Head", Vector3.new(0.95, 0.95, 0.95), "#F1C27D")
	local hardHat = makeBodyPart(model, "HardHat", Vector3.new(1.08, 0.36, 1.12), accent)
	local visor = makeBodyPart(model, "Visor", Vector3.new(0.84, 0.24, 0.16), toolColor, Enum.Material.Neon)

	-- Billboard overhead with Name + live Patrol/Repair Status
	local bb = Instance.new("BillboardGui")
	bb.Name = "WorkerBadge"
	bb.Adornee = head
	bb.AlwaysOnTop = false
	bb.MaxDistance = 36
	bb.Size = UDim2.fromOffset(146, 44)
	bb.StudsOffset = Vector3.new(0, 1.65, 0)
	bb.Parent = head

	local container = Instance.new("Frame")
	container.Name = "Container"
	container.Size = UDim2.fromScale(1, 1)
	container.BackgroundColor3 = Color3.fromHex("#141923")
	container.BackgroundTransparency = 0.08
	container.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = container

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromHex(accent)
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = container

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Name = "NameLabel"
	nameLbl.Position = UDim2.fromOffset(4, 2)
	nameLbl.Size = UDim2.new(1, -8, 0.52, -2)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.TextColor3 = Color3.fromHex("#FFFFFF")
	nameLbl.TextScaled = true
	nameLbl.Text = formatBadge(worker)
	nameLbl.Parent = container

	local ntc = Instance.new("UITextSizeConstraint")
	ntc.MinTextSize = 10
	ntc.MaxTextSize = 13
	ntc.Parent = nameLbl

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Name = "StatusLabel"
	statusLbl.Position = UDim2.new(0, 4, 0.52, 0)
	statusLbl.Size = UDim2.new(1, -8, 0.48, -2)
	statusLbl.BackgroundTransparency = 1
	statusLbl.Font = Enum.Font.GothamBold
	statusLbl.TextColor3 = Color3.fromHex("#38E8FF")
	statusLbl.TextScaled = true
	statusLbl.Text = "PATROLLING"
	statusLbl.Parent = container

	local stc = Instance.new("UITextSizeConstraint")
	stc.MinTextSize = 9
	stc.MaxTextSize = 11
	stc.Parent = statusLbl

	-- Spark particles emitted only during active repair
	local fx = Instance.new("ParticleEmitter")
	fx.Name = "RepairFX"
	fx.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex("#38E8FF")),
		ColorSequenceKeypoint.new(1, Color3.fromHex("#39FF88")),
	})
	fx.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22),
		NumberSequenceKeypoint.new(1, 0),
	})
	fx.Lifetime = NumberRange.new(0.25, 0.45)
	fx.Rate = 18
	fx.Speed = NumberRange.new(2, 5)
	fx.SpreadAngle = Vector2.new(55, 55)
	fx.Enabled = false
	fx.Parent = wrenchHead

	model:SetAttribute("StaticPartsCount", 11)
	model.PrimaryPart = torso

	return {
		Model = model,
		Head = head,
		LeftLeg = leftLeg,
		RightLeg = rightLeg,
		LeftArm = leftArm,
		RightArm = rightArm,
		WrenchHandle = wrenchHandle,
		WrenchHead = wrenchHead,
		NameLabel = nameLbl,
		StatusLabel = statusLbl,
		RepairFX = fx,
	}
end

local function positionTechModel(agent: RoamingAgent, floorCF: CFrame, isMoving: boolean)
	local refs = agent.Refs
	local lookFlat = Vector3.new(agent.LookDir.X, 0, agent.LookDir.Z)
	if lookFlat.Magnitude < 0.01 then
		lookFlat = Vector3.new(0, 0, -1)
	else
		lookFlat = lookFlat.Unit
	end

	local rootLocalCF = CFrame.lookAt(agent.LocalPos, agent.LocalPos + lookFlat)
	local rootWorldCF = floorCF * rootLocalCF

	local swing = if isMoving then math.sin(agent.WalkPhase) * 0.42 else 0
	local wrenchLift = if agent.State == "Repairing"
		then 0.95 + math.sin(agent.WalkPhase * 2.5) * 0.28
		else (-swing * 0.75)

	local legPivot = Vector3.new(0, 1.35, 0)
	local leftLegCF = rootWorldCF * CFrame.new(-0.32, legPivot.Y, 0) * CFrame.Angles(swing, 0, 0) * CFrame.new(0, -0.675, 0)
	local rightLegCF = rootWorldCF * CFrame.new(0.32, legPivot.Y, 0) * CFrame.Angles(-swing, 0, 0) * CFrame.new(0, -0.675, 0)

	local torsoCF = rootWorldCF * CFrame.new(0, 2.05, 0)
	local beltCF = rootWorldCF * CFrame.new(0, 1.45, 0)
	local headCF = rootWorldCF * CFrame.new(0, 3.25, 0)
	local hardHatCF = rootWorldCF * CFrame.new(0, 3.82, 0)
	local visorCF = rootWorldCF * CFrame.new(0, 3.28, -0.48)

	local armPivotY = 2.65
	local leftArmCF = rootWorldCF * CFrame.new(-0.88, armPivotY, 0) * CFrame.Angles(-swing * 0.75, 0, 0) * CFrame.new(0, -0.58, 0)
	local rightShoulderCF = rootWorldCF * CFrame.new(0.88, armPivotY, 0) * CFrame.Angles(wrenchLift, 0, 0)
	local rightArmCF = rightShoulderCF * CFrame.new(0, -0.58, 0)
	local wrenchHandleCF = rightArmCF * CFrame.new(0, -0.52, -0.45)
	local wrenchHeadCF = rightArmCF * CFrame.new(0, -0.52, -0.95)

	local torso = refs.Model:FindFirstChild("Torso")
	local belt = refs.Model:FindFirstChild("ToolBelt")
	local hardHat = refs.Model:FindFirstChild("HardHat")
	local visor = refs.Model:FindFirstChild("Visor")

	refs.LeftLeg.CFrame = leftLegCF
	refs.RightLeg.CFrame = rightLegCF
	if torso and torso:IsA("BasePart") then
		torso.CFrame = torsoCF
	end
	if belt and belt:IsA("BasePart") then
		belt.CFrame = beltCF
	end
	refs.Head.CFrame = headCF
	if hardHat and hardHat:IsA("BasePart") then
		hardHat.CFrame = hardHatCF
	end
	if visor and visor:IsA("BasePart") then
		visor.CFrame = visorCF
	end
	refs.LeftArm.CFrame = leftArmCF
	refs.RightArm.CFrame = rightArmCF
	refs.WrenchHandle.CFrame = wrenchHandleCF
	refs.WrenchHead.CFrame = wrenchHeadCF
	refs.Model.WorldPivot = rootWorldCF
end

local function updateStatusLabel(agent: RoamingAgent, isServerTech: boolean)
	local lbl = agent.Refs.StatusLabel
	if agent.State == "Patrolling" then
		lbl.Text = "PATROLLING"
		lbl.TextColor3 = Color3.fromHex("#38E8FF")
		agent.Refs.RepairFX.Enabled = false
	elseif agent.State == "MovingToFault" then
		if isServerTech then
			lbl.Text = if agent.TargetSlot
				then ("SRV #" .. tostring(agent.TargetSlot) .. " DOWN")
				else "MOVING TO SRV"
		else
			lbl.Text = if agent.TargetSlot
				then ("PC #" .. tostring(agent.TargetSlot) .. " FAULT")
				else "MOVING TO PC"
		end
		lbl.TextColor3 = Color3.fromHex("#FFD147")
		agent.Refs.RepairFX.Enabled = false
	else
		local pct = math.clamp(math.floor((agent.RepairElapsed / math.max(0.1, agent.RepairDuration)) * 100), 0, 99)
		lbl.Text = (if isServerTech then "MAINTAIN " else "FIXING ") .. tostring(pct) .. "%"
		lbl.TextColor3 = Color3.fromHex("#39FF88")
		agent.Refs.RepairFX.Enabled = true
	end
end

local function ensureFolder(plot: Model): Folder
	local folder = plot:FindFirstChild("RoamingStaff")
	if folder and folder:IsA("Folder") then
		return folder
	end
	if folder then
		folder:Destroy()
	end
	local created = Instance.new("Folder")
	created.Name = "RoamingStaff"
	created.Parent = plot
	return created
end

local function isBrokenTargetSlot(profile: any, slotIdx: number, isServerTech: boolean): boolean
	if typeof(profile) ~= "table" or typeof(profile.BrokenSlots) ~= "table" then
		return false
	end
	if profile.BrokenSlots[slotIdx] ~= true then
		return false
	end
	local itemId = if typeof(profile.GridSlots) == "table" then profile.GridSlots[slotIdx] else nil
	if isServerTech then
		return GridConfig.GetSlotType(slotIdx) == "Server" and ItemCatalog.IsServer(itemId)
	else
		return GridConfig.GetSlotType(slotIdx) == "PC" and PCPartCatalog.GetCustomPC(profile.CustomPCs, itemId) ~= nil
	end
end

local function computeSlotRoute(plot: Model, curLocal: Vector3, slotIdx: number): ({ Vector3 }?, Vector3?)
	local floor = plot:FindFirstChild("Floor")
	local gridSlots = plot:FindFirstChild("GridSlots")
	local slotPart = if gridSlots then gridSlots:FindFirstChild("Slot_" .. tostring(slotIdx)) else nil
	if not floor or not floor:IsA("BasePart") or not slotPart or not slotPart:IsA("BasePart") then
		return nil, nil
	end

	local slotLocal = floor.CFrame:PointToObjectSpace(slotPart.Position)
	local slotType = GridConfig.GetSlotType(slotIdx)
	local curLaneX = if curLocal.X < 0 then LEFT_LANE_X else RIGHT_LANE_X
	local standPos: Vector3
	local dstLaneX: number
	if slotType == "Server" then
		local sideSign = if curLocal.X < 0 then -1 else 1
		standPos = Vector3.new(slotLocal.X + sideSign * 3.8, FLOOR_TOP_Y, slotLocal.Z)
		dstLaneX = if sideSign < 0 then LEFT_LANE_X else RIGHT_LANE_X
	else
		local standX = if slotLocal.X < 0 then slotLocal.X + 4.4 else slotLocal.X - 4.4
		standPos = Vector3.new(standX, FLOOR_TOP_Y, slotLocal.Z)
		dstLaneX = if slotLocal.X < 0 then LEFT_LANE_X else RIGHT_LANE_X
	end
	local facePos = Vector3.new(slotLocal.X, FLOOR_TOP_Y, slotLocal.Z)

	local waypoints: { Vector3 } = {}
	if curLaneX == dstLaneX then
		table.insert(waypoints, Vector3.new(curLaneX, FLOOR_TOP_Y, standPos.Z))
		table.insert(waypoints, standPos)
	else
		local frontCost = math.abs(curLocal.Z - FRONT_CROSS_Z) + math.abs(standPos.Z - FRONT_CROSS_Z)
		local backCost = math.abs(curLocal.Z - BACK_CROSS_Z) + math.abs(standPos.Z - BACK_CROSS_Z)
		local crossZ = if frontCost <= backCost then FRONT_CROSS_Z else BACK_CROSS_Z
		table.insert(waypoints, Vector3.new(curLaneX, FLOOR_TOP_Y, crossZ))
		table.insert(waypoints, Vector3.new(dstLaneX, FLOOR_TOP_Y, crossZ))
		table.insert(waypoints, Vector3.new(dstLaneX, FLOOR_TOP_Y, standPos.Z))
		table.insert(waypoints, standPos)
	end
	return waypoints, facePos
end

local function pickFaultTarget(userId: number, profile: any, plot: Model, curLocal: Vector3, isServerTech: boolean): number?
	local floor = plot:FindFirstChild("Floor")
	if not floor or not floor:IsA("BasePart") then
		return nil
	end

	local claimed: { [number]: boolean } = {}
	local userAgents = agentsByUserId[userId]
	if userAgents then
		for _, other in userAgents do
			if other.TargetSlot ~= nil then
				claimed[other.TargetSlot] = true
			end
		end
	end

	local bestUnclaimed: number? = nil
	local bestUnclaimedDist = math.huge
	local bestAny: number? = nil
	local bestAnyDist = math.huge

	local targetType: GridConfig.SlotType = if isServerTech then "Server" else "PC"
	for _, slotIdx in GridConfig.GetSlotsByType(targetType) do
		if isBrokenTargetSlot(profile, slotIdx, isServerTech) then
			local gridSlots = plot:FindFirstChild("GridSlots")
			local slotPart = if gridSlots then gridSlots:FindFirstChild("Slot_" .. tostring(slotIdx)) else nil
			if slotPart and slotPart:IsA("BasePart") then
				local slotLocal = floor.CFrame:PointToObjectSpace(slotPart.Position)
				local dist = (Vector3.new(curLocal.X, 0, curLocal.Z) - Vector3.new(slotLocal.X, 0, slotLocal.Z)).Magnitude
				if dist < bestAnyDist then
					bestAnyDist = dist
					bestAny = slotIdx
				end
				if not claimed[slotIdx] and dist < bestUnclaimedDist then
					bestUnclaimedDist = dist
					bestUnclaimed = slotIdx
				end
			end
		end
	end

	return bestUnclaimed or bestAny
end

local function moveAlongWaypoints(agent: RoamingAgent, waypoints: { Vector3 }, stepDist: number): (boolean, boolean)
	local idx = agent.WaypointIdx
	if idx > #waypoints then
		return true, false
	end

	local target = waypoints[idx]
	local flatDelta = Vector3.new(target.X - agent.LocalPos.X, 0, target.Z - agent.LocalPos.Z)
	local dist = flatDelta.Magnitude
	if dist <= 0.08 or dist <= stepDist then
		agent.LocalPos = Vector3.new(target.X, FLOOR_TOP_Y, target.Z)
		if dist > 0.01 then
			agent.LookDir = flatDelta.Unit
		end
		agent.WaypointIdx = idx + 1
		return agent.WaypointIdx > #waypoints, true
	end

	local dir = flatDelta.Unit
	agent.LocalPos += dir * stepDist
	agent.LocalPos = Vector3.new(agent.LocalPos.X, FLOOR_TOP_Y, agent.LocalPos.Z)
	agent.LookDir = dir
	return false, true
end

function RoamingStaffService.Init(serviceDeps: Deps)
	deps = serviceDeps
end

function RoamingStaffService.RefreshWorkerBadge(userId: number, workerId: string)
	if not deps then
		return
	end
	local profile = deps.GetProfile(userId)
	local userAgents = agentsByUserId[userId]
	local agent = if userAgents then userAgents[workerId] else nil
	local worker = if profile and typeof(profile.Workers) == "table" then profile.Workers[workerId] else nil
	if agent and worker then
		agent.Refs.NameLabel.Text = formatBadge(worker)
	end
end

function RoamingStaffService.ClearUser(userId: number, plot: Model?)
	agentsByUserId[userId] = nil
	if plot then
		local folder = plot:FindFirstChild("RoamingStaff")
		if folder then
			folder:Destroy()
		end
	end
end

function RoamingStaffService.SyncPlotStaff(userId: number, _player: Player?, plot: Model?, profile: any)
	if not plot or typeof(profile) ~= "table" or typeof(profile.Workers) ~= "table" then
		agentsByUserId[userId] = nil
		return
	end
	local floor = plot:FindFirstChild("Floor")
	if not floor or not floor:IsA("BasePart") then
		return
	end

	local folder = ensureFolder(plot)
	local userAgents = agentsByUserId[userId]
	if not userAgents then
		userAgents = {}
		agentsByUserId[userId] = userAgents
	end

	-- Remove despawned / fired roaming workers
	for wId, agent in userAgents do
		local worker = profile.Workers[wId]
		if not worker or not WorkerConfig.IsRoamingRole(worker.RoleId) then
			agent.Refs.Model:Destroy()
			userAgents[wId] = nil
		end
	end

	-- Spawn missing roaming workers
	local spawnCount = 0
	for wId, worker in profile.Workers do
		if WorkerConfig.IsRoamingRole(worker.RoleId) then
			spawnCount += 1
			local existing = userAgents[wId]
			if existing then
				existing.Refs.NameLabel.Text = formatBadge(worker)
				if existing.Refs.Model.Parent ~= folder then
					existing.Refs.Model.Parent = folder
				end
			else
				local startIdx = ((spawnCount - 1) % #PATROL_LOOP) + 1
				local startPos = PATROL_LOOP[startIdx]
				local nextIdx = (startIdx % #PATROL_LOOP) + 1
				local refs = buildTechModel(worker)
				local agent: RoamingAgent = {
					UserId = userId,
					WorkerId = wId,
					Refs = refs,
					State = "Patrolling",
					LocalPos = startPos,
					LookDir = (PATROL_LOOP[nextIdx] - startPos).Unit,
					PatrolIndex = nextIdx,
					PauseUntil = 0,
					Waypoints = {},
					WaypointIdx = 1,
					TargetSlot = nil,
					RepairElapsed = 0,
					RepairDuration = getScaledRepairDuration(worker.RoleId, worker.Level, profile.SkillLevels),
					WalkPhase = 0,
				}
				updateStatusLabel(agent, WorkerConfig.IsServerEngineer(worker.RoleId))
				positionTechModel(agent, floor.CFrame, false)
				refs.Model.Parent = folder
				userAgents[wId] = agent
			end
		end
	end
end

function RoamingStaffService.GetDebugSummary(userId: number): { { [string]: any } }
	local out: { { [string]: any } } = {}
	if not deps then
		return out
	end
	local profile = deps.GetProfile(userId)
	local userAgents = agentsByUserId[userId]
	if not userAgents then
		return out
	end
	for wId, agent in userAgents do
		local worker = if profile and typeof(profile.Workers) == "table" then profile.Workers[wId] else nil
		table.insert(out, {
			WorkerId = wId,
			Name = if worker then worker.Name else wId,
			RoleId = if worker then worker.RoleId else "",
			Level = if worker then worker.Level else 0,
			XP = if worker then worker.XP else 0,
			State = agent.State,
			TargetSlot = agent.TargetSlot,
			LocalPos = { agent.LocalPos.X, agent.LocalPos.Y, agent.LocalPos.Z },
		})
	end
	return out
end

local function stepAgent(agent: RoamingAgent, profile: any, plot: Model, floorCF: CFrame, worker: WorkerConfig.WorkerRecord, dt: number)
	local isServerTech = WorkerConfig.IsServerEngineer(worker.RoleId)
	local walkSpeed = WorkerConfig.GetWalkSpeed(worker.RoleId, worker.Level)
	local isMoving = false
	local now = os.clock()

	-- Cancel broken target cleanly if manual player already fixed it
	if agent.TargetSlot ~= nil and not isBrokenTargetSlot(profile, agent.TargetSlot, isServerTech) then
		agent.TargetSlot = nil
		agent.State = "Patrolling"
		agent.RepairElapsed = 0
		table.clear(agent.Waypoints)
		agent.WaypointIdx = 1
	end

	if agent.State == "Patrolling" then
		local faultSlot = pickFaultTarget(agent.UserId, profile, plot, agent.LocalPos, isServerTech)
		if faultSlot then
			local waypoints = computeSlotRoute(plot, agent.LocalPos, faultSlot)
			if waypoints and #waypoints > 0 then
				agent.TargetSlot = faultSlot
				agent.Waypoints = waypoints
				agent.WaypointIdx = 1
				agent.State = "MovingToFault"
				agent.RepairElapsed = 0
			end
		elseif now >= agent.PauseUntil then
			local targetPt = PATROL_LOOP[agent.PatrolIndex]
			local arrived, moved = moveAlongWaypoints(agent, { targetPt }, walkSpeed * dt)
			isMoving = moved
			if arrived then
				agent.PatrolIndex = (agent.PatrolIndex % #PATROL_LOOP) + 1
				agent.PauseUntil = now + 1.2
			end
			agent.WaypointIdx = 1
		end
	elseif agent.State == "MovingToFault" then
		local arrived, moved = moveAlongWaypoints(agent, agent.Waypoints, walkSpeed * dt)
		isMoving = moved
		if arrived and agent.TargetSlot then
			local gridSlots = plot:FindFirstChild("GridSlots")
			local slotPart = if gridSlots then gridSlots:FindFirstChild("Slot_" .. tostring(agent.TargetSlot)) else nil
			if slotPart and slotPart:IsA("BasePart") then
				local slotLocal = floorCF:PointToObjectSpace(slotPart.Position)
				local faceVec = Vector3.new(slotLocal.X - agent.LocalPos.X, 0, slotLocal.Z - agent.LocalPos.Z)
				if faceVec.Magnitude > 0.01 then
					agent.LookDir = faceVec.Unit
				end
			end
			agent.State = "Repairing"
			agent.RepairElapsed = 0
			agent.RepairDuration = getScaledRepairDuration(worker.RoleId, worker.Level, profile.SkillLevels)
		end
	elseif agent.State == "Repairing" then
		agent.RepairElapsed += dt
		agent.WalkPhase += dt * 7
		if agent.RepairElapsed >= agent.RepairDuration and agent.TargetSlot then
			local slotToFix = agent.TargetSlot
			agent.TargetSlot = nil
			agent.State = "Patrolling"
			agent.RepairElapsed = 0
			table.clear(agent.Waypoints)
			agent.WaypointIdx = 1
			if deps then
				deps.OnAutoRepairSlot(agent.UserId, slotToFix, agent.WorkerId)
			end
		end
	end

	if isMoving then
		agent.WalkPhase += dt * walkSpeed * 1.15
	elseif agent.State ~= "Repairing" then
		agent.WalkPhase = 0
	end

	updateStatusLabel(agent, isServerTech)
	positionTechModel(agent, floorCF, isMoving)
end

function RoamingStaffService.Start()
	if started then
		return
	end
	started = true

	local accum = 0
	heartbeatConn = RunService.Heartbeat:Connect(function(dt: number)
		accum += dt
		if accum < STEP_INTERVAL then
			return
		end
		local stepDt = math.min(accum, 0.25)
		accum = 0

		if not deps then
			return
		end

		for userId, userAgents in agentsByUserId do
			local profile = deps.GetProfile(userId)
			local plot = deps.GetPlotByUserId(userId)
			if not profile or not plot or not Players:GetPlayerByUserId(userId) then
				continue
			end
			local floor = plot:FindFirstChild("Floor")
			if not floor or not floor:IsA("BasePart") then
				continue
			end
			for wId, agent in userAgents do
				local worker = if typeof(profile.Workers) == "table" then profile.Workers[wId] else nil
				if worker and (WorkerConfig.IsPCTechnician(worker.RoleId) or WorkerConfig.IsServerEngineer(worker.RoleId)) then
					stepAgent(agent, profile, plot, floor.CFrame, worker, stepDt)
				end
			end
		end
	end)
end

return RoamingStaffService
