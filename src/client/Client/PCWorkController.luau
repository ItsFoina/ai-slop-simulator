--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local Remotes = require(Shared:WaitForChild("Remotes"))

export type WorkCallbacks = {
	OnUpload: () -> (),
	OnSessionChanged: ((active: boolean) -> ())?,
}

local CLICK_COOLDOWN = 0.09

local PCWorkController = {}

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local workGui: ScreenGui
local panel: Frame
local panelConstraint: UISizeConstraint
local panelStroke: UIStroke
local pcNameLabel: TextLabel
local rateBadge: TextLabel
local exitButton: TextButton
local workButton: TextButton
local workScale: UIScale
local workStroke: UIStroke
local hintLabel: TextLabel

local callbacks: WorkCallbacks? = nil
local currentState: { [string]: any }? = nil
local sessionInfo: { [string]: any }? = nil
local isActive = false
local lastClickTime = 0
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

local function isStorageFull(): boolean
	if not currentState then
		return false
	end
	local slop = currentState.Slop or 0
	local maxSlop = math.max(1, currentState.MaxSlop or 100)
	return slop >= maxSlop
end

local function refreshHintText()
	if not hintLabel then
		return
	end
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		hintLabel.Text = "Click anywhere to work • Jump or EXIT to leave"
	else
		hintLabel.Text = "Tap WORK • EXIT to leave"
	end
end

local function refreshVisuals()
	if not workGui then
		return
	end
	local slopPerClick = if sessionInfo and typeof(sessionInfo.SlopPerClick) == "number"
		then sessionInfo.SlopPerClick
		else 5
	local pcName = if sessionInfo and sessionInfo.ItemName then tostring(sessionInfo.ItemName) else "PC"

	pcNameLabel.Text = pcName
	rateBadge.Text = "+" .. ItemCatalog.FormatNumber(slopPerClick) .. " Slop / click"

	local full = isStorageFull()
	if full then
		panelStroke.Color = Color3.fromHex("#FFD147")
		workButton.BackgroundColor3 = Color3.fromHex("#FFD147")
		workButton.Text = "STORAGE FULL — UPLOAD!"
		workButton.TextColor3 = Color3.fromHex("#0F172A")
		workStroke.Color = Color3.fromHex("#FFFFFF")
	else
		panelStroke.Color = Color3.fromHex("#39FF88")
		workButton.BackgroundColor3 = Color3.fromHex("#39FF88")
		workButton.Text = "WORK  (+" .. ItemCatalog.FormatNumber(slopPerClick) .. " Slop)"
		workButton.TextColor3 = Color3.fromHex("#0F172A")
		workStroke.Color = Color3.fromHex("#FFFFFF")
	end

	refreshHintText()
end

local function updateResponsiveLayout()
	if not panel or not panelConstraint then
		return
	end
	local override = if RunService:IsStudio() and workGui then workGui:GetAttribute("TestViewportSize") else nil
	local vp: Vector2
	if typeof(override) == "Vector2" then
		vp = override
	else
		local cam = Workspace.CurrentCamera
		vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	end

	if vp.X < 760 then
		-- Keep clear of bottom-left thumbstick and bottom-right UploadButton on compact screens
		panel.Position = UDim2.new(0.5, 0, 1, -100)
		panel.Size = UDim2.new(0.88, 0, 0, 124)
		panelConstraint.MinSize = Vector2.new(260, 120)
		panelConstraint.MaxSize = Vector2.new(330, 130)
	else
		panel.Position = UDim2.new(0.5, 0, 1, -16)
		panel.Size = UDim2.fromOffset(330, 128)
		panelConstraint.MinSize = Vector2.new(300, 124)
		panelConstraint.MaxSize = Vector2.new(350, 134)
	end
end

local function playClickSquash()
	if not workScale then
		return
	end
	workScale.Scale = 0.94
	TweenService:Create(workScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Scale = 1,
	}):Play()
end

local function sendWorkClick(allowUploadRedirect: boolean)
	if not isActive then
		return
	end
	if isStorageFull() and allowUploadRedirect then
		if callbacks then
			callbacks.OnUpload()
		end
		return
	end
	local now = os.clock()
	if (now - lastClickTime) < CLICK_COOLDOWN then
		return
	end
	lastClickTime = now
	playClickSquash()
	Remotes.RequestPCClick:FireServer()
end

function PCWorkController.IsActive(): boolean
	return isActive
end

function PCWorkController.RequestExit()
	if not isActive then
		return
	end
	Remotes.RequestExitPC:FireServer()
end

function PCWorkController.ApplyState(state: { [string]: any })
	if typeof(state) ~= "table" or state.Ready ~= true then
		return
	end
	currentState = state
	if isActive then
		refreshVisuals()
	end
end

function PCWorkController.ApplySession(payload: { [string]: any })
	local active = typeof(payload) == "table" and payload.Active == true
	local prevActive = isActive
	isActive = active
	if active then
		sessionInfo = payload
		updateResponsiveLayout()
		refreshVisuals()
		workGui.Enabled = true
	else
		sessionInfo = nil
		workGui.Enabled = false
	end

	if prevActive ~= active and callbacks and callbacks.OnSessionChanged then
		callbacks.OnSessionChanged(active)
	end
end

function PCWorkController.Init(workCallbacks: WorkCallbacks)
	callbacks = workCallbacks

	local existing = playerGui:FindFirstChild("AISlopWorkOverlay")
	if existing then
		existing:Destroy()
	end

	workGui = Instance.new("ScreenGui")
	workGui.Name = "AISlopWorkOverlay"
	workGui.DisplayOrder = 6
	workGui.IgnoreGuiInset = false
	workGui.ResetOnSpawn = false
	workGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	workGui.Enabled = false
	workGui.Parent = playerGui

	panel = Instance.new("Frame")
	panel.Name = "WorkPanel"
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Position = UDim2.new(0.5, 0, 1, -16)
	panel.Size = UDim2.fromOffset(330, 128)
	panel.BackgroundColor3 = Color3.fromHex("#141923")
	panel.BackgroundTransparency = 0.06
	panel.Active = true
	addCorner(panel, 12)
	panelStroke = addStroke(panel, "#39FF88", 2)
	panel.Parent = workGui

	panelConstraint = Instance.new("UISizeConstraint")
	panelConstraint.MinSize = Vector2.new(260, 120)
	panelConstraint.MaxSize = Vector2.new(350, 134)
	panelConstraint.Parent = panel

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = panel

	-- Header row
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 34)
	header.BackgroundTransparency = 1
	header.Parent = panel

	pcNameLabel = Instance.new("TextLabel")
	pcNameLabel.Name = "PCNameLabel"
	pcNameLabel.Size = UDim2.new(0.42, -4, 1, 0)
	pcNameLabel.BackgroundTransparency = 1
	pcNameLabel.Font = Enum.Font.GothamBold
	pcNameLabel.TextColor3 = Color3.fromHex("#FFFFFF")
	pcNameLabel.TextXAlignment = Enum.TextXAlignment.Left
	pcNameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	pcNameLabel.TextScaled = true
	pcNameLabel.Text = "Potato PC"
	addTextConstraint(pcNameLabel, 13, 19)
	pcNameLabel.Parent = header

	rateBadge = Instance.new("TextLabel")
	rateBadge.Name = "RateBadge"
	rateBadge.AnchorPoint = Vector2.new(1, 0.5)
	rateBadge.Position = UDim2.new(1, -70, 0.5, 0)
	rateBadge.Size = UDim2.new(0.38, 0, 0, 26)
	rateBadge.BackgroundColor3 = Color3.fromHex("#1E2636")
	rateBadge.Font = Enum.Font.GothamBold
	rateBadge.TextColor3 = Color3.fromHex("#39FF88")
	rateBadge.TextScaled = true
	rateBadge.Text = "+5 Slop / click"
	addCorner(rateBadge, 7)
	addStroke(rateBadge, "#39FF88", 1)
	addTextConstraint(rateBadge, 10, 14)
	rateBadge.Parent = header

	exitButton = Instance.new("TextButton")
	exitButton.Name = "ExitButton"
	exitButton.AnchorPoint = Vector2.new(1, 0.5)
	exitButton.Position = UDim2.new(1, 0, 0.5, 0)
	exitButton.Size = UDim2.fromOffset(64, 34)
	exitButton.BackgroundColor3 = Color3.fromHex("#FF5A5F")
	exitButton.Font = Enum.Font.GothamBold
	exitButton.TextColor3 = Color3.fromHex("#FFFFFF")
	exitButton.TextScaled = true
	exitButton.Text = "EXIT"
	addCorner(exitButton, 8)
	addTextConstraint(exitButton, 12, 16)
	exitButton.Parent = header

	-- Main tactile WORK button
	workButton = Instance.new("TextButton")
	workButton.Name = "WorkButton"
	workButton.Position = UDim2.fromOffset(0, 40)
	workButton.Size = UDim2.new(1, 0, 0, 52)
	workButton.BackgroundColor3 = Color3.fromHex("#39FF88")
	workButton.AutoButtonColor = false
	workButton.Font = Enum.Font.GothamBold
	workButton.TextColor3 = Color3.fromHex("#0F172A")
	workButton.TextScaled = true
	workButton.Text = "WORK (+5 Slop)"
	addCorner(workButton, 10)
	workStroke = addStroke(workButton, "#FFFFFF", 2)
	addTextConstraint(workButton, 15, 22)
	workButton.Parent = panel

	workScale = Instance.new("UIScale")
	workScale.Scale = 1
	workScale.Parent = workButton

	hintLabel = Instance.new("TextLabel")
	hintLabel.Name = "HintLabel"
	hintLabel.Position = UDim2.new(0, 0, 1, -18)
	hintLabel.Size = UDim2.new(1, 0, 0, 18)
	hintLabel.BackgroundTransparency = 1
	hintLabel.Font = Enum.Font.GothamMedium
	hintLabel.TextColor3 = Color3.fromHex("#A9B4C7")
	hintLabel.TextScaled = true
	hintLabel.Text = ""
	addTextConstraint(hintLabel, 10, 13)
	hintLabel.Parent = panel

	refreshHintText()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshHintText)

	workButton.Activated:Connect(function()
		sendWorkClick(true)
	end)

	exitButton.Activated:Connect(function()
		PCWorkController.RequestExit()
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if not isActive then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape and not gameProcessed then
			PCWorkController.RequestExit()
			return
		end
		if
			UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
			and input.UserInputType == Enum.UserInputType.MouseButton1
			and not gameProcessed
		then
			sendWorkClick(false)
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
	if RunService:IsStudio() then
		workGui:GetAttributeChangedSignal("TestViewportSize"):Connect(updateResponsiveLayout)
	end
	bindViewport()
end

return PCWorkController
