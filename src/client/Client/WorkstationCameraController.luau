--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local WorkstationCameraController = {}

export type ViewPreset = "Side" | "Angle" | "Top"

export type WorkstationCallbacks = {
	OnEnter: ((plot: Model) -> ())?,
	OnExit: (() -> ())?,
	OnEscapeIntercept: (() -> boolean)?,
}

type PresetDef = {
	Yaw: number,
	Pitch: number,
	Distance: number,
}

local RENDER_BIND_NAME = "AISlopWorkstationCamera"

local PRESETS: { [ViewPreset]: PresetDef } = {
	Side = { Yaw = 0, Pitch = 12, Distance = 4.2 },
	Angle = { Yaw = 34, Pitch = 22, Distance = 4.6 },
	Top = { Yaw = 0, Pitch = 58, Distance = 4.4 },
}

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local overlayGui: ScreenGui
local headerPill: Frame
local hintLabel: TextLabel
local topRightBar: Frame
local presetButtons: { [ViewPreset]: { Btn: TextButton, Stroke: UIStroke } } = {}
local exitButton: TextButton
local statusDock: Frame
local statusLabel: TextLabel

local callbacks: WorkstationCallbacks? = nil
local isActive = false
local activePlot: Model? = nil
local activeCaseAnchor: BasePart? = nil
local activePrompt: ProximityPrompt? = nil
local activePreset: ViewPreset? = "Side"

local targetYaw = 0
local targetPitch = 12
local targetDistance = 4.2
local currentYaw = 0
local currentPitch = 12
local currentDistance = 6.2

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

local hiddenInstances: { [Instance]: boolean } = {}
local hiddenBillboards: { [BillboardGui]: boolean } = {}
local charDescConn: RBXScriptConnection? = nil
local diedConn: RBXScriptConnection? = nil
local charAddedConn: RBXScriptConnection? = nil
local viewportConn: RBXScriptConnection? = nil

local function addCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function addStroke(parent: Instance, colorHex: string, thickness: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromHex(colorHex)
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function addTextConstraint(label: GuiObject, minSize: number, maxSize: number)
	local tc = Instance.new("UITextSizeConstraint")
	tc.MinTextSize = minSize
	tc.MaxTextSize = maxSize
	tc.Parent = label
end

local function hideCharacterDescendant(desc: Instance)
	if desc:IsA("BasePart") or desc:IsA("Decal") then
		desc.LocalTransparencyModifier = 1
		hiddenInstances[desc] = true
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
	for inst in hiddenInstances do
		if inst.Parent and (inst:IsA("BasePart") or inst:IsA("Decal")) then
			inst.LocalTransparencyModifier = 0
		end
	end
	table.clear(hiddenInstances)

	for bb, wasEnabled in hiddenBillboards do
		if bb.Parent then
			bb.Enabled = wasEnabled
		end
	end
	table.clear(hiddenBillboards)
end

local function refreshPresetVisuals()
	for presetName, refs in presetButtons do
		local selected = (activePreset == presetName)
		refs.Btn.BackgroundColor3 = if selected then Color3.fromHex("#1B3B4B") else Color3.fromHex("#1E2636")
		refs.Btn.TextColor3 = if selected then Color3.fromHex("#38E8FF") else Color3.fromHex("#CBD5E1")
		refs.Stroke.Color = if selected then Color3.fromHex("#38E8FF") else Color3.fromHex("#334155")
		refs.Stroke.Thickness = if selected then 2 else 1.5
	end
end

local function refreshDeviceLabels()
	if not hintLabel or not exitButton then
		return
	end
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		hintLabel.Text = "Drag to inspect • Scroll to zoom"
		exitButton.Text = "EXIT [Esc]"
	else
		hintLabel.Text = "Drag to inspect"
		exitButton.Text = "EXIT"
	end
end

local function updateResponsiveLayout()
	if not overlayGui or not headerPill or not topRightBar or not statusDock then
		return
	end
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local compact = vp.X < 760

	headerPill.Size = if compact then UDim2.fromOffset(176, 46) else UDim2.fromOffset(248, 52)
	topRightBar.Position = if compact then UDim2.new(1, -10, 0, 10) else UDim2.new(1, -16, 0, 14)
	headerPill.Position = if compact then UDim2.fromOffset(10, 10) else UDim2.fromOffset(16, 14)

	local btnW = if compact then 46 else 56
	local exitW = if compact then 66 else 96
	local btnH = if compact then 34 else 38
	local order: { ViewPreset } = { "Side", "Angle", "Top" }
	local xOffset = 0
	for _, key in order do
		local refs = presetButtons[key]
		if refs then
			refs.Btn.Position = UDim2.fromOffset(xOffset, 0)
			refs.Btn.Size = UDim2.fromOffset(btnW, btnH)
			xOffset += btnW + 6
		end
	end
	exitButton.Position = UDim2.fromOffset(xOffset, 0)
	exitButton.Size = UDim2.fromOffset(exitW, btnH)
	topRightBar.Size = UDim2.fromOffset(xOffset + exitW, btnH)

	statusDock.Position = if compact then UDim2.new(0.5, 0, 1, -14) else UDim2.new(0.5, 0, 1, -16)
	statusDock.Size = if compact then UDim2.new(0.92, 0, 0, 40) else UDim2.fromOffset(390, 44)
end

local function updateCameraTransform(dt: number)
	local cam = Workspace.CurrentCamera
	local anchor = activeCaseAnchor
	if not cam or not anchor or not anchor.Parent then
		WorkstationCameraController.Exit()
		return
	end

	local alpha = 1 - math.exp(-12 * math.min(dt, 0.1))
	currentYaw += (targetYaw - currentYaw) * alpha
	currentPitch += (targetPitch - currentPitch) * alpha
	currentDistance += (targetDistance - currentDistance) * alpha

	local focusCF = anchor.CFrame * CFrame.new(0, 1.15, 0)
	local focusPos = focusCF.Position
	local localOffset = (
		CFrame.Angles(0, math.rad(currentYaw), 0)
		* CFrame.Angles(math.rad(-currentPitch), 0, 0)
	) * Vector3.new(0, 0, currentDistance)
	local camPos = focusPos + focusCF:VectorToWorldSpace(localOffset)

	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 48
	cam.CFrame = CFrame.lookAt(camPos, focusPos, focusCF.UpVector)

	applyAvatarHidden(localPlayer.Character)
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

function WorkstationCameraController.SetViewPreset(preset: ViewPreset)
	local def = PRESETS[preset]
	if not def then
		return
	end
	activePreset = preset
	targetYaw = def.Yaw
	targetPitch = def.Pitch
	targetDistance = def.Distance
	refreshPresetVisuals()
end

function WorkstationCameraController.IsActive(): boolean
	return isActive
end

function WorkstationCameraController.GetOverlayGui(): ScreenGui?
	return overlayGui
end

function WorkstationCameraController.GetActivePlot(): Model?
	return activePlot
end

function WorkstationCameraController.SetStatusDockVisible(visible: boolean)
	if statusDock then
		statusDock.Visible = visible
	end
end

function WorkstationCameraController.Enter(plot: Model): boolean
	if typeof(plot) ~= "Instance" or not plot:IsA("Model") then
		return false
	end

	local ws = plot:FindFirstChild("Workstation")
	local buildDesk = if ws then ws:FindFirstChild("BuildDesk") else nil
	local caseAnchor = if buildDesk then buildDesk:FindFirstChild("CaseAnchor") else nil
	if not (caseAnchor and caseAnchor:IsA("BasePart")) then
		return false
	end

	if isActive then
		WorkstationCameraController.Exit()
	end

	local cam = Workspace.CurrentCamera
	if not cam then
		return false
	end

	isActive = true
	activePlot = plot
	activeCaseAnchor = caseAnchor
	dragging = false
	dragInput = nil

	savedCameraType = cam.CameraType
	savedCameraSubject = cam.CameraSubject
	savedFieldOfView = cam.FieldOfView

	local promptInst = if buildDesk then buildDesk:FindFirstChild("WorkstationPrompt", true) else nil
	if promptInst and promptInst:IsA("ProximityPrompt") then
		activePrompt = promptInst
		promptInst.Enabled = false
	else
		activePrompt = nil
	end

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
				WorkstationCameraController.Exit()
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
			WorkstationCameraController.Exit()
		end
	end)

	local side = PRESETS.Side
	activePreset = "Side"
	targetYaw = side.Yaw
	targetPitch = side.Pitch
	targetDistance = side.Distance
	currentYaw = side.Yaw
	currentPitch = side.Pitch
	currentDistance = 6.2
	refreshPresetVisuals()
	refreshDeviceLabels()
	updateResponsiveLayout()

	overlayGui.Enabled = true
	pcall(function()
		RunService:UnbindFromRenderStep(RENDER_BIND_NAME)
	end)
	RunService:BindToRenderStep(RENDER_BIND_NAME, Enum.RenderPriority.Camera.Value + 1, updateCameraTransform)
	updateCameraTransform(0.016)

	if callbacks and callbacks.OnEnter then
		callbacks.OnEnter(plot)
	end
	return true
end

function WorkstationCameraController.Exit()
	if not isActive then
		return
	end
	isActive = false
	dragging = false
	dragInput = nil
	activePlot = nil
	activeCaseAnchor = nil

	pcall(function()
		RunService:UnbindFromRenderStep(RENDER_BIND_NAME)
	end)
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

	overlayGui.Enabled = false

	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = savedCameraType
		cam.FieldOfView = savedFieldOfView
		if savedCameraSubject and savedCameraSubject.Parent then
			cam.CameraSubject = savedCameraSubject
		else
			local char = localPlayer.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			if hum then
				cam.CameraSubject = hum
			end
		end
	end

	if callbacks and callbacks.OnExit then
		callbacks.OnExit()
	end
end

function WorkstationCameraController.Init(cbs: WorkstationCallbacks?)
	callbacks = cbs

	local existing = playerGui:FindFirstChild("AISlopWorkstationUI")
	if existing then
		existing:Destroy()
	end

	overlayGui = Instance.new("ScreenGui")
	overlayGui.Name = "AISlopWorkstationUI"
	overlayGui.DisplayOrder = 8
	overlayGui.IgnoreGuiInset = false
	overlayGui.ResetOnSpawn = false
	overlayGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	overlayGui.Enabled = false
	overlayGui.Parent = playerGui

	headerPill = Instance.new("Frame")
	headerPill.Name = "HeaderPill"
	headerPill.Position = UDim2.fromOffset(16, 14)
	headerPill.Size = UDim2.fromOffset(248, 52)
	headerPill.BackgroundColor3 = Color3.fromHex("#141923")
	headerPill.BackgroundTransparency = 0.08
	headerPill.Active = true
	addCorner(headerPill, 12)
	addStroke(headerPill, "#38E8FF", 1.8)
	headerPill.Parent = overlayGui

	local headerTitle = Instance.new("TextLabel")
	headerTitle.Name = "TitleLabel"
	headerTitle.Position = UDim2.fromOffset(12, 6)
	headerTitle.Size = UDim2.new(1, -24, 0, 22)
	headerTitle.BackgroundTransparency = 1
	headerTitle.Font = Enum.Font.GothamBlack
	headerTitle.Text = "PC WORKSTATION"
	headerTitle.TextColor3 = Color3.fromHex("#38E8FF")
	headerTitle.TextXAlignment = Enum.TextXAlignment.Left
	headerTitle.TextScaled = true
	addTextConstraint(headerTitle, 13, 18)
	headerTitle.Parent = headerPill

	hintLabel = Instance.new("TextLabel")
	hintLabel.Name = "HintLabel"
	hintLabel.Position = UDim2.fromOffset(12, 29)
	hintLabel.Size = UDim2.new(1, -24, 0, 17)
	hintLabel.BackgroundTransparency = 1
	hintLabel.Font = Enum.Font.GothamMedium
	hintLabel.Text = "Drag to inspect • Scroll to zoom"
	hintLabel.TextColor3 = Color3.fromHex("#A9B4C7")
	hintLabel.TextXAlignment = Enum.TextXAlignment.Left
	hintLabel.TextScaled = true
	addTextConstraint(hintLabel, 10, 13)
	hintLabel.Parent = headerPill

	topRightBar = Instance.new("Frame")
	topRightBar.Name = "TopRightBar"
	topRightBar.AnchorPoint = Vector2.new(1, 0)
	topRightBar.Position = UDim2.new(1, -16, 0, 14)
	topRightBar.Size = UDim2.fromOffset(282, 38)
	topRightBar.BackgroundTransparency = 1
	topRightBar.Parent = overlayGui

	local presetDefs: { { Key: ViewPreset, Name: string, Label: string } } = {
		{ Key = "Side", Name = "SideViewButton", Label = "SIDE" },
		{ Key = "Angle", Name = "AngleViewButton", Label = "3/4" },
		{ Key = "Top", Name = "TopViewButton", Label = "TOP" },
	}
	for _, info in presetDefs do
		local btn = Instance.new("TextButton")
		btn.Name = info.Name
		btn.Size = UDim2.fromOffset(56, 38)
		btn.BackgroundColor3 = Color3.fromHex("#1E2636")
		btn.Font = Enum.Font.GothamBold
		btn.Text = info.Label
		btn.TextColor3 = Color3.fromHex("#CBD5E1")
		btn.TextScaled = true
		addCorner(btn, 9)
		local st = addStroke(btn, "#334155", 1.5)
		addTextConstraint(btn, 11, 15)
		btn.Parent = topRightBar
		presetButtons[info.Key] = { Btn = btn, Stroke = st }

		btn.Activated:Connect(function()
			WorkstationCameraController.SetViewPreset(info.Key)
		end)
	end

	exitButton = Instance.new("TextButton")
	exitButton.Name = "ExitButton"
	exitButton.Size = UDim2.fromOffset(96, 38)
	exitButton.BackgroundColor3 = Color3.fromHex("#EF4444")
	exitButton.Font = Enum.Font.GothamBold
	exitButton.Text = "EXIT [Esc]"
	exitButton.TextColor3 = Color3.fromHex("#FFFFFF")
	exitButton.TextScaled = true
	addCorner(exitButton, 9)
	addStroke(exitButton, "#FCA5A5", 1.2)
	addTextConstraint(exitButton, 11, 15)
	exitButton.Parent = topRightBar

	exitButton.Activated:Connect(function()
		WorkstationCameraController.Exit()
	end)

	statusDock = Instance.new("Frame")
	statusDock.Name = "StatusDock"
	statusDock.AnchorPoint = Vector2.new(0.5, 1)
	statusDock.Position = UDim2.new(0.5, 0, 1, -16)
	statusDock.Size = UDim2.fromOffset(390, 44)
	statusDock.BackgroundColor3 = Color3.fromHex("#141923")
	statusDock.BackgroundTransparency = 0.08
	statusDock.Active = true
	addCorner(statusDock, 12)
	addStroke(statusDock, "#38E8FF", 1.6)
	statusDock.Parent = overlayGui

	local dockConstraint = Instance.new("UISizeConstraint")
	dockConstraint.MinSize = Vector2.new(250, 36)
	dockConstraint.MaxSize = Vector2.new(410, 48)
	dockConstraint.Parent = statusDock

	statusLabel = Instance.new("TextLabel")
	statusLabel.Name = "StatusLabel"
	statusLabel.Position = UDim2.fromOffset(12, 4)
	statusLabel.Size = UDim2.new(1, -24, 1, -8)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = Enum.Font.GothamBold
	statusLabel.Text = "WORKBENCH READY • PC Parts & Assembly coming next"
	statusLabel.TextColor3 = Color3.fromHex("#E2E8F0")
	statusLabel.TextScaled = true
	addTextConstraint(statusLabel, 10, 14)
	statusLabel.Parent = statusDock

	refreshPresetVisuals()
	refreshDeviceLabels()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshDeviceLabels)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if not isActive then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape then
			if UserInputService:GetFocusedTextBox() ~= nil then
				return
			end
			if callbacks and callbacks.OnEscapeIntercept and callbacks.OnEscapeIntercept() then
				return
			end
			WorkstationCameraController.Exit()
			return
		end
		if gameProcessed then
			return
		end
		if
			input.UserInputType == Enum.UserInputType.MouseButton2
			or input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = true
			dragInput = input
			lastDragPos = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)

	UserInputService.InputChanged:Connect(function(input: InputObject, gameProcessed: boolean)
		if not isActive then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseWheel and not gameProcessed then
			targetDistance = math.clamp(targetDistance - input.Position.Z * 0.45, 2.3, 6.2)
			return
		end
		if
			dragging
			and (input == dragInput or input.UserInputType == Enum.UserInputType.MouseMovement)
		then
			local pos = Vector2.new(input.Position.X, input.Position.Y)
			local delta = pos - lastDragPos
			lastDragPos = pos
			targetYaw = math.clamp(targetYaw - delta.X * 0.35, -75, 75)
			targetPitch = math.clamp(targetPitch + delta.Y * 0.28, 6, 68)
			if activePreset ~= nil and delta.Magnitude > 1.5 then
				activePreset = nil
				refreshPresetVisuals()
			end
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if not dragging then
			return
		end
		if
			input == dragInput
			or input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.MouseButton2
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = false
			dragInput = nil
		end
	end)

	local function bindViewport()
		if viewportConn then
			viewportConn:Disconnect()
			viewportConn = nil
		end
		local cam = Workspace.CurrentCamera
		if cam then
			viewportConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveLayout)
		end
		updateResponsiveLayout()
	end

	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindViewport)
	bindViewport()
end

return WorkstationCameraController
