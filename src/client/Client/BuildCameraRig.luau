--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GridConfig = require(Shared:WaitForChild("GridConfig"))

local BuildCameraRig = {}

local RENDER_BIND_NAME = "AISlopBuildCameraRig"

local PAN_MIN_Z = -18
local PAN_MAX_Z = 20
local PAN_KEY_SPEED = 28
local DRAG_THRESHOLD_PX = 10
local DRAG_PAN_SENSITIVITY = 0.085
local ZOOM_MIN = 0.62
local ZOOM_MAX = 1.15
local ZOOM_DEFAULT = 1.0
local ZOOM_STEP = 0.09
local ENTRY_BLEND_SECONDS = 0.35
local SMOOTH_RATE = 12

local active = false
local anchorCFrame: CFrame = CFrame.new(0, 1.125, -20)
local entryCFrame: CFrame = CFrame.new()
local entryElapsed = 0
local updateCallback: (() -> ())? = nil

local targetPanZ = 0
local currentPanZ = 0
local targetZoom = ZOOM_DEFAULT
local currentZoom = ZOOM_DEFAULT

local dragInput: InputObject? = nil
local dragStartPos = Vector2.zero
local dragLastPos = Vector2.zero
local wasDragged = false
local isTapCandidate = false

local function resolveAnchorCFrame(plot: Model): CFrame
	local gridSlots = plot:FindFirstChild("GridSlots")
	local centerSlot = if gridSlots then gridSlots:FindFirstChild("Slot_" .. tostring(GridConfig.CenterSlotIndex)) else nil
	if centerSlot and centerSlot:IsA("BasePart") then
		return centerSlot.CFrame
	end
	local floor = plot:FindFirstChild("Floor")
	if floor and floor:IsA("BasePart") then
		return floor.CFrame
	end
	return CFrame.new(0, 1.125, -20)
end

local function computeGoalCFrame(cam: Camera, panZ: number, zoom: number): CFrame
	local vp = cam.ViewportSize
	local aspect = math.max(0.5, vp.X / math.max(1, vp.Y))
	local baseHeight = if aspect < 0.9 then 52 else 40
	local baseBack = 14

	local camHeight = baseHeight * zoom
	local camBack = baseBack * zoom

	local focusPos = anchorCFrame:PointToWorldSpace(Vector3.new(0, 0, panZ))
	local camPos = anchorCFrame:PointToWorldSpace(Vector3.new(0, camHeight, panZ + camBack))
	return CFrame.lookAt(camPos, focusPos)
end

local function isPointerType(inputType: Enum.UserInputType): boolean
	return inputType == Enum.UserInputType.MouseButton1
		or inputType == Enum.UserInputType.MouseButton2
		or inputType == Enum.UserInputType.Touch
end

local function onRenderStep(dt: number)
	if not active then
		return
	end
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end

	local clampedDt = math.min(dt, 0.05)

	if UserInputService:GetFocusedTextBox() == nil then
		local moveDir = 0
		if UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then
			moveDir -= 1
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down) then
			moveDir += 1
		end
		if moveDir ~= 0 then
			targetPanZ = math.clamp(targetPanZ + moveDir * PAN_KEY_SPEED * clampedDt, PAN_MIN_Z, PAN_MAX_Z)
		end
	end

	local alpha = 1 - math.exp(-SMOOTH_RATE * clampedDt)
	currentPanZ = currentPanZ + (targetPanZ - currentPanZ) * alpha
	currentZoom = currentZoom + (targetZoom - currentZoom) * alpha

	local goalCFrame = computeGoalCFrame(cam, currentPanZ, currentZoom)
	if entryElapsed < ENTRY_BLEND_SECONDS then
		entryElapsed = math.min(ENTRY_BLEND_SECONDS, entryElapsed + clampedDt)
		local rawT = entryElapsed / ENTRY_BLEND_SECONDS
		local easedT = 1 - (1 - rawT) ^ 3
		cam.CFrame = entryCFrame:Lerp(goalCFrame, easedT)
	else
		cam.CFrame = goalCFrame
	end

	if updateCallback then
		updateCallback()
	end
end

function BuildCameraRig.IsDragging(): boolean
	return dragInput ~= nil and wasDragged
end

function BuildCameraRig.Start(plot: Model, onCameraUpdated: (() -> ())?)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end

	pcall(function()
		RunService:UnbindFromRenderStep(RENDER_BIND_NAME)
	end)

	anchorCFrame = resolveAnchorCFrame(plot)
	entryCFrame = cam.CFrame
	entryElapsed = 0
	updateCallback = onCameraUpdated

	targetPanZ = 0
	currentPanZ = 0
	targetZoom = ZOOM_DEFAULT
	currentZoom = ZOOM_DEFAULT

	dragInput = nil
	wasDragged = false
	isTapCandidate = false

	active = true
	cam.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep(RENDER_BIND_NAME, Enum.RenderPriority.Camera.Value + 1, onRenderStep)
end

function BuildCameraRig.Stop()
	active = false
	dragInput = nil
	wasDragged = false
	isTapCandidate = false
	updateCallback = nil

	pcall(function()
		RunService:UnbindFromRenderStep(RENDER_BIND_NAME)
	end)

	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Custom
	end
end

function BuildCameraRig.HandleInputBegan(input: InputObject, gameProcessed: boolean)
	if not active or gameProcessed then
		return
	end
	if not isPointerType(input.UserInputType) then
		return
	end
	dragInput = input
	dragStartPos = Vector2.new(input.Position.X, input.Position.Y)
	dragLastPos = dragStartPos
	wasDragged = false
	isTapCandidate = (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch)
end

function BuildCameraRig.HandleInputChanged(input: InputObject, gameProcessed: boolean)
	if not active then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseWheel and not gameProcessed then
		targetZoom = math.clamp(targetZoom - input.Position.Z * ZOOM_STEP, ZOOM_MIN, ZOOM_MAX)
		return
	end

	if not dragInput then
		return
	end

	local isMouseDrag = input.UserInputType == Enum.UserInputType.MouseMovement
		and (dragInput.UserInputType == Enum.UserInputType.MouseButton1 or dragInput.UserInputType == Enum.UserInputType.MouseButton2)
	if input == dragInput or isMouseDrag then
		local pos = Vector2.new(input.Position.X, input.Position.Y)
		if not wasDragged and (pos - dragStartPos).Magnitude >= DRAG_THRESHOLD_PX then
			wasDragged = true
		end
		if wasDragged then
			local deltaY = pos.Y - dragLastPos.Y
			targetPanZ = math.clamp(targetPanZ - deltaY * DRAG_PAN_SENSITIVITY * currentZoom, PAN_MIN_Z, PAN_MAX_Z)
		end
		dragLastPos = pos
	end
end

function BuildCameraRig.HandleInputEnded(input: InputObject): (boolean, Vector2?)
	if not dragInput then
		return false, nil
	end
	local matches = input == dragInput
		or (input.UserInputType == Enum.UserInputType.MouseButton1 and dragInput.UserInputType == Enum.UserInputType.MouseButton1)
		or (input.UserInputType == Enum.UserInputType.MouseButton2 and dragInput.UserInputType == Enum.UserInputType.MouseButton2)
	if not matches then
		return false, nil
	end

	local shouldTap = active and isTapCandidate and not wasDragged
	local endPos = Vector2.new(input.Position.X, input.Position.Y)

	dragInput = nil
	wasDragged = false
	isTapCandidate = false

	if shouldTap then
		return true, endPos
	end
	return false, nil
end

return BuildCameraRig
