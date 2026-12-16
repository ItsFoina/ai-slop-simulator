--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ShopShowcaseBuilder = require(Shared:WaitForChild("ShopShowcaseBuilder"))

local ShopShowcaseCamera = {}

export type StationKind = "PCParts" | "Servers" | "Workers" | "Potions"

export type ShowcaseCameraCallbacks = {
	OnEnter: ((station: StationKind) -> ())?,
	OnExit: (() -> ())?,
}

type StationMeta = {
	InShell: boolean,
	CounterName: string,
	FrontNormal: Vector3,
	Distance: number,
	FocusHeightOffset: number,
	PitchDeg: number,
}

local RENDER_BIND_NAME = "AISlopShopShowcaseCamera"
local PREVIEW_FOLDER_NAME = "AISlopShopPreview"
local AUTO_SPIN_SPEED_RAD = math.rad(28)
local CELEBRATE_DURATION = 0.42

local STATION_META: { [StationKind]: StationMeta } = {
	PCParts = {
		InShell = true,
		CounterName = "PCShopCounter",
		FrontNormal = Vector3.new(0, 0, 1),
		Distance = 4.6,
		FocusHeightOffset = 0.95,
		PitchDeg = 14,
	},
	Servers = {
		InShell = true,
		CounterName = "ServerShopCounter",
		FrontNormal = Vector3.new(0, 0, 1),
		Distance = 5.2,
		FocusHeightOffset = 1.10,
		PitchDeg = 14,
	},
	Workers = {
		InShell = true,
		CounterName = "WorkerHireCounter",
		FrontNormal = Vector3.new(0, 0, 1),
		Distance = 5.0,
		FocusHeightOffset = 1.05,
		PitchDeg = 14,
	},
	Potions = {
		InShell = false,
		CounterName = "PotionShopCounter",
		FrontNormal = Vector3.new(-1, 0, 0),
		Distance = 4.6,
		FocusHeightOffset = 1.05,
		PitchDeg = 14,
	},
}

local localPlayer = Players.LocalPlayer

local callbacks: ShowcaseCameraCallbacks? = nil
local isActive = false
local activeStation: StationKind? = nil
local activeCounter: Model? = nil
local activePrompt: ProximityPrompt? = nil
local activePedestalCF: CFrame = CFrame.new()
local activeFocusCF: CFrame = CFrame.new()
local activeMeta: StationMeta? = nil

local previewFolder: Folder? = nil
local currentPedestal: Model? = nil
local currentPreviewModel: Model? = nil

local currentDistance = 6.8
local targetDistance = 4.6
local currentPitchDeg = 14
local targetPitchDeg = 14
local spinAngleRad = 0
local spawnElapsed = 0
local celebrateTimer = 0

local dragging = false
local dragInput: InputObject? = nil
local lastDragPos = Vector2.zero

local savedCameraType: Enum.CameraType = Enum.CameraType.Custom
local savedCameraSubject: Instance? = nil
local savedFieldOfView = 70

local savedHumanoid: Humanoid? = nil
local savedWalkSpeed = 16
local savedJumpPower = 50
local savedUseJumpPower = true
local savedAutoRotate = true

local hiddenAvatarParts: { [Instance]: boolean } = {}
local hiddenBillboards: { [BillboardGui]: boolean } = {}
local hiddenShopProps: { [BasePart]: boolean } = {}
local charDescConn: RBXScriptConnection? = nil
local diedConn: RBXScriptConnection? = nil
local charAddedConn: RBXScriptConnection? = nil
local inputConnsBound = false

local function hideCharacterDescendant(desc: Instance)
	if desc:IsA("BasePart") or desc:IsA("Decal") then
		desc.LocalTransparencyModifier = 1
		hiddenAvatarParts[desc] = true
	elseif desc:IsA("BillboardGui") then
		if hiddenBillboards[desc] == nil then
			hiddenBillboards[desc] = desc.Enabled
		end
		desc.Enabled = false
	end
end

local function applyAvatarHidden(character: Model?)
	if not character then
		return
	end
	for _, desc in character:GetDescendants() do
		hideCharacterDescendant(desc)
	end
end

local function restoreAvatarVisibility()
	for inst in hiddenAvatarParts do
		if inst.Parent and (inst:IsA("BasePart") or inst:IsA("Decal")) then
			inst.LocalTransparencyModifier = 0
		end
	end
	table.clear(hiddenAvatarParts)

	for bb, wasEnabled in hiddenBillboards do
		if bb.Parent then
			bb.Enabled = wasEnabled
		end
	end
	table.clear(hiddenBillboards)
end

local function hideStaticCounterProps(counter: Model)
	for _, desc in counter:GetDescendants() do
		if desc:IsA("BasePart") then
			local name = desc.Name
			if string.sub(name, 1, 7) == "Bottle_" or string.sub(name, 1, 4) == "Prop" or name == "NeonTrim" then
				desc.LocalTransparencyModifier = 1
				hiddenShopProps[desc] = true
			end
		end
	end
end

local function restoreStaticCounterProps()
	for part in hiddenShopProps do
		if part.Parent then
			part.LocalTransparencyModifier = 0
		end
	end
	table.clear(hiddenShopProps)
end

local function disconnectCharacterWatchers()
	if charDescConn then
		charDescConn:Disconnect()
		charDescConn = nil
	end
	if diedConn then
		diedConn:Disconnect()
		diedConn = nil
	end
	if charAddedConn then
		charAddedConn:Disconnect()
		charAddedConn = nil
	end
end

local function clearPreviewInstances()
	if currentPreviewModel then
		currentPreviewModel:Destroy()
		currentPreviewModel = nil
	end
	if currentPedestal then
		currentPedestal:Destroy()
		currentPedestal = nil
	end
	if previewFolder then
		previewFolder:Destroy()
		previewFolder = nil
	end
end

local function resolveCounter(station: StationKind): (Model?, BasePart?, StationMeta?)
	local meta = STATION_META[station]
	if not meta then
		return nil, nil, nil
	end
	local wb = Workspace:FindFirstChild("WorldBlockout")
	local hub = if wb then wb:FindFirstChild("CentralHub") else nil
	if not hub then
		return nil, nil, nil
	end

	local container: Instance? = if meta.InShell then hub:FindFirstChild("ShopBuildingShell") else hub
	if not container then
		return nil, nil, nil
	end

	local counter = container:FindFirstChild(meta.CounterName)
	if not counter or not counter:IsA("Model") then
		return nil, nil, nil
	end

	local desk = counter.PrimaryPart or counter:FindFirstChild("Desk")
	if not desk or not desk:IsA("BasePart") then
		return nil, nil, nil
	end
	return counter, desk, meta
end

local function updatePreviewTransform(dt: number)
	if not currentPreviewModel or not currentPreviewModel.Parent then
		return
	end
	if not dragging then
		spinAngleRad += AUTO_SPIN_SPEED_RAD * dt
	end
	local celebrateHop = 0
	if celebrateTimer > 0 then
		celebrateTimer = math.max(0, celebrateTimer - dt)
		local progress = 1 - (celebrateTimer / CELEBRATE_DURATION)
		celebrateHop = math.sin(progress * math.pi) * 0.45
		spinAngleRad += math.rad(420) * dt
	end
	spawnElapsed += dt
	local bobOffset = math.sin(spawnElapsed * 2.2) * 0.04
	local popOffset = math.max(0, 1 - math.min(1, spawnElapsed * 6)) * -0.18
	local targetCF = activePedestalCF
		* CFrame.new(0, 0.22 + bobOffset + popOffset + celebrateHop, 0)
		* CFrame.Angles(0, spinAngleRad, 0)
	currentPreviewModel:PivotTo(targetCF)
end

function ShopShowcaseCamera.PlayPurchaseCelebrate()
	if isActive then
		celebrateTimer = CELEBRATE_DURATION
	end
end

local function updateCameraFrame(dt: number)
	local cam = Workspace.CurrentCamera
	local counter = activeCounter
	local meta = activeMeta
	if not cam or not counter or not counter.Parent or not meta then
		ShopShowcaseCamera.Exit()
		return
	end

	local safeDt = math.min(dt, 0.1)
	local alpha = 1 - math.exp(-12 * safeDt)
	currentDistance += (targetDistance - currentDistance) * alpha
	currentPitchDeg += (targetPitchDeg - currentPitchDeg) * alpha

	local localOffset = CFrame.Angles(math.rad(-currentPitchDeg), 0, 0) * Vector3.new(0, 0, currentDistance)
	local focusPos = activeFocusCF.Position
	local camPos = focusPos + activeFocusCF:VectorToWorldSpace(localOffset)

	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 46
	cam.CFrame = CFrame.lookAt(camPos, focusPos, Vector3.yAxis)

	updatePreviewTransform(safeDt)
	applyAvatarHidden(localPlayer.Character)
end

local function bindInputHandlers()
	if inputConnsBound then
		return
	end
	inputConnsBound = true

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if not isActive or gameProcessed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragInput = input
			lastDragPos = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)

	UserInputService.InputChanged:Connect(function(input: InputObject, _gameProcessed: boolean)
		if not isActive or not dragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input == dragInput then
			local pos = Vector2.new(input.Position.X, input.Position.Y)
			local delta = pos - lastDragPos
			lastDragPos = pos
			spinAngleRad += delta.X * 0.014
			targetPitchDeg = math.clamp(targetPitchDeg + delta.Y * 0.12, 6, 30)
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input == dragInput then
			dragging = false
			dragInput = nil
		end
	end)
end

function ShopShowcaseCamera.Init(cameraCallbacks: ShowcaseCameraCallbacks?)
	callbacks = cameraCallbacks
	bindInputHandlers()
end

function ShopShowcaseCamera.IsActive(): boolean
	return isActive
end

function ShopShowcaseCamera.GetActiveStation(): StationKind?
	return activeStation
end

function ShopShowcaseCamera.SetPreviewModel(model: Model?, accentHex: string?)
	if not isActive then
		if model then
			model:Destroy()
		end
		return
	end

	local existingFolder = previewFolder or Workspace:FindFirstChild(PREVIEW_FOLDER_NAME)
	if existingFolder and existingFolder:IsA("Folder") then
		previewFolder = existingFolder
	else
		local folder = Instance.new("Folder")
		folder.Name = PREVIEW_FOLDER_NAME
		folder.Parent = Workspace
		previewFolder = folder
	end

	if currentPedestal then
		currentPedestal:Destroy()
		currentPedestal = nil
	end
	if currentPreviewModel then
		currentPreviewModel:Destroy()
		currentPreviewModel = nil
	end

	local ped = ShopShowcaseBuilder.BuildPedestal(accentHex or "#38E8FF")
	ped:PivotTo(activePedestalCF)
	ped.Parent = previewFolder
	currentPedestal = ped

	if model then
		spawnElapsed = 0
		model:PivotTo(activePedestalCF * CFrame.new(0, 0.22, 0))
		model.Parent = previewFolder
		currentPreviewModel = model
	end
end

function ShopShowcaseCamera.Enter(station: StationKind): boolean
	local counter, desk, meta = resolveCounter(station)
	if not counter or not desk or not meta then
		return false
	end

	local cam = Workspace.CurrentCamera
	if not cam then
		return false
	end

	if isActive then
		ShopShowcaseCamera.Exit()
	end

	isActive = true
	activeStation = station
	activeCounter = counter
	activeMeta = meta
	dragging = false
	dragInput = nil

	local deskTopY = desk.Position.Y + desk.Size.Y * 0.5
	local pedPos = Vector3.new(desk.Position.X, deskTopY, desk.Position.Z)
	activePedestalCF = CFrame.lookAt(pedPos, pedPos - meta.FrontNormal)

	local focusPos = pedPos + Vector3.new(0, meta.FocusHeightOffset, 0)
	activeFocusCF = CFrame.lookAt(focusPos, focusPos - meta.FrontNormal)

	targetDistance = meta.Distance
	currentDistance = meta.Distance + 2.4
	targetPitchDeg = meta.PitchDeg
	currentPitchDeg = meta.PitchDeg
	spinAngleRad = 0
	spawnElapsed = 0
	celebrateTimer = 0

	savedCameraType = cam.CameraType
	savedCameraSubject = cam.CameraSubject
	savedFieldOfView = cam.FieldOfView

	local promptInst = counter:FindFirstChild("ShopPrompt", true)
	if promptInst and promptInst:IsA("ProximityPrompt") then
		activePrompt = promptInst
		promptInst.Enabled = false
	else
		activePrompt = nil
	end

	hideStaticCounterProps(counter)

	disconnectCharacterWatchers()
	local character = localPlayer.Character
	if character then
		local hum = character:FindFirstChildOfClass("Humanoid")
		if hum then
			savedHumanoid = hum
			savedWalkSpeed = hum.WalkSpeed
			savedJumpPower = hum.JumpPower
			savedUseJumpPower = hum.UseJumpPower
			savedAutoRotate = hum.AutoRotate
			hum.WalkSpeed = 0
			hum.JumpPower = 0
			hum.AutoRotate = false
			diedConn = hum.Died:Connect(function()
				ShopShowcaseCamera.Exit()
			end)
		end
		applyAvatarHidden(character)
		charDescConn = character.DescendantAdded:Connect(function(desc)
			if isActive then
				hideCharacterDescendant(desc)
			end
		end)
	end

	charAddedConn = localPlayer.CharacterAdded:Connect(function()
		if isActive then
			ShopShowcaseCamera.Exit()
		end
	end)

	pcall(function()
		RunService:UnbindFromRenderStep(RENDER_BIND_NAME)
	end)
	RunService:BindToRenderStep(RENDER_BIND_NAME, Enum.RenderPriority.Camera.Value + 1, updateCameraFrame)
	updateCameraFrame(0.016)

	if callbacks and callbacks.OnEnter then
		callbacks.OnEnter(station)
	end
	return true
end

function ShopShowcaseCamera.Exit()
	if not isActive then
		return
	end
	isActive = false
	activeStation = nil
	activeCounter = nil
	activeMeta = nil
	dragging = false
	dragInput = nil
	celebrateTimer = 0

	pcall(function()
		RunService:UnbindFromRenderStep(RENDER_BIND_NAME)
	end)
	clearPreviewInstances()
	restoreStaticCounterProps()
	disconnectCharacterWatchers()
	restoreAvatarVisibility()

	if savedHumanoid and savedHumanoid.Parent then
		savedHumanoid.WalkSpeed = savedWalkSpeed
		savedHumanoid.UseJumpPower = savedUseJumpPower
		savedHumanoid.JumpPower = savedJumpPower
		savedHumanoid.AutoRotate = savedAutoRotate
	end
	savedHumanoid = nil

	if activePrompt and activePrompt.Parent then
		activePrompt.Enabled = true
	end
	activePrompt = nil

	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = savedCameraType
		if savedCameraSubject and savedCameraSubject.Parent then
			cam.CameraSubject = savedCameraSubject
		elseif localPlayer.Character then
			local hum = localPlayer.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				cam.CameraSubject = hum
			end
		end
		cam.FieldOfView = savedFieldOfView
	end

	if callbacks and callbacks.OnExit then
		callbacks.OnExit()
	end
end

return ShopShowcaseCamera
