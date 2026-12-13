--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GridConfig = require(Shared:WaitForChild("GridConfig"))
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local OverclockConfig = require(Shared:WaitForChild("OverclockConfig"))

export type OperatorCallbacks = {
	OnSetOverclock: (mode: OverclockConfig.OverclockMode) -> { [string]: any },
}

type TierCardRefs = {
	Root: Frame,
	Stroke: UIStroke,
	ActionButton: TextButton,
	ActionStroke: UIStroke,
	Tier: OverclockConfig.OverclockTierDef,
}

local AUTO_CLOSE_DISTANCE = 20

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local OperatorConsoleController = {}

local modalGui: ScreenGui
local panel: Frame
local tabOverclockBtn: TextButton
local tabOverclockStroke: UIStroke
local tabLLMButton: TextButton
local tabLLMStroke: UIStroke
local overclockPage: Frame
local llmPage: Frame
local statusModeBadge: TextLabel
local statusRateLabel: TextLabel
local brokenAlertLabel: TextLabel
local tierCards: { TierCardRefs } = {}

local activeTab: "Overclock" | "LLM" = "Overclock"
local activePlot: Model? = nil
local currentState: { [string]: any }? = nil
local callbacks: OperatorCallbacks? = nil
local busy = false
local proximityConn: RBXScriptConnection? = nil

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

local function stopProximityWatch()
	if proximityConn then
		proximityConn:Disconnect()
		proximityConn = nil
	end
end

local function countBrokenByType(state: { [string]: any }?): (number, number)
	if not state or typeof(state.BrokenSlots) ~= "table" then
		return 0, 0
	end
	local brokenPCs = 0
	local brokenServers = 0
	for k, isBroken in state.BrokenSlots do
		if isBroken == true then
			local slotIdx = tonumber(k)
			if slotIdx and GridConfig.GetSlotType(slotIdx) == "Server" then
				brokenServers += 1
			else
				brokenPCs += 1
			end
		end
	end
	return brokenPCs, brokenServers
end

local function refreshUI()
	if not modalGui or not modalGui.Enabled then
		return
	end

	local isOC = (activeTab == "Overclock")
	overclockPage.Visible = isOC
	llmPage.Visible = not isOC

	tabOverclockBtn.BackgroundColor3 = if isOC then Color3.fromHex("#1B3B4B") else Color3.fromHex("#1E2636")
	tabOverclockBtn.TextColor3 = if isOC then Color3.fromHex("#38E8FF") else Color3.fromHex("#A9B4C7")
	tabOverclockStroke.Color = if isOC then Color3.fromHex("#38E8FF") else Color3.fromHex("#2B364C")

	tabLLMButton.BackgroundColor3 = if not isOC then Color3.fromHex("#2B1E47") else Color3.fromHex("#1E2636")
	tabLLMButton.TextColor3 = if not isOC then Color3.fromHex("#FF4FD8") else Color3.fromHex("#94A3B8")
	tabLLMStroke.Color = if not isOC then Color3.fromHex("#FF4FD8") else Color3.fromHex("#2B364C")

	local mode = if currentState and OverclockConfig.IsValidMode(currentState.OverclockMode)
		then (currentState.OverclockMode :: OverclockConfig.OverclockMode)
		else "Off"
	local activeTier = OverclockConfig.GetTier(mode)
	local accentHex = if activeTier then activeTier.AccentHex else "#94A3B8"
	local rate = if currentState and typeof(currentState.SlopPerSecond) == "number" then currentState.SlopPerSecond else 0
	local brokenPCs, brokenServers = countBrokenByType(currentState)

	statusModeBadge.Text = "MODE: " .. string.upper(if activeTier then activeTier.Name else mode)
	statusModeBadge.BackgroundColor3 = Color3.fromHex(accentHex)
	statusRateLabel.Text = ItemCatalog.FormatNumber(rate) .. " Slop/s"

	if brokenPCs > 0 and brokenServers > 0 then
		brokenAlertLabel.Text = string.format("VGA Broken (%d) • Servers Down (%d) — Hold [E] to Fix!", brokenPCs, brokenServers)
		brokenAlertLabel.TextColor3 = Color3.fromHex("#FF5A5F")
	elseif brokenPCs > 0 then
		brokenAlertLabel.Text = string.format("VGA Broken (%d) — Walk to glowing PC & hold [E] to Repair!", brokenPCs)
		brokenAlertLabel.TextColor3 = Color3.fromHex("#FF5A5F")
	elseif brokenServers > 0 then
		brokenAlertLabel.Text = string.format("Servers Down (%d) — Walk to Server & hold [E] to Maintain!", brokenServers)
		brokenAlertLabel.TextColor3 = Color3.fromHex("#FF5A5F")
	else
		brokenAlertLabel.Text = "All Office Systems Healthy"
		brokenAlertLabel.TextColor3 = Color3.fromHex("#39FF88")
	end

	for _, refs in tierCards do
		local isCurrent = (refs.Tier.Id == mode)
		if isCurrent then
			refs.Stroke.Color = Color3.fromHex(refs.Tier.AccentHex)
			refs.Stroke.Thickness = 2.4
			refs.ActionButton.BackgroundColor3 = Color3.fromHex("#273145")
			refs.ActionButton.TextColor3 = Color3.fromHex(refs.Tier.AccentHex)
			refs.ActionButton.Text = "ACTIVE"
			refs.ActionStroke.Color = Color3.fromHex(refs.Tier.AccentHex)
		else
			refs.Stroke.Color = Color3.fromHex("#2B364C")
			refs.Stroke.Thickness = 1.5
			refs.ActionButton.BackgroundColor3 = Color3.fromHex(refs.Tier.AccentHex)
			refs.ActionButton.TextColor3 = Color3.fromHex("#0F172A")
			refs.ActionButton.Text = "ACTIVATE"
			refs.ActionStroke.Color = Color3.fromHex("#FFFFFF")
		end
	end
end

local function updateResponsiveSize()
	if not panel then
		return
	end
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	if vp.X < 600 then
		panel.Size = UDim2.fromScale(0.94, 0.78)
	elseif vp.Y < 540 then
		panel.Size = UDim2.fromScale(0.84, 0.86)
	else
		panel.Size = UDim2.fromOffset(480, 446)
	end
end

function OperatorConsoleController.IsOpen(): boolean
	return modalGui ~= nil and modalGui.Enabled
end

function OperatorConsoleController.Open(plot: Model?)
	if not modalGui then
		return
	end
	activePlot = plot or activePlot
	activeTab = "Overclock"
	updateResponsiveSize()
	modalGui.Enabled = true
	refreshUI()

	stopProximityWatch()
	proximityConn = RunService.Heartbeat:Connect(function()
		if not modalGui.Enabled or not activePlot then
			stopProximityWatch()
			return
		end
		local building = activePlot:FindFirstChild("Building")
		local opDesk = if building then building:FindFirstChild("OperatorDesk") else nil
		local anchor = if opDesk then (opDesk:FindFirstChild("PromptAnchor") or (opDesk :: Model).PrimaryPart) else nil
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if anchor and anchor:IsA("BasePart") and hrp and hrp:IsA("BasePart") then
			if (hrp.Position - anchor.Position).Magnitude > AUTO_CLOSE_DISTANCE then
				OperatorConsoleController.Close()
			end
		end
	end)
end

function OperatorConsoleController.Close()
	stopProximityWatch()
	activePlot = nil
	if modalGui then
		modalGui.Enabled = false
	end
end

function OperatorConsoleController.ApplyState(state: { [string]: any })
	if typeof(state) ~= "table" or state.Ready ~= true then
		return
	end
	currentState = state
	refreshUI()
end

function OperatorConsoleController.Init(cbs: OperatorCallbacks)
	callbacks = cbs
	table.clear(tierCards)

	local existing = playerGui:FindFirstChild("AISlopOperatorUI")
	if existing then
		existing:Destroy()
	end

	modalGui = Instance.new("ScreenGui")
	modalGui.Name = "AISlopOperatorUI"
	modalGui.DisplayOrder = 10
	modalGui.IgnoreGuiInset = false
	modalGui.ResetOnSpawn = false
	modalGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	modalGui.Enabled = false
	modalGui.Parent = playerGui

	local scrim = Instance.new("TextButton")
	scrim.Name = "Scrim"
	scrim.Size = UDim2.fromScale(1, 1)
	scrim.BackgroundColor3 = Color3.fromHex("#090C12")
	scrim.BackgroundTransparency = 0.45
	scrim.AutoButtonColor = false
	scrim.Text = ""
	scrim.Parent = modalGui

	panel = Instance.new("Frame")
	panel.Name = "ConsolePanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(480, 446)
	panel.BackgroundColor3 = Color3.fromHex("#141923")
	panel.Active = true
	addCorner(panel, 12)
	addStroke(panel, "#38E8FF", 2)
	panel.Parent = modalGui

	local sizeCap = Instance.new("UISizeConstraint")
	sizeCap.MinSize = Vector2.new(290, 340)
	sizeCap.MaxSize = Vector2.new(540, 520)
	sizeCap.Parent = panel

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 12)
	pad.PaddingBottom = UDim.new(0, 12)
	pad.PaddingLeft = UDim.new(0, 14)
	pad.PaddingRight = UDim.new(0, 14)
	pad.Parent = panel

	-- Header
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 40)
	header.BackgroundTransparency = 1
	header.Parent = panel

	local headerTitle = Instance.new("TextLabel")
	headerTitle.Name = "Title"
	headerTitle.Size = UDim2.new(1, -50, 1, 0)
	headerTitle.BackgroundTransparency = 1
	headerTitle.Font = Enum.Font.GothamBlack
	headerTitle.Text = "OPERATOR CONSOLE"
	headerTitle.TextColor3 = Color3.fromHex("#38E8FF")
	headerTitle.TextXAlignment = Enum.TextXAlignment.Left
	headerTitle.TextScaled = true
	addTextConstraint(headerTitle, 16, 24)
	headerTitle.Parent = header

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseButton"
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.new(1, 0, 0.5, 0)
	closeBtn.Size = UDim2.fromOffset(38, 38)
	closeBtn.BackgroundColor3 = Color3.fromHex("#1E2636")
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.fromHex("#FF5A5F")
	closeBtn.TextScaled = true
	addCorner(closeBtn, 9)
	addStroke(closeBtn, "#FF5A5F", 1.8)
	addTextConstraint(closeBtn, 14, 20)
	closeBtn.Parent = header

	-- Tabs
	local tabRow = Instance.new("Frame")
	tabRow.Name = "TabRow"
	tabRow.Position = UDim2.fromOffset(0, 46)
	tabRow.Size = UDim2.new(1, 0, 0, 34)
	tabRow.BackgroundTransparency = 1
	tabRow.Parent = panel

	tabOverclockBtn = Instance.new("TextButton")
	tabOverclockBtn.Name = "OverclockTab"
	tabOverclockBtn.Size = UDim2.new(0.5, -4, 1, 0)
	tabOverclockBtn.BackgroundColor3 = Color3.fromHex("#1B3B4B")
	tabOverclockBtn.Font = Enum.Font.GothamBold
	tabOverclockBtn.Text = "OVERCLOCK"
	tabOverclockBtn.TextColor3 = Color3.fromHex("#38E8FF")
	tabOverclockBtn.TextScaled = true
	addCorner(tabOverclockBtn, 8)
	tabOverclockStroke = addStroke(tabOverclockBtn, "#38E8FF", 1.5)
	addTextConstraint(tabOverclockBtn, 11, 15)
	tabOverclockBtn.Parent = tabRow

	tabLLMButton = Instance.new("TextButton")
	tabLLMButton.Name = "LLMTab"
	tabLLMButton.Position = UDim2.new(0.5, 4, 0, 0)
	tabLLMButton.Size = UDim2.new(0.5, -4, 1, 0)
	tabLLMButton.BackgroundColor3 = Color3.fromHex("#1E2636")
	tabLLMButton.Font = Enum.Font.GothamBold
	tabLLMButton.Text = "LLM MODEL (SOON)"
	tabLLMButton.TextColor3 = Color3.fromHex("#94A3B8")
	tabLLMButton.TextScaled = true
	addCorner(tabLLMButton, 8)
	tabLLMStroke = addStroke(tabLLMButton, "#2B364C", 1.5)
	addTextConstraint(tabLLMButton, 10, 14)
	tabLLMButton.Parent = tabRow

	-- Overclock Page
	overclockPage = Instance.new("Frame")
	overclockPage.Name = "OverclockPage"
	overclockPage.Position = UDim2.fromOffset(0, 88)
	overclockPage.Size = UDim2.new(1, 0, 1, -88)
	overclockPage.BackgroundTransparency = 1
	overclockPage.Parent = panel

	local statusCard = Instance.new("Frame")
	statusCard.Name = "StatusCard"
	statusCard.Size = UDim2.new(1, 0, 0, 56)
	statusCard.BackgroundColor3 = Color3.fromHex("#1E2636")
	addCorner(statusCard, 10)
	addStroke(statusCard, "#2B364C", 1.5)
	statusCard.Parent = overclockPage

	statusModeBadge = Instance.new("TextLabel")
	statusModeBadge.Name = "ModeBadge"
	statusModeBadge.Position = UDim2.fromOffset(8, 7)
	statusModeBadge.Size = UDim2.new(0.62, -12, 0, 22)
	statusModeBadge.BackgroundColor3 = Color3.fromHex("#94A3B8")
	statusModeBadge.Font = Enum.Font.GothamBlack
	statusModeBadge.Text = "MODE: STANDARD (OFF)"
	statusModeBadge.TextColor3 = Color3.fromHex("#0F172A")
	statusModeBadge.TextScaled = true
	addCorner(statusModeBadge, 6)
	addTextConstraint(statusModeBadge, 10, 13)
	statusModeBadge.Parent = statusCard

	statusRateLabel = Instance.new("TextLabel")
	statusRateLabel.Name = "RateLabel"
	statusRateLabel.AnchorPoint = Vector2.new(1, 0)
	statusRateLabel.Position = UDim2.new(1, -10, 0, 7)
	statusRateLabel.Size = UDim2.new(0.36, -6, 0, 22)
	statusRateLabel.BackgroundTransparency = 1
	statusRateLabel.Font = Enum.Font.GothamBold
	statusRateLabel.Text = "0 Slop/s"
	statusRateLabel.TextColor3 = Color3.fromHex("#38E8FF")
	statusRateLabel.TextXAlignment = Enum.TextXAlignment.Right
	statusRateLabel.TextScaled = true
	addTextConstraint(statusRateLabel, 11, 15)
	statusRateLabel.Parent = statusCard

	brokenAlertLabel = Instance.new("TextLabel")
	brokenAlertLabel.Name = "BrokenAlertLabel"
	brokenAlertLabel.Position = UDim2.fromOffset(10, 32)
	brokenAlertLabel.Size = UDim2.new(1, -20, 0, 18)
	brokenAlertLabel.BackgroundTransparency = 1
	brokenAlertLabel.Font = Enum.Font.GothamBold
	brokenAlertLabel.Text = "All Office PCs Healthy"
	brokenAlertLabel.TextColor3 = Color3.fromHex("#39FF88")
	brokenAlertLabel.TextXAlignment = Enum.TextXAlignment.Left
	brokenAlertLabel.TextScaled = true
	addTextConstraint(brokenAlertLabel, 9, 13)
	brokenAlertLabel.Parent = statusCard

	local tiersList = Instance.new("ScrollingFrame")
	tiersList.Name = "TiersList"
	tiersList.Position = UDim2.fromOffset(0, 64)
	tiersList.Size = UDim2.new(1, 0, 1, -64)
	tiersList.BackgroundTransparency = 1
	tiersList.BorderSizePixel = 0
	tiersList.ScrollBarThickness = 4
	tiersList.ScrollBarImageColor3 = Color3.fromHex("#38E8FF")
	tiersList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	tiersList.CanvasSize = UDim2.new(0, 0, 0, 0)
	tiersList.Parent = overclockPage

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 8)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = tiersList

	local listPad = Instance.new("UIPadding")
	listPad.PaddingTop = UDim.new(0, 2)
	listPad.PaddingBottom = UDim.new(0, 4)
	listPad.PaddingLeft = UDim.new(0, 2)
	listPad.PaddingRight = UDim.new(0, 2)
	listPad.Parent = tiersList

	for _, tier in OverclockConfig.GetSortedTiers() do
		local card = Instance.new("Frame")
		card.Name = "Tier_" .. tier.Id
		card.Size = UDim2.new(1, 0, 0, 80)
		card.LayoutOrder = tier.Order
		card.BackgroundColor3 = Color3.fromHex("#1E2636")
		addCorner(card, 10)
		local stroke = addStroke(card, "#2B364C", 1.5)
		card.Parent = tiersList

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.fromOffset(10, 6)
		nameLbl.Size = UDim2.new(1, -124, 0, 22)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.Text = tier.Name
		nameLbl.TextColor3 = Color3.fromHex("#FFFFFF")
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextScaled = true
		addTextConstraint(nameLbl, 12, 17)
		nameLbl.Parent = card

		local pillRow = Instance.new("Frame")
		pillRow.Position = UDim2.fromOffset(10, 30)
		pillRow.Size = UDim2.new(1, -124, 0, 20)
		pillRow.BackgroundTransparency = 1
		pillRow.Parent = card

		local outBadge = Instance.new("TextLabel")
		outBadge.Size = UDim2.new(0.48, -3, 1, 0)
		outBadge.BackgroundColor3 = Color3.fromHex("#141923")
		outBadge.Font = Enum.Font.GothamBold
		outBadge.Text = tier.OutputLabel
		outBadge.TextColor3 = Color3.fromHex(tier.AccentHex)
		outBadge.TextScaled = true
		addCorner(outBadge, 5)
		addTextConstraint(outBadge, 9, 12)
		outBadge.Parent = pillRow

		local riskBadge = Instance.new("TextLabel")
		riskBadge.Position = UDim2.new(0.48, 3, 0, 0)
		riskBadge.Size = UDim2.new(0.52, -3, 1, 0)
		riskBadge.BackgroundColor3 = Color3.fromHex("#141923")
		riskBadge.Font = Enum.Font.GothamMedium
		riskBadge.Text = tier.RiskLabel
		riskBadge.TextColor3 = Color3.fromHex("#A9B4C7")
		riskBadge.TextScaled = true
		addCorner(riskBadge, 5)
		addTextConstraint(riskBadge, 9, 12)
		riskBadge.Parent = pillRow

		local descLbl = Instance.new("TextLabel")
		descLbl.Position = UDim2.fromOffset(10, 53)
		descLbl.Size = UDim2.new(1, -124, 0, 20)
		descLbl.BackgroundTransparency = 1
		descLbl.Font = Enum.Font.Gotham
		descLbl.Text = tier.Description
		descLbl.TextColor3 = Color3.fromHex("#94A3B8")
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextTruncate = Enum.TextTruncate.AtEnd
		descLbl.TextScaled = true
		addTextConstraint(descLbl, 9, 12)
		descLbl.Parent = card

		local actionBtn = Instance.new("TextButton")
		actionBtn.Name = "ActivateButton"
		actionBtn.AnchorPoint = Vector2.new(1, 0.5)
		actionBtn.Position = UDim2.new(1, -10, 0.5, 0)
		actionBtn.Size = UDim2.fromOffset(102, 46)
		actionBtn.BackgroundColor3 = Color3.fromHex(tier.AccentHex)
		actionBtn.AutoButtonColor = false
		actionBtn.Font = Enum.Font.GothamBlack
		actionBtn.Text = "ACTIVATE"
		actionBtn.TextColor3 = Color3.fromHex("#0F172A")
		actionBtn.TextScaled = true
		addCorner(actionBtn, 9)
		local actionStroke = addStroke(actionBtn, "#FFFFFF", 1.5)
		addTextConstraint(actionBtn, 11, 15)
		actionBtn.Parent = card

		table.insert(tierCards, {
			Root = card,
			Stroke = stroke,
			ActionButton = actionBtn,
			ActionStroke = actionStroke,
			Tier = tier,
		})

		actionBtn.Activated:Connect(function()
			if busy or not callbacks then
				return
			end
			if currentState and currentState.OverclockMode == tier.Id then
				return
			end
			busy = true
			callbacks.OnSetOverclock(tier.Id)
			busy = false
		end)
	end

	-- LLM Placeholder Page (Slice G4 preview)
	llmPage = Instance.new("Frame")
	llmPage.Name = "LLMPage"
	llmPage.Position = UDim2.fromOffset(0, 88)
	llmPage.Size = UDim2.new(1, 0, 1, -88)
	llmPage.BackgroundColor3 = Color3.fromHex("#1E2636")
	llmPage.Visible = false
	addCorner(llmPage, 10)
	addStroke(llmPage, "#FF4FD8", 1.5)
	llmPage.Parent = panel

	local llmMsg = Instance.new("TextLabel")
	llmMsg.AnchorPoint = Vector2.new(0.5, 0.5)
	llmMsg.Position = UDim2.fromScale(0.5, 0.5)
	llmMsg.Size = UDim2.new(0.86, 0, 0, 96)
	llmMsg.BackgroundTransparency = 1
	llmMsg.Font = Enum.Font.GothamBold
	llmMsg.TextWrapped = true
	llmMsg.TextScaled = true
	llmMsg.Text = "COMPANY LLM UPGRADES\n\nComing in Slice G4 — Upgrade your company's AI model from SlopGPT-0.5 to SlopGPT-Omega!"
	llmMsg.TextColor3 = Color3.fromHex("#E2E8F0")
	addTextConstraint(llmMsg, 12, 18)
	llmMsg.Parent = llmPage

	tabOverclockBtn.Activated:Connect(function()
		activeTab = "Overclock"
		refreshUI()
	end)
	tabLLMButton.Activated:Connect(function()
		activeTab = "LLM"
		refreshUI()
	end)

	scrim.Activated:Connect(OperatorConsoleController.Close)
	closeBtn.Activated:Connect(OperatorConsoleController.Close)

	local cam = Workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveSize)
	end
	updateResponsiveSize()
end

return OperatorConsoleController
