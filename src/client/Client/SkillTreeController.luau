--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local SkillTreeConfig = require(Shared:WaitForChild("SkillTreeConfig"))
local SkillTreeGraphView = require(script.Parent:WaitForChild("SkillTreeGraphView"))

export type SkillTreeCallbacks = {
	OnUpgradeSkill: (nodeId: string) -> { [string]: any },
}

local SkillTreeController = {}

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local modalGui: ScreenGui
local panel: Frame
local summaryPill: TextLabel
local branchBadge: TextLabel
local nodeTitleLabel: TextLabel
local levelLabel: TextLabel
local progressFill: Frame
local currentEffectLabel: TextLabel
local nextEffectLabel: TextLabel
local reqLabel: TextLabel
local descLabel: TextLabel
local upgradeButton: TextButton
local upgradeStroke: UIStroke

local callbacks: SkillTreeCallbacks? = nil
local currentState: { [string]: any }? = nil
local selectedNodeId: string = "money_mult"
local busy = false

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

local function updateResponsiveSize()
	if not panel then
		return
	end
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	if vp.X < 740 or vp.Y < 500 then
		panel.Size = UDim2.fromScale(0.95, 0.88)
	else
		panel.Size = UDim2.fromOffset(680, 448)
	end
end

local function refreshUI()
	if not modalGui or not modalGui.Enabled then
		return
	end

	local skillLevels = if currentState and typeof(currentState.SkillLevels) == "table"
		then currentState.SkillLevels
		else nil
	local cash = if currentState and typeof(currentState.Cash) == "number" then currentState.Cash else 0
	local moneyMult = SkillTreeConfig.GetMoneyMultiplier(skillLevels)
	local slopMult = SkillTreeConfig.GetSlopMultiplier(skillLevels)

	summaryPill.Text = string.format(
		"Cash x%.2f • Slop x%.2f • %d PC • %d Staff",
		moneyMult,
		slopMult,
		SkillTreeConfig.GetMaxPCSlots(skillLevels),
		SkillTreeConfig.GetMaxWorkers(skillLevels)
	)

	SkillTreeGraphView.Update(currentState, selectedNodeId)

	local def = SkillTreeConfig.GetNode(selectedNodeId) or SkillTreeConfig.Nodes.money_mult
	local curLvl = SkillTreeConfig.GetLevel(skillLevels, def.Id)
	local reqMet, reqMsg = SkillTreeConfig.AreRequirementsMet(skillLevels, def.Id)
	local nextCost = SkillTreeConfig.GetNextCost(skillLevels, def.Id)

	branchBadge.Text = string.upper(def.Branch)
	branchBadge.BackgroundColor3 = Color3.fromHex(def.AccentHex)
	nodeTitleLabel.Text = def.Name
	descLabel.Text = def.Description

	if def.IsComingSoon then
		levelLabel.Text = def.ComingSoonTag or "COMING SOON"
		levelLabel.TextColor3 = Color3.fromHex(def.AccentHex)
		progressFill.Size = UDim2.fromScale(0, 1)
		currentEffectLabel.Text = "Planned: " .. def.FormatEffect(def.MaxLevel)
		nextEffectLabel.Text = "Status: Unlockable in upcoming update"
		nextEffectLabel.TextColor3 = Color3.fromHex("#A9B4C7")
		reqLabel.Text = if reqMsg then reqMsg else "Branch planned for next update"
		reqLabel.TextColor3 = Color3.fromHex("#FFD147")

		upgradeButton.Text = def.ComingSoonTag or "COMING SOON"
		upgradeButton.BackgroundColor3 = Color3.fromHex("#252D3F")
		upgradeButton.TextColor3 = Color3.fromHex("#94A3B8")
		upgradeStroke.Color = Color3.fromHex("#475569")
		return
	end

	if def.IsRoot then
		levelLabel.Text = "ACTIVE ROOT"
		levelLabel.TextColor3 = Color3.fromHex(def.AccentHex)
		progressFill.Size = UDim2.fromScale(1, 1)
		progressFill.BackgroundColor3 = Color3.fromHex(def.AccentHex)
		currentEffectLabel.Text = "Effect: " .. def.FormatEffect(1)
		nextEffectLabel.Text = "All primary skill branches available"
		nextEffectLabel.TextColor3 = Color3.fromHex("#39FF88")
		reqLabel.Text = "Core Requirement Met"
		reqLabel.TextColor3 = Color3.fromHex("#39FF88")

		upgradeButton.Text = "ACTIVE"
		upgradeButton.BackgroundColor3 = Color3.fromHex("#132A38")
		upgradeButton.TextColor3 = Color3.fromHex("#38E8FF")
		upgradeStroke.Color = Color3.fromHex("#38E8FF")
		return
	end

	local ratio = math.clamp(curLvl / math.max(1, def.MaxLevel), 0, 1)
	levelLabel.Text = string.format("Level %d / %d", curLvl, def.MaxLevel)
	levelLabel.TextColor3 = Color3.fromHex(def.AccentHex)
	progressFill.Size = UDim2.fromScale(ratio, 1)
	progressFill.BackgroundColor3 = Color3.fromHex(def.AccentHex)

	currentEffectLabel.Text = "Current: " .. def.FormatEffect(curLvl)
	if curLvl < def.MaxLevel then
		nextEffectLabel.Text = string.format("Next (Lv.%d): %s", curLvl + 1, def.FormatEffect(curLvl + 1))
		nextEffectLabel.TextColor3 = Color3.fromHex("#39FF88")
	else
		nextEffectLabel.Text = "Max tier reached!"
		nextEffectLabel.TextColor3 = Color3.fromHex("#FFD147")
	end

	if reqMet then
		reqLabel.Text = "Prerequisites Met"
		reqLabel.TextColor3 = Color3.fromHex("#39FF88")
	else
		reqLabel.Text = reqMsg or "Locked prerequisite"
		reqLabel.TextColor3 = Color3.fromHex("#FF5A5F")
	end

	if curLvl >= def.MaxLevel or not nextCost then
		upgradeButton.Text = "MAX LEVEL"
		upgradeButton.BackgroundColor3 = Color3.fromHex("#252D3F")
		upgradeButton.TextColor3 = Color3.fromHex("#FFD147")
		upgradeStroke.Color = Color3.fromHex("#FFD147")
	elseif not reqMet then
		upgradeButton.Text = "LOCKED"
		upgradeButton.BackgroundColor3 = Color3.fromHex("#252D3F")
		upgradeButton.TextColor3 = Color3.fromHex("#94A3B8")
		upgradeStroke.Color = Color3.fromHex("#475569")
	elseif cash >= nextCost then
		local verb = if curLvl == 0 then "UNLOCK" else "UPGRADE"
		upgradeButton.Text = string.format("%s • %s Cash", verb, ItemCatalog.FormatNumber(nextCost))
		upgradeButton.BackgroundColor3 = Color3.fromHex("#39FF88")
		upgradeButton.TextColor3 = Color3.fromHex("#0F172A")
		upgradeStroke.Color = Color3.fromHex("#FFFFFF")
	else
		local missing = nextCost - cash
		upgradeButton.Text = "NEED " .. ItemCatalog.FormatNumber(missing) .. " MORE"
		upgradeButton.BackgroundColor3 = Color3.fromHex("#2B364C")
		upgradeButton.TextColor3 = Color3.fromHex("#FF5A5F")
		upgradeStroke.Color = Color3.fromHex("#FF5A5F")
	end
end

function SkillTreeController.IsOpen(): boolean
	return modalGui ~= nil and modalGui.Enabled
end

function SkillTreeController.Open()
	if not modalGui then
		return
	end
	selectedNodeId = "money_mult"
	updateResponsiveSize()
	SkillTreeGraphView.ResetScroll()
	modalGui.Enabled = true
	refreshUI()
end

function SkillTreeController.Close()
	if modalGui then
		modalGui.Enabled = false
	end
end

function SkillTreeController.Toggle()
	if SkillTreeController.IsOpen() then
		SkillTreeController.Close()
	else
		SkillTreeController.Open()
	end
end

function SkillTreeController.ApplyState(state: { [string]: any })
	if typeof(state) ~= "table" or state.Ready ~= true then
		return
	end
	currentState = state
	refreshUI()
end

function SkillTreeController.Init(cbs: SkillTreeCallbacks)
	callbacks = cbs

	local existing = playerGui:FindFirstChild("AISlopSkillTreeModal")
	if existing then
		existing:Destroy()
	end

	modalGui = Instance.new("ScreenGui")
	modalGui.Name = "AISlopSkillTreeModal"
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
	panel.Name = "SkillPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(680, 448)
	panel.BackgroundColor3 = Color3.fromHex("#141923")
	panel.Active = true
	addCorner(panel, 12)
	addStroke(panel, "#39FF88", 2)
	panel.Parent = modalGui

	local sizeCap = Instance.new("UISizeConstraint")
	sizeCap.MinSize = Vector2.new(340, 320)
	sizeCap.MaxSize = Vector2.new(760, 520)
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
	header.Size = UDim2.new(1, 0, 0, 44)
	header.BackgroundTransparency = 1
	header.Parent = panel

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "TitleLabel"
	titleLbl.Size = UDim2.fromOffset(170, 34)
	titleLbl.Position = UDim2.fromOffset(0, 3)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBlack
	titleLbl.Text = "SKILL TREE"
	titleLbl.TextColor3 = Color3.fromHex("#39FF88")
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextScaled = true
	addTextConstraint(titleLbl, 16, 24)
	titleLbl.Parent = header

	summaryPill = Instance.new("TextLabel")
	summaryPill.Name = "SummaryPill"
	summaryPill.AnchorPoint = Vector2.new(1, 0.5)
	summaryPill.Position = UDim2.new(1, -46, 0.5, 0)
	summaryPill.Size = UDim2.fromOffset(304, 30)
	summaryPill.BackgroundColor3 = Color3.fromHex("#1E2636")
	summaryPill.Font = Enum.Font.GothamBold
	summaryPill.Text = "Cash x1.00 • Spd 100% • 2 PC • 2 Staff"
	summaryPill.TextColor3 = Color3.fromHex("#FFD147")
	summaryPill.TextScaled = true
	addCorner(summaryPill, 8)
	addStroke(summaryPill, "#2B364C", 1.5)
	addTextConstraint(summaryPill, 10, 14)
	summaryPill.Parent = header

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseButton"
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.new(1, 0, 0.5, 0)
	closeBtn.Size = UDim2.fromOffset(36, 36)
	closeBtn.BackgroundColor3 = Color3.fromHex("#1E2636")
	closeBtn.AutoButtonColor = false
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.fromHex("#FF5A5F")
	closeBtn.TextScaled = true
	addCorner(closeBtn, 8)
	addStroke(closeBtn, "#FF5A5F", 1.5)
	addTextConstraint(closeBtn, 14, 20)
	closeBtn.Parent = header

	-- Body split: GraphCanvas left (60%), InspectorPanel right (40%)
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Position = UDim2.fromOffset(0, 50)
	body.Size = UDim2.new(1, 0, 1, -50)
	body.BackgroundTransparency = 1
	body.Parent = panel

	local graphCanvas = Instance.new("Frame")
	graphCanvas.Name = "GraphCanvas"
	graphCanvas.Size = UDim2.new(0.59, -6, 1, 0)
	graphCanvas.BackgroundColor3 = Color3.fromHex("#0D121B")
	graphCanvas.ClipsDescendants = true
	addCorner(graphCanvas, 10)
	addStroke(graphCanvas, "#2B364C", 1.5)
	graphCanvas.Parent = body

	SkillTreeGraphView.Create(graphCanvas, function(nodeId: string)
		selectedNodeId = nodeId
		refreshUI()
	end)

	local inspector = Instance.new("Frame")
	inspector.Name = "InspectorPanel"
	inspector.AnchorPoint = Vector2.new(1, 0)
	inspector.Position = UDim2.new(1, 0, 0, 0)
	inspector.Size = UDim2.new(0.41, -6, 1, 0)
	inspector.BackgroundColor3 = Color3.fromHex("#1A2233")
	addCorner(inspector, 10)
	addStroke(inspector, "#2B364C", 1.5)
	inspector.Parent = body

	local inspPad = Instance.new("UIPadding")
	inspPad.PaddingTop = UDim.new(0, 12)
	inspPad.PaddingBottom = UDim.new(0, 12)
	inspPad.PaddingLeft = UDim.new(0, 12)
	inspPad.PaddingRight = UDim.new(0, 12)
	inspPad.Parent = inspector

	branchBadge = Instance.new("TextLabel")
	branchBadge.Name = "BranchBadge"
	branchBadge.Size = UDim2.fromOffset(92, 22)
	branchBadge.BackgroundColor3 = Color3.fromHex("#FFD147")
	branchBadge.Font = Enum.Font.GothamBlack
	branchBadge.Text = "ECONOMY"
	branchBadge.TextColor3 = Color3.fromHex("#0F172A")
	branchBadge.TextScaled = true
	addCorner(branchBadge, 6)
	addTextConstraint(branchBadge, 9, 12)
	branchBadge.Parent = inspector

	nodeTitleLabel = Instance.new("TextLabel")
	nodeTitleLabel.Name = "NodeTitle"
	nodeTitleLabel.Position = UDim2.fromOffset(0, 28)
	nodeTitleLabel.Size = UDim2.new(1, 0, 0, 26)
	nodeTitleLabel.BackgroundTransparency = 1
	nodeTitleLabel.Font = Enum.Font.GothamBlack
	nodeTitleLabel.Text = "Money Multiplier"
	nodeTitleLabel.TextColor3 = Color3.fromHex("#FFFFFF")
	nodeTitleLabel.TextXAlignment = Enum.TextXAlignment.Left
	nodeTitleLabel.TextTruncate = Enum.TextTruncate.AtEnd
	nodeTitleLabel.TextScaled = true
	addTextConstraint(nodeTitleLabel, 14, 20)
	nodeTitleLabel.Parent = inspector

	levelLabel = Instance.new("TextLabel")
	levelLabel.Name = "LevelLabel"
	levelLabel.Position = UDim2.fromOffset(0, 56)
	levelLabel.Size = UDim2.new(1, 0, 0, 20)
	levelLabel.BackgroundTransparency = 1
	levelLabel.Font = Enum.Font.GothamBold
	levelLabel.Text = "Level 0 / 5"
	levelLabel.TextColor3 = Color3.fromHex("#FFD147")
	levelLabel.TextXAlignment = Enum.TextXAlignment.Left
	levelLabel.TextScaled = true
	addTextConstraint(levelLabel, 11, 14)
	levelLabel.Parent = inspector

	local progBg = Instance.new("Frame")
	progBg.Name = "ProgressBarBg"
	progBg.Position = UDim2.fromOffset(0, 80)
	progBg.Size = UDim2.new(1, 0, 0, 10)
	progBg.BackgroundColor3 = Color3.fromHex("#0F1520")
	progBg.ClipsDescendants = true
	addCorner(progBg, 5)
	progBg.Parent = inspector

	progressFill = Instance.new("Frame")
	progressFill.Name = "ProgressFill"
	progressFill.Size = UDim2.fromScale(0, 1)
	progressFill.BackgroundColor3 = Color3.fromHex("#FFD147")
	addCorner(progressFill, 5)
	progressFill.Parent = progBg

	currentEffectLabel = Instance.new("TextLabel")
	currentEffectLabel.Name = "CurrentEffectLabel"
	currentEffectLabel.Position = UDim2.fromOffset(0, 100)
	currentEffectLabel.Size = UDim2.new(1, 0, 0, 22)
	currentEffectLabel.BackgroundTransparency = 1
	currentEffectLabel.Font = Enum.Font.GothamBold
	currentEffectLabel.Text = "Current: +0%"
	currentEffectLabel.TextColor3 = Color3.fromHex("#E2E8F0")
	currentEffectLabel.TextXAlignment = Enum.TextXAlignment.Left
	currentEffectLabel.TextScaled = true
	addTextConstraint(currentEffectLabel, 10, 14)
	currentEffectLabel.Parent = inspector

	nextEffectLabel = Instance.new("TextLabel")
	nextEffectLabel.Name = "NextEffectLabel"
	nextEffectLabel.Position = UDim2.fromOffset(0, 124)
	nextEffectLabel.Size = UDim2.new(1, 0, 0, 22)
	nextEffectLabel.BackgroundTransparency = 1
	nextEffectLabel.Font = Enum.Font.GothamBold
	nextEffectLabel.Text = "Next: +15%"
	nextEffectLabel.TextColor3 = Color3.fromHex("#39FF88")
	nextEffectLabel.TextXAlignment = Enum.TextXAlignment.Left
	nextEffectLabel.TextScaled = true
	addTextConstraint(nextEffectLabel, 10, 14)
	nextEffectLabel.Parent = inspector

	reqLabel = Instance.new("TextLabel")
	reqLabel.Name = "ReqLabel"
	reqLabel.Position = UDim2.fromOffset(0, 150)
	reqLabel.Size = UDim2.new(1, 0, 0, 20)
	reqLabel.BackgroundTransparency = 1
	reqLabel.Font = Enum.Font.GothamMedium
	reqLabel.Text = "Prerequisites Met"
	reqLabel.TextColor3 = Color3.fromHex("#39FF88")
	reqLabel.TextXAlignment = Enum.TextXAlignment.Left
	reqLabel.TextScaled = true
	addTextConstraint(reqLabel, 9, 13)
	reqLabel.Parent = inspector

	descLabel = Instance.new("TextLabel")
	descLabel.Name = "DescriptionLabel"
	descLabel.Position = UDim2.fromOffset(0, 178)
	descLabel.Size = UDim2.new(1, 0, 1, -234)
	descLabel.BackgroundTransparency = 1
	descLabel.Font = Enum.Font.Gotham
	descLabel.Text = ""
	descLabel.TextColor3 = Color3.fromHex("#A9B4C7")
	descLabel.TextWrapped = true
	descLabel.TextXAlignment = Enum.TextXAlignment.Left
	descLabel.TextYAlignment = Enum.TextYAlignment.Top
	descLabel.TextScaled = true
	addTextConstraint(descLabel, 10, 14)
	descLabel.Parent = inspector

	upgradeButton = Instance.new("TextButton")
	upgradeButton.Name = "UpgradeButton"
	upgradeButton.AnchorPoint = Vector2.new(0, 1)
	upgradeButton.Position = UDim2.new(0, 0, 1, 0)
	upgradeButton.Size = UDim2.new(1, 0, 0, 46)
	upgradeButton.BackgroundColor3 = Color3.fromHex("#39FF88")
	upgradeButton.AutoButtonColor = false
	upgradeButton.Font = Enum.Font.GothamBlack
	upgradeButton.Text = "UNLOCK • 500 Cash"
	upgradeButton.TextColor3 = Color3.fromHex("#0F172A")
	upgradeButton.TextScaled = true
	addCorner(upgradeButton, 9)
	upgradeStroke = addStroke(upgradeButton, "#FFFFFF", 1.5)
	addTextConstraint(upgradeButton, 11, 16)
	upgradeButton.Parent = inspector

	upgradeButton.Activated:Connect(function()
		if busy or not callbacks then
			return
		end
		local def = SkillTreeConfig.GetNode(selectedNodeId)
		if not def or def.IsRoot or def.IsComingSoon then
			return
		end
		local skillLevels = if currentState and typeof(currentState.SkillLevels) == "table"
			then currentState.SkillLevels
			else nil
		local curLvl = SkillTreeConfig.GetLevel(skillLevels, def.Id)
		local reqMet = SkillTreeConfig.AreRequirementsMet(skillLevels, def.Id)
		local nextCost = SkillTreeConfig.GetNextCost(skillLevels, def.Id)
		local cash = if currentState and typeof(currentState.Cash) == "number" then currentState.Cash else 0
		if curLvl >= def.MaxLevel or not reqMet or not nextCost or cash < nextCost then
			return
		end

		busy = true
		local res = callbacks.OnUpgradeSkill(def.Id)
		busy = false
		if typeof(res) == "table" and res.State then
			SkillTreeController.ApplyState(res.State)
		else
			refreshUI()
		end
	end)

	scrim.Activated:Connect(SkillTreeController.Close)
	closeBtn.Activated:Connect(SkillTreeController.Close)

	local cam = Workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveSize)
	end
	updateResponsiveSize()
end

return SkillTreeController
