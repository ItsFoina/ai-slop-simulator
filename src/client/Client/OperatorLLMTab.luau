--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local LLMConfig = require(Shared:WaitForChild("LLMConfig"))

local OperatorLLMTab = {}

type TierCardRefs = {
	Root: Frame,
	Stroke: UIStroke,
	StatusPill: TextLabel,
	Tier: LLMConfig.LLMTierDef,
}

local rootFrame: Frame? = nil
local activeNameLabel: TextLabel
local activeParamBadge: TextLabel
local activeValueBadge: TextLabel
local activeSpeedBadge: TextLabel
local activeCardStroke: UIStroke
local upgradeButton: TextButton
local upgradeStroke: UIStroke
local tierCards: { TierCardRefs } = {}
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

function OperatorLLMTab.Update(state: { [string]: any }?)
	if not rootFrame then
		return
	end
	local level = LLMConfig.ClampLevel(if state then state.LLMLevel else 1)
	local cash = if state and typeof(state.Cash) == "number" then state.Cash else 0
	local activeTier = LLMConfig.GetTier(level)
	local nextTier = LLMConfig.GetNextTier(level)

	activeNameLabel.Text = activeTier.Name
	activeNameLabel.TextColor3 = Color3.fromHex(activeTier.AccentHex)
	activeParamBadge.Text = activeTier.ParamTag
	activeParamBadge.BackgroundColor3 = Color3.fromHex(activeTier.AccentHex)
	activeCardStroke.Color = Color3.fromHex(activeTier.AccentHex)

	activeValueBadge.Text = string.format("Cash/Slop x%.2f", activeTier.ValueMultiplier)
	activeSpeedBadge.Text = string.format(
		"+%d%% Slop • x%.2f Cap",
		math.floor(activeTier.SlopBonus * 100 + 0.5),
		activeTier.StorageMultiplier
	)

	if not nextTier then
		upgradeButton.BackgroundColor3 = Color3.fromHex("#273145")
		upgradeButton.TextColor3 = Color3.fromHex("#FFD147")
		upgradeButton.Text = "MAX TIER\nUNLOCKED"
		upgradeStroke.Color = Color3.fromHex("#FFD147")
	elseif cash >= nextTier.Cost then
		upgradeButton.BackgroundColor3 = Color3.fromHex(nextTier.AccentHex)
		upgradeButton.TextColor3 = Color3.fromHex("#0F172A")
		upgradeButton.Text = string.format("UPGRADE • %s\n%s", ItemCatalog.FormatNumber(nextTier.Cost), nextTier.Name)
		upgradeStroke.Color = Color3.fromHex("#FFFFFF")
	else
		upgradeButton.BackgroundColor3 = Color3.fromHex("#273145")
		upgradeButton.TextColor3 = Color3.fromHex("#FF5A5F")
		upgradeButton.Text = string.format("NEED %s\n%s", ItemCatalog.FormatNumber(nextTier.Cost), nextTier.Name)
		upgradeStroke.Color = Color3.fromHex("#FF5A5F")
	end

	for _, card in tierCards do
		local t = card.Tier
		if t.Level == level then
			card.Stroke.Color = Color3.fromHex(t.AccentHex)
			card.Stroke.Thickness = 2.2
			card.StatusPill.Text = "ACTIVE"
			card.StatusPill.BackgroundColor3 = Color3.fromHex(t.AccentHex)
			card.StatusPill.TextColor3 = Color3.fromHex("#0F172A")
		elseif t.Level < level then
			card.Stroke.Color = Color3.fromHex("#22C55E")
			card.Stroke.Thickness = 1.4
			card.StatusPill.Text = "OWNED"
			card.StatusPill.BackgroundColor3 = Color3.fromHex("#17472A")
			card.StatusPill.TextColor3 = Color3.fromHex("#39FF88")
		elseif nextTier and t.Level == nextTier.Level then
			card.Stroke.Color = Color3.fromHex(t.AccentHex)
			card.Stroke.Thickness = 1.6
			card.StatusPill.Text = "NEXT • " .. ItemCatalog.FormatNumber(t.Cost)
			card.StatusPill.BackgroundColor3 = Color3.fromHex("#1B3B4B")
			card.StatusPill.TextColor3 = Color3.fromHex(t.AccentHex)
		else
			card.Stroke.Color = Color3.fromHex("#2B364C")
			card.Stroke.Thickness = 1.2
			card.StatusPill.Text = ItemCatalog.FormatNumber(t.Cost) .. " Cash"
			card.StatusPill.BackgroundColor3 = Color3.fromHex("#141923")
			card.StatusPill.TextColor3 = Color3.fromHex("#94A3B8")
		end
	end
end

function OperatorLLMTab.Create(parent: Frame, onUpgrade: () -> { [string]: any })
	table.clear(tierCards)
	rootFrame = parent

	-- Active LLM summary card
	local activeCard = Instance.new("Frame")
	activeCard.Name = "ActiveCard"
	activeCard.Size = UDim2.new(1, 0, 0, 102)
	activeCard.BackgroundColor3 = Color3.fromHex("#1E2636")
	addCorner(activeCard, 10)
	activeCardStroke = addStroke(activeCard, "#38E8FF", 1.8)
	activeCard.Parent = parent

	local activeTag = Instance.new("TextLabel")
	activeTag.Position = UDim2.fromOffset(10, 7)
	activeTag.Size = UDim2.new(1, -220, 0, 16)
	activeTag.BackgroundTransparency = 1
	activeTag.Font = Enum.Font.GothamBold
	activeTag.Text = "ACTIVE COMPANY LLM"
	activeTag.TextColor3 = Color3.fromHex("#94A3B8")
	activeTag.TextXAlignment = Enum.TextXAlignment.Left
	activeTag.TextScaled = true
	addTextConstraint(activeTag, 9, 12)
	activeTag.Parent = activeCard

	activeParamBadge = Instance.new("TextLabel")
	activeParamBadge.Name = "ParamBadge"
	activeParamBadge.AnchorPoint = Vector2.new(1, 0)
	activeParamBadge.Position = UDim2.new(1, -158, 0, 7)
	activeParamBadge.Size = UDim2.fromOffset(54, 18)
	activeParamBadge.BackgroundColor3 = Color3.fromHex("#94A3B8")
	activeParamBadge.Font = Enum.Font.GothamBlack
	activeParamBadge.Text = "0.5B"
	activeParamBadge.TextColor3 = Color3.fromHex("#0F172A")
	activeParamBadge.TextScaled = true
	addCorner(activeParamBadge, 5)
	addTextConstraint(activeParamBadge, 9, 12)
	activeParamBadge.Parent = activeCard

	activeNameLabel = Instance.new("TextLabel")
	activeNameLabel.Name = "ModelNameLabel"
	activeNameLabel.Position = UDim2.fromOffset(10, 26)
	activeNameLabel.Size = UDim2.new(1, -168, 0, 28)
	activeNameLabel.BackgroundTransparency = 1
	activeNameLabel.Font = Enum.Font.GothamBlack
	activeNameLabel.Text = "SlopGPT-0.5"
	activeNameLabel.TextColor3 = Color3.fromHex("#FFFFFF")
	activeNameLabel.TextXAlignment = Enum.TextXAlignment.Left
	activeNameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	activeNameLabel.TextScaled = true
	addTextConstraint(activeNameLabel, 13, 20)
	activeNameLabel.Parent = activeCard

	local bonusRow = Instance.new("Frame")
	bonusRow.Position = UDim2.fromOffset(10, 58)
	bonusRow.Size = UDim2.new(1, -168, 0, 32)
	bonusRow.BackgroundTransparency = 1
	bonusRow.Parent = activeCard

	activeValueBadge = Instance.new("TextLabel")
	activeValueBadge.Name = "ValueBadge"
	activeValueBadge.Size = UDim2.new(0.52, -3, 1, 0)
	activeValueBadge.BackgroundColor3 = Color3.fromHex("#141923")
	activeValueBadge.Font = Enum.Font.GothamBold
	activeValueBadge.Text = "Cash/Slop x1.00"
	activeValueBadge.TextColor3 = Color3.fromHex("#FFD147")
	activeValueBadge.TextScaled = true
	addCorner(activeValueBadge, 6)
	addTextConstraint(activeValueBadge, 9, 13)
	activeValueBadge.Parent = bonusRow

	activeSpeedBadge = Instance.new("TextLabel")
	activeSpeedBadge.Name = "SpeedBadge"
	activeSpeedBadge.Position = UDim2.new(0.52, 3, 0, 0)
	activeSpeedBadge.Size = UDim2.new(0.48, -3, 1, 0)
	activeSpeedBadge.BackgroundColor3 = Color3.fromHex("#141923")
	activeSpeedBadge.Font = Enum.Font.GothamBold
	activeSpeedBadge.Text = "+0% Slop • x1.00 Cap"
	activeSpeedBadge.TextColor3 = Color3.fromHex("#39FF88")
	activeSpeedBadge.TextScaled = true
	addCorner(activeSpeedBadge, 6)
	addTextConstraint(activeSpeedBadge, 9, 13)
	activeSpeedBadge.Parent = bonusRow

	upgradeButton = Instance.new("TextButton")
	upgradeButton.Name = "UpgradeButton"
	upgradeButton.AnchorPoint = Vector2.new(1, 0.5)
	upgradeButton.Position = UDim2.new(1, -8, 0.5, 0)
	upgradeButton.Size = UDim2.fromOffset(142, 82)
	upgradeButton.BackgroundColor3 = Color3.fromHex("#38E8FF")
	upgradeButton.AutoButtonColor = false
	upgradeButton.Font = Enum.Font.GothamBlack
	upgradeButton.Text = "UPGRADE"
	upgradeButton.TextColor3 = Color3.fromHex("#0F172A")
	upgradeButton.TextWrapped = true
	upgradeButton.TextScaled = true
	addCorner(upgradeButton, 9)
	upgradeStroke = addStroke(upgradeButton, "#FFFFFF", 1.5)
	addTextConstraint(upgradeButton, 10, 14)
	upgradeButton.Parent = activeCard

	upgradeButton.Activated:Connect(function()
		if busy then
			return
		end
		busy = true
		onUpgrade()
		busy = false
	end)

	-- Scrollable tier ladder
	local modelsScroll = Instance.new("ScrollingFrame")
	modelsScroll.Name = "ModelsScroll"
	modelsScroll.Position = UDim2.fromOffset(0, 108)
	modelsScroll.Size = UDim2.new(1, 0, 1, -108)
	modelsScroll.BackgroundTransparency = 1
	modelsScroll.BorderSizePixel = 0
	modelsScroll.ScrollBarThickness = 5
	modelsScroll.ScrollBarImageColor3 = Color3.fromHex("#FF4FD8")
	modelsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	modelsScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	modelsScroll.Parent = parent

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 7)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = modelsScroll

	local listPad = Instance.new("UIPadding")
	listPad.PaddingTop = UDim.new(0, 2)
	listPad.PaddingBottom = UDim.new(0, 4)
	listPad.PaddingLeft = UDim.new(0, 2)
	listPad.PaddingRight = UDim.new(0, 2)
	listPad.Parent = modelsScroll

	for _, tier in LLMConfig.GetAllTiers() do
		local card = Instance.new("Frame")
		card.Name = "LLMCard_" .. tostring(tier.Level)
		card.LayoutOrder = tier.Level
		card.Size = UDim2.new(1, 0, 0, 68)
		card.BackgroundColor3 = Color3.fromHex("#1E2636")
		addCorner(card, 9)
		local cardStroke = addStroke(card, "#2B364C", 1.2)
		card.Parent = modelsScroll

		local paramPill = Instance.new("TextLabel")
		paramPill.Position = UDim2.fromOffset(8, 8)
		paramPill.Size = UDim2.fromOffset(52, 22)
		paramPill.BackgroundColor3 = Color3.fromHex(tier.AccentHex)
		paramPill.Font = Enum.Font.GothamBlack
		paramPill.Text = tier.ParamTag
		paramPill.TextColor3 = Color3.fromHex("#0F172A")
		paramPill.TextScaled = true
		addCorner(paramPill, 6)
		addTextConstraint(paramPill, 9, 12)
		paramPill.Parent = card

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.fromOffset(66, 7)
		nameLbl.Size = UDim2.new(1, -182, 0, 22)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.Text = tier.Name
		nameLbl.TextColor3 = Color3.fromHex("#FFFFFF")
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.TextScaled = true
		addTextConstraint(nameLbl, 11, 16)
		nameLbl.Parent = card

		local statusPill = Instance.new("TextLabel")
		statusPill.Name = "StatusPill"
		statusPill.AnchorPoint = Vector2.new(1, 0)
		statusPill.Position = UDim2.new(1, -8, 0, 7)
		statusPill.Size = UDim2.fromOffset(102, 22)
		statusPill.BackgroundColor3 = Color3.fromHex("#141923")
		statusPill.Font = Enum.Font.GothamBold
		statusPill.Text = "LOCKED"
		statusPill.TextColor3 = Color3.fromHex("#94A3B8")
		statusPill.TextScaled = true
		addCorner(statusPill, 6)
		addTextConstraint(statusPill, 9, 12)
		statusPill.Parent = card

		local statsLbl = Instance.new("TextLabel")
		statsLbl.Position = UDim2.fromOffset(8, 34)
		statsLbl.Size = UDim2.new(1, -16, 0, 14)
		statsLbl.BackgroundTransparency = 1
		statsLbl.Font = Enum.Font.GothamBold
		statsLbl.Text = string.format(
			"Cash x%.2f  •  +%d%% Slop  •  Cap x%.2f",
			tier.ValueMultiplier,
			math.floor(tier.SlopBonus * 100 + 0.5),
			tier.StorageMultiplier
		)
		statsLbl.TextColor3 = Color3.fromHex(tier.AccentHex)
		statsLbl.TextXAlignment = Enum.TextXAlignment.Left
		statsLbl.TextScaled = true
		addTextConstraint(statsLbl, 9, 12)
		statsLbl.Parent = card

		local descLbl = Instance.new("TextLabel")
		descLbl.Position = UDim2.fromOffset(8, 49)
		descLbl.Size = UDim2.new(1, -16, 0, 14)
		descLbl.BackgroundTransparency = 1
		descLbl.Font = Enum.Font.Gotham
		descLbl.Text = tier.Description
		descLbl.TextColor3 = Color3.fromHex("#94A3B8")
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextTruncate = Enum.TextTruncate.AtEnd
		descLbl.TextScaled = true
		addTextConstraint(descLbl, 8, 11)
		descLbl.Parent = card

		table.insert(tierCards, {
			Root = card,
			Stroke = cardStroke,
			StatusPill = statusPill,
			Tier = tier,
		})
	end
end

return OperatorLLMTab
