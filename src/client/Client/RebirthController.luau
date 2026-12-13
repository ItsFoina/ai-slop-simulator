--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local RebirthConfig = require(Shared:WaitForChild("RebirthConfig"))

local RebirthController = {}

export type RebirthCallbacks = {
	OnExecuteRebirth: () -> { [string]: any },
}

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local modalGui: ScreenGui
local sheet: Frame
local rebirthBadgeLabel: TextLabel
local closeButton: TextButton
local multValueLabel: TextLabel
local milestoneTitleLabel: TextLabel
local milestoneFill: Frame
local milestoneProgressText: TextLabel
local buildingUpgradeLabel: TextLabel
local giftBonusLabel: TextLabel
local actionButton: TextButton
local actionStroke: UIStroke

local callbacks: RebirthCallbacks? = nil
local currentState: { [string]: any }? = nil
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

local function refreshUI()
	if not modalGui or not modalGui.Enabled then
		return
	end
	local rebirths = if currentState and typeof(currentState.Rebirths) == "number"
		then math.max(0, math.floor(currentState.Rebirths))
		else 0
	local cash = if currentState and typeof(currentState.Cash) == "number" then currentState.Cash else 0
	local cost = if currentState and typeof(currentState.NextRebirthCost) == "number"
		then currentState.NextRebirthCost
		else RebirthConfig.GetRebirthCost(rebirths)

	local curMult = RebirthConfig.GetMoneyMultiplier(rebirths)
	local nextMult = RebirthConfig.GetMoneyMultiplier(rebirths + 1)
	local nextMilestone = RebirthConfig.GetNextMilestone(rebirths)
	local milestoneInfo = RebirthConfig.GetMilestoneInfo(nextMilestone)
	local progressInBlock = rebirths % RebirthConfig.MilestoneInterval
	local interval = RebirthConfig.MilestoneInterval
	local nextIsMilestone = RebirthConfig.IsMilestone(rebirths + 1)

	rebirthBadgeLabel.Text = "Rebirth " .. tostring(rebirths)
	multValueLabel.Text = string.format("x%.1f  ->  x%.1f", curMult, nextMult)

	local tierLabel = if milestoneInfo.IsMajor then " (10x Tier)" else " (5x Tier)"
	milestoneTitleLabel.Text = "NEXT MILESTONE: REBIRTH " .. tostring(nextMilestone) .. tierLabel
	milestoneFill.Size = UDim2.new(math.clamp(progressInBlock / interval, 0, 1), 0, 1, 0)
	milestoneFill.BackgroundColor3 = Color3.fromHex(if nextIsMilestone then "#FFD147" else "#A855F7")

	if nextIsMilestone then
		milestoneProgressText.Text = tostring(progressInBlock) .. " / " .. tostring(interval) .. " • UNLOCKS NEXT REBIRTH!"
	else
		milestoneProgressText.Text = tostring(progressInBlock) .. " / " .. tostring(interval) .. " Rebirths"
	end

	buildingUpgradeLabel.Text = "Building Upgrade: " .. milestoneInfo.BuildingTier.Name
	buildingUpgradeLabel.TextColor3 = Color3.fromHex(milestoneInfo.BuildingTier.AccentHex)
	giftBonusLabel.Text = "Bonus: " .. milestoneInfo.GiftLabel

	if busy then
		actionButton.BackgroundColor3 = Color3.fromHex("#A855F7")
		actionButton.TextColor3 = Color3.fromHex("#FFFFFF")
		actionButton.Text = "Rebirthing..."
		actionStroke.Color = Color3.fromHex("#FFFFFF")
	elseif cash >= cost then
		actionButton.BackgroundColor3 = Color3.fromHex("#22C55E")
		actionButton.TextColor3 = Color3.fromHex("#0F172A")
		actionButton.Text = "REBIRTH • " .. ItemCatalog.FormatNumber(cost) .. " Cash"
		actionStroke.Color = Color3.fromHex("#39FF88")
	else
		actionButton.BackgroundColor3 = Color3.fromHex("#273145")
		actionButton.TextColor3 = Color3.fromHex("#FF5A5F")
		actionButton.Text = "Need " .. ItemCatalog.FormatNumber(cost) .. " Cash (Have " .. ItemCatalog.FormatNumber(cash) .. ")"
		actionStroke.Color = Color3.fromHex("#FF5A5F")
	end
end

function RebirthController.IsOpen(): boolean
	return modalGui ~= nil and modalGui.Enabled
end

function RebirthController.Open()
	if not modalGui then
		return
	end
	modalGui.Enabled = true
	refreshUI()
end

function RebirthController.Close()
	if modalGui then
		modalGui.Enabled = false
	end
end

function RebirthController.Toggle()
	if RebirthController.IsOpen() then
		RebirthController.Close()
	else
		RebirthController.Open()
	end
end

function RebirthController.ApplyState(state: { [string]: any })
	if typeof(state) ~= "table" or state.Ready ~= true then
		return
	end
	currentState = state
	refreshUI()
end

function RebirthController.Init(rebirthCallbacks: RebirthCallbacks)
	callbacks = rebirthCallbacks

	local existing = playerGui:FindFirstChild("AISlopRebirthModal")
	if existing then
		existing:Destroy()
	end

	modalGui = Instance.new("ScreenGui")
	modalGui.Name = "AISlopRebirthModal"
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

	sheet = Instance.new("Frame")
	sheet.Name = "Sheet"
	sheet.AnchorPoint = Vector2.new(0.5, 0.5)
	sheet.Position = UDim2.fromScale(0.5, 0.5)
	sheet.Size = UDim2.fromScale(0.88, 0.78)
	sheet.BackgroundColor3 = Color3.fromHex("#141923")
	sheet.Active = true
	addCorner(sheet, 14)
	addStroke(sheet, "#A855F7", 2)
	sheet.Parent = modalGui

	local sizeCap = Instance.new("UISizeConstraint")
	sizeCap.MinSize = Vector2.new(300, 360)
	sizeCap.MaxSize = Vector2.new(520, 480)
	sizeCap.Parent = sheet

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 14)
	pad.PaddingBottom = UDim.new(0, 14)
	pad.PaddingLeft = UDim.new(0, 14)
	pad.PaddingRight = UDim.new(0, 14)
	pad.Parent = sheet

	-- Header
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 46)
	header.BackgroundTransparency = 1
	header.Parent = sheet

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(0.42, 0, 1, 0)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextColor3 = Color3.fromHex("#C084FC")
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextScaled = true
	title.Text = "REBIRTH"
	addTextConstraint(title, 20, 28)
	title.Parent = header

	local badgeFrame = Instance.new("Frame")
	badgeFrame.Name = "RebirthBadge"
	badgeFrame.AnchorPoint = Vector2.new(1, 0.5)
	badgeFrame.Position = UDim2.new(1, -54, 0.5, 0)
	badgeFrame.Size = UDim2.fromOffset(124, 34)
	badgeFrame.BackgroundColor3 = Color3.fromHex("#1E2636")
	addCorner(badgeFrame, 10)
	addStroke(badgeFrame, "#A855F7", 2)
	badgeFrame.Parent = header

	rebirthBadgeLabel = Instance.new("TextLabel")
	rebirthBadgeLabel.Size = UDim2.new(1, -10, 1, -6)
	rebirthBadgeLabel.Position = UDim2.fromOffset(5, 3)
	rebirthBadgeLabel.BackgroundTransparency = 1
	rebirthBadgeLabel.Font = Enum.Font.GothamBold
	rebirthBadgeLabel.TextColor3 = Color3.fromHex("#C084FC")
	rebirthBadgeLabel.TextScaled = true
	rebirthBadgeLabel.Text = "Rebirth 0"
	addTextConstraint(rebirthBadgeLabel, 12, 17)
	rebirthBadgeLabel.Parent = badgeFrame

	closeButton = Instance.new("TextButton")
	closeButton.Name = "CloseButton"
	closeButton.AnchorPoint = Vector2.new(1, 0.5)
	closeButton.Position = UDim2.new(1, 0, 0.5, 0)
	closeButton.Size = UDim2.fromOffset(44, 44)
	closeButton.BackgroundColor3 = Color3.fromHex("#1E2636")
	closeButton.Font = Enum.Font.GothamBold
	closeButton.TextColor3 = Color3.fromHex("#FF5A5F")
	closeButton.TextScaled = true
	closeButton.Text = "X"
	addCorner(closeButton, 10)
	addStroke(closeButton, "#FF5A5F", 2)
	addTextConstraint(closeButton, 16, 24)
	closeButton.Parent = header

	-- Body
	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.Position = UDim2.fromOffset(0, 54)
	body.Size = UDim2.new(1, 0, 1, -118)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ScrollBarThickness = 4
	body.ScrollBarImageColor3 = Color3.fromHex("#A855F7")
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new(0, 0, 0, 0)
	body.Parent = sheet

	local bodyLayout = Instance.new("UIListLayout")
	bodyLayout.Padding = UDim.new(0, 10)
	bodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bodyLayout.Parent = body

	-- Money Multiplier Card
	local multCard = Instance.new("Frame")
	multCard.Name = "MultiplierCard"
	multCard.LayoutOrder = 1
	multCard.Size = UDim2.new(1, 0, 0, 82)
	multCard.BackgroundColor3 = Color3.fromHex("#1E2636")
	addCorner(multCard, 10)
	addStroke(multCard, "#2B364C", 2)
	multCard.Parent = body

	local multTitle = Instance.new("TextLabel")
	multTitle.Position = UDim2.fromOffset(12, 8)
	multTitle.Size = UDim2.new(1, -24, 0, 18)
	multTitle.BackgroundTransparency = 1
	multTitle.Font = Enum.Font.GothamBold
	multTitle.TextColor3 = Color3.fromHex("#A9B4C7")
	multTitle.TextXAlignment = Enum.TextXAlignment.Left
	multTitle.TextScaled = true
	multTitle.Text = "MONEY MULTIPLIER"
	addTextConstraint(multTitle, 10, 14)
	multTitle.Parent = multCard

	multValueLabel = Instance.new("TextLabel")
	multValueLabel.Name = "MultValueLabel"
	multValueLabel.Position = UDim2.fromOffset(12, 28)
	multValueLabel.Size = UDim2.new(1, -24, 0, 30)
	multValueLabel.BackgroundTransparency = 1
	multValueLabel.Font = Enum.Font.GothamBold
	multValueLabel.TextColor3 = Color3.fromHex("#39FF88")
	multValueLabel.TextXAlignment = Enum.TextXAlignment.Left
	multValueLabel.TextScaled = true
	multValueLabel.Text = "x1.0  ->  x1.5"
	addTextConstraint(multValueLabel, 16, 24)
	multValueLabel.Parent = multCard

	local multSub = Instance.new("TextLabel")
	multSub.Position = UDim2.fromOffset(12, 58)
	multSub.Size = UDim2.new(1, -24, 0, 16)
	multSub.BackgroundTransparency = 1
	multSub.Font = Enum.Font.GothamMedium
	multSub.TextColor3 = Color3.fromHex("#94A3B8")
	multSub.TextXAlignment = Enum.TextXAlignment.Left
	multSub.TextScaled = true
	multSub.Text = "Stacks with Global Trend on every Upload!"
	addTextConstraint(multSub, 10, 13)
	multSub.Parent = multCard

	-- Milestone Card
	local mileCard = Instance.new("Frame")
	mileCard.Name = "MilestoneCard"
	mileCard.LayoutOrder = 2
	mileCard.Size = UDim2.new(1, 0, 0, 142)
	mileCard.BackgroundColor3 = Color3.fromHex("#1E2636")
	addCorner(mileCard, 10)
	addStroke(mileCard, "#A855F7", 1.5)
	mileCard.Parent = body

	milestoneTitleLabel = Instance.new("TextLabel")
	milestoneTitleLabel.Name = "MilestoneTitleLabel"
	milestoneTitleLabel.Position = UDim2.fromOffset(12, 8)
	milestoneTitleLabel.Size = UDim2.new(1, -24, 0, 20)
	milestoneTitleLabel.BackgroundTransparency = 1
	milestoneTitleLabel.Font = Enum.Font.GothamBold
	milestoneTitleLabel.TextColor3 = Color3.fromHex("#FFD147")
	milestoneTitleLabel.TextXAlignment = Enum.TextXAlignment.Left
	milestoneTitleLabel.TextScaled = true
	milestoneTitleLabel.Text = "NEXT MILESTONE: REBIRTH 5"
	addTextConstraint(milestoneTitleLabel, 11, 15)
	milestoneTitleLabel.Parent = mileCard

	local progTrack = Instance.new("Frame")
	progTrack.Name = "ProgressTrack"
	progTrack.Position = UDim2.fromOffset(12, 34)
	progTrack.Size = UDim2.new(1, -24, 0, 22)
	progTrack.BackgroundColor3 = Color3.fromHex("#141923")
	addCorner(progTrack, 6)
	addStroke(progTrack, "#2B364C", 1)
	progTrack.Parent = mileCard

	milestoneFill = Instance.new("Frame")
	milestoneFill.Name = "Fill"
	milestoneFill.Size = UDim2.fromScale(0, 1)
	milestoneFill.BackgroundColor3 = Color3.fromHex("#A855F7")
	milestoneFill.BorderSizePixel = 0
	addCorner(milestoneFill, 6)
	milestoneFill.Parent = progTrack

	milestoneProgressText = Instance.new("TextLabel")
	milestoneProgressText.Name = "ProgressText"
	milestoneProgressText.Size = UDim2.fromScale(1, 1)
	milestoneProgressText.BackgroundTransparency = 1
	milestoneProgressText.ZIndex = 2
	milestoneProgressText.Font = Enum.Font.GothamBold
	milestoneProgressText.TextColor3 = Color3.fromHex("#FFFFFF")
	milestoneProgressText.TextScaled = true
	milestoneProgressText.Text = "0 / 5 Rebirths"
	addTextConstraint(milestoneProgressText, 10, 13)
	milestoneProgressText.Parent = progTrack

	local bldBox = Instance.new("Frame")
	bldBox.Position = UDim2.fromOffset(12, 64)
	bldBox.Size = UDim2.new(1, -24, 0, 30)
	bldBox.BackgroundColor3 = Color3.fromHex("#141923")
	addCorner(bldBox, 7)
	bldBox.Parent = mileCard

	buildingUpgradeLabel = Instance.new("TextLabel")
	buildingUpgradeLabel.Name = "BuildingUpgradeLabel"
	buildingUpgradeLabel.Position = UDim2.fromOffset(8, 2)
	buildingUpgradeLabel.Size = UDim2.new(1, -16, 1, -4)
	buildingUpgradeLabel.BackgroundTransparency = 1
	buildingUpgradeLabel.Font = Enum.Font.GothamBold
	buildingUpgradeLabel.TextColor3 = Color3.fromHex("#39FF88")
	buildingUpgradeLabel.TextXAlignment = Enum.TextXAlignment.Left
	buildingUpgradeLabel.TextScaled = true
	buildingUpgradeLabel.Text = "Building Upgrade: Neon Studio HQ"
	addTextConstraint(buildingUpgradeLabel, 11, 14)
	buildingUpgradeLabel.Parent = bldBox

	local giftBox = Instance.new("Frame")
	giftBox.Position = UDim2.fromOffset(12, 100)
	giftBox.Size = UDim2.new(1, -24, 0, 30)
	giftBox.BackgroundColor3 = Color3.fromHex("#141923")
	addCorner(giftBox, 7)
	giftBox.Parent = mileCard

	giftBonusLabel = Instance.new("TextLabel")
	giftBonusLabel.Name = "GiftBonusLabel"
	giftBonusLabel.Position = UDim2.fromOffset(8, 2)
	giftBonusLabel.Size = UDim2.new(1, -16, 1, -4)
	giftBonusLabel.BackgroundTransparency = 1
	giftBonusLabel.Font = Enum.Font.GothamMedium
	giftBonusLabel.TextColor3 = Color3.fromHex("#FFD147")
	giftBonusLabel.TextXAlignment = Enum.TextXAlignment.Left
	giftBonusLabel.TextScaled = true
	giftBonusLabel.Text = "Bonus: Small Milestone Gift (Coming Soon)"
	addTextConstraint(giftBonusLabel, 10, 14)
	giftBonusLabel.Parent = giftBox

	local resetNotice = Instance.new("TextLabel")
	resetNotice.Name = "ResetNotice"
	resetNotice.LayoutOrder = 3
	resetNotice.Size = UDim2.new(1, 0, 0, 26)
	resetNotice.BackgroundTransparency = 1
	resetNotice.Font = Enum.Font.GothamMedium
	resetNotice.TextColor3 = Color3.fromHex("#94A3B8")
	resetNotice.TextScaled = true
	resetNotice.Text = "Resets Cash & Slop to 0 • Keeps PCs, Servers, Inventory & Workers"
	addTextConstraint(resetNotice, 10, 13)
	resetNotice.Parent = body

	-- Action CTA
	actionButton = Instance.new("TextButton")
	actionButton.Name = "RebirthActionButton"
	actionButton.AnchorPoint = Vector2.new(0, 1)
	actionButton.Position = UDim2.fromScale(0, 1)
	actionButton.Size = UDim2.new(1, 0, 0, 52)
	actionButton.BackgroundColor3 = Color3.fromHex("#22C55E")
	actionButton.AutoButtonColor = false
	actionButton.Font = Enum.Font.GothamBold
	actionButton.TextColor3 = Color3.fromHex("#0F172A")
	actionButton.TextScaled = true
	actionButton.Text = "REBIRTH • 10K Cash"
	addCorner(actionButton, 10)
	actionStroke = addStroke(actionButton, "#39FF88", 2)
	addTextConstraint(actionButton, 13, 20)
	actionButton.Parent = sheet

	scrim.Activated:Connect(RebirthController.Close)
	closeButton.Activated:Connect(RebirthController.Close)

	actionButton.Activated:Connect(function()
		if busy or not callbacks then
			return
		end
		busy = true
		refreshUI()
		callbacks.OnExecuteRebirth()
		busy = false
		refreshUI()
	end)
end

return RebirthController
