--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local PotionConfig = require(Shared:WaitForChild("PotionConfig"))

local PotionShopController = {}

export type FilterKey = "All" | PotionConfig.BoostType

export type PotionShopCallbacks = {
	OnBuyPotion: (potionId: string) -> { [string]: any },
}

type CardRef = {
	Def: PotionConfig.PotionDef,
	OwnedLabel: TextLabel,
	BuyButton: TextButton,
	BuyStroke: UIStroke,
}

type FilterButtonRef = {
	Key: FilterKey,
	Button: TextButton,
	Stroke: UIStroke,
	AccentHex: string,
}

local FILTERS: { { Key: FilterKey, Label: string, AccentHex: string } } = {
	{ Key = "All", Label = "All", AccentHex = "#FF4FD8" },
	{ Key = "Cash", Label = "Cash", AccentHex = "#39FF88" },
	{ Key = "Slop", Label = "Slop", AccentHex = "#38E8FF" },
	{ Key = "SpeedMaker", Label = "Speed", AccentHex = "#FFD147" },
	{ Key = "Luck", Label = "Luck", AccentHex = "#FF4FD8" },
}

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local modalGui: ScreenGui
local sheet: Frame
local cashBadgeLabel: TextLabel
local itemsScroll: ScrollingFrame
local gridLayout: UIGridLayout

local filterButtons: { [FilterKey]: FilterButtonRef } = {}
local cardRefs: { [string]: CardRef } = {}

local callbacks: PotionShopCallbacks? = nil
local currentState: { [string]: any }? = nil
local activeFilter: FilterKey = "All"
local actionInFlight = false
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

local function updateResponsiveLayout()
	if not sheet or not gridLayout then
		return
	end
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local isNarrow = vp.X < 600
	local cols = if isNarrow then 2 else 3

	if isNarrow or vp.Y < 500 then
		sheet.Size = UDim2.fromScale(0.94, 0.84)
	else
		sheet.Size = UDim2.fromOffset(680, 456)
	end

	local paddingAdjust = math.ceil((10 * (cols - 1)) / cols)
	gridLayout.CellSize = UDim2.new(1 / cols, -paddingAdjust, 0, 168)
end

local function refreshCardsState()
	if not modalGui or not modalGui.Enabled then
		return
	end

	local cash = if currentState and typeof(currentState.Cash) == "number" then currentState.Cash else 0
	if cashBadgeLabel then
		cashBadgeLabel.Text = ItemCatalog.FormatNumber(cash) .. " Cash"
	end

	local potInv = if currentState and typeof(currentState.PotionInventory) == "table"
		then currentState.PotionInventory
		else {}

	for potId, ref in cardRefs do
		local owned = if typeof(potInv[potId]) == "number" then math.floor(potInv[potId]) else 0
		ref.OwnedLabel.Text = "In Bag: x" .. tostring(owned)
		local canAfford = cash >= ref.Def.Price
		ref.BuyButton.Text = "BUY $" .. ItemCatalog.FormatNumber(ref.Def.Price)
		if canAfford then
			ref.BuyButton.BackgroundColor3 = Color3.fromHex(ref.Def.AccentHex)
			ref.BuyButton.TextColor3 = Color3.fromHex("#0F172A")
			ref.BuyStroke.Color = Color3.fromHex("#FFFFFF")
		else
			ref.BuyButton.BackgroundColor3 = Color3.fromHex("#141923")
			ref.BuyButton.TextColor3 = Color3.fromHex("#94A3B8")
			ref.BuyStroke.Color = Color3.fromHex("#334155")
		end
	end
end

local function refreshFilterButtons()
	for _, info in FILTERS do
		local ref = filterButtons[info.Key]
		if ref then
			local selected = (activeFilter == info.Key)
			ref.Button.BackgroundColor3 = if selected then Color3.fromHex("#1F2A3E") else Color3.fromHex("#171F2E")
			ref.Button.TextColor3 = if selected then Color3.fromHex(ref.AccentHex) else Color3.fromHex("#CBD5E1")
			ref.Stroke.Color = if selected then Color3.fromHex(ref.AccentHex) else Color3.fromHex("#2B364C")
		end
	end
end

local function rebuildCards(resetScroll: boolean?)
	if not modalGui or not modalGui.Enabled then
		return
	end
	refreshFilterButtons()
	if resetScroll then
		itemsScroll.CanvasPosition = Vector2.zero
	end

	for _, ch in itemsScroll:GetChildren() do
		if ch:IsA("Frame") then
			ch:Destroy()
		end
	end
	table.clear(cardRefs)

	local list = if activeFilter == "All"
		then PotionConfig.GetAll()
		else PotionConfig.GetByBoostType(activeFilter :: PotionConfig.BoostType)

	for idx, def in list do
		local card = Instance.new("Frame")
		card.Name = "Card_" .. def.Id
		card.LayoutOrder = idx
		card.BackgroundColor3 = Color3.fromHex("#1E2636")
		addCorner(card, 12)
		addStroke(card, def.AccentHex, 1.5)

		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, 8)
		pad.PaddingBottom = UDim.new(0, 8)
		pad.PaddingLeft = UDim.new(0, 8)
		pad.PaddingRight = UDim.new(0, 8)
		pad.Parent = card

		local icon = Instance.new("TextLabel")
		icon.Name = "IconBadge"
		icon.Size = UDim2.fromOffset(42, 34)
		icon.BackgroundColor3 = Color3.fromHex("#141923")
		icon.Font = Enum.Font.GothamBlack
		icon.Text = def.IconText
		icon.TextColor3 = Color3.fromHex(def.AccentHex)
		icon.TextScaled = true
		addCorner(icon, 8)
		addStroke(icon, def.AccentHex, 1.4)
		addTextConstraint(icon, 10, 14)
		icon.Parent = card

		local ownedLbl = Instance.new("TextLabel")
		ownedLbl.Name = "OwnedLabel"
		ownedLbl.AnchorPoint = Vector2.new(1, 0)
		ownedLbl.Position = UDim2.new(1, 0, 0, 2)
		ownedLbl.Size = UDim2.new(1, -50, 0, 24)
		ownedLbl.BackgroundColor3 = Color3.fromHex("#141923")
		ownedLbl.Font = Enum.Font.GothamBold
		ownedLbl.Text = "In Bag: x0"
		ownedLbl.TextColor3 = Color3.fromHex("#CBD5E1")
		ownedLbl.TextScaled = true
		addCorner(ownedLbl, 7)
		addTextConstraint(ownedLbl, 9, 12)
		ownedLbl.Parent = card

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Name = "TitleLabel"
		titleLbl.Position = UDim2.fromOffset(0, 40)
		titleLbl.Size = UDim2.new(1, 0, 0, 22)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = Enum.Font.GothamBold
		titleLbl.Text = def.Name
		titleLbl.TextColor3 = Color3.fromHex("#FFFFFF")
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
		titleLbl.TextScaled = true
		addTextConstraint(titleLbl, 11, 16)
		titleLbl.Parent = card

		local statLbl = Instance.new("TextLabel")
		statLbl.Name = "StatLabel"
		statLbl.Position = UDim2.fromOffset(0, 66)
		statLbl.Size = UDim2.new(1, 0, 0, 22)
		statLbl.BackgroundColor3 = Color3.fromHex("#141923")
		statLbl.Font = Enum.Font.GothamBold
		statLbl.Text = def.StatLabel .. " • " .. PotionConfig.FormatDuration(def.DurationSeconds)
		statLbl.TextColor3 = Color3.fromHex(def.AccentHex)
		statLbl.TextTruncate = Enum.TextTruncate.AtEnd
		statLbl.TextScaled = true
		addCorner(statLbl, 6)
		addTextConstraint(statLbl, 9, 12)
		statLbl.Parent = card

		local descLbl = Instance.new("TextLabel")
		descLbl.Name = "DescLabel"
		descLbl.Position = UDim2.fromOffset(0, 91)
		descLbl.Size = UDim2.new(1, 0, 0, 22)
		descLbl.BackgroundTransparency = 1
		descLbl.Font = Enum.Font.Gotham
		descLbl.Text = def.Description
		descLbl.TextColor3 = Color3.fromHex("#94A3B8")
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextTruncate = Enum.TextTruncate.AtEnd
		descLbl.TextScaled = true
		addTextConstraint(descLbl, 8, 11)
		descLbl.Parent = card

		local buyBtn = Instance.new("TextButton")
		buyBtn.Name = "BuyButton"
		buyBtn.AnchorPoint = Vector2.new(0, 1)
		buyBtn.Position = UDim2.new(0, 0, 1, 0)
		buyBtn.Size = UDim2.new(1, 0, 0, 34)
		buyBtn.BackgroundColor3 = Color3.fromHex(def.AccentHex)
		buyBtn.AutoButtonColor = false
		buyBtn.Font = Enum.Font.GothamBlack
		buyBtn.Text = "BUY $" .. ItemCatalog.FormatNumber(def.Price)
		buyBtn.TextColor3 = Color3.fromHex("#0F172A")
		buyBtn.TextScaled = true
		addCorner(buyBtn, 8)
		local buyStroke = addStroke(buyBtn, "#FFFFFF", 1.2)
		addTextConstraint(buyBtn, 11, 15)
		buyBtn.Parent = card

		cardRefs[def.Id] = {
			Def = def,
			OwnedLabel = ownedLbl,
			BuyButton = buyBtn,
			BuyStroke = buyStroke,
		}

		buyBtn.Activated:Connect(function()
			if actionInFlight or not callbacks then
				return
			end
			actionInFlight = true
			callbacks.OnBuyPotion(def.Id)
			actionInFlight = false
			refreshCardsState()
		end)

		card.Parent = itemsScroll
	end

	refreshCardsState()
end

local function buildUI()
	local old = playerGui:FindFirstChild("AISlopPotionShopModal")
	if old then
		old:Destroy()
	end

	modalGui = Instance.new("ScreenGui")
	modalGui.Name = "AISlopPotionShopModal"
	modalGui.ResetOnSpawn = false
	modalGui.IgnoreGuiInset = false
	modalGui.DisplayOrder = 22
	modalGui.Enabled = false
	modalGui.Parent = playerGui

	local backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.fromHex("#070B12")
	backdrop.BackgroundTransparency = 0.45
	backdrop.BorderSizePixel = 0
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Parent = modalGui
	backdrop.Activated:Connect(function()
		PotionShopController.Close()
	end)

	sheet = Instance.new("Frame")
	sheet.Name = "Sheet"
	sheet.AnchorPoint = Vector2.new(0.5, 0.5)
	sheet.Position = UDim2.fromScale(0.5, 0.5)
	sheet.Size = UDim2.fromOffset(680, 456)
	sheet.BackgroundColor3 = Color3.fromHex("#111722")
	addCorner(sheet, 16)
	addStroke(sheet, "#FF4FD8", 2)
	sheet.Parent = modalGui

	local sheetPad = Instance.new("UIPadding")
	sheetPad.PaddingTop = UDim.new(0, 12)
	sheetPad.PaddingBottom = UDim.new(0, 12)
	sheetPad.PaddingLeft = UDim.new(0, 14)
	sheetPad.PaddingRight = UDim.new(0, 14)
	sheetPad.Parent = sheet

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 40)
	header.BackgroundTransparency = 1
	header.Parent = sheet

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(0.46, 0, 1, 0)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.Text = "POTION LAB"
	title.TextColor3 = Color3.fromHex("#FFFFFF")
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextScaled = true
	addTextConstraint(title, 16, 24)
	title.Parent = header

	local cashFrame = Instance.new("Frame")
	cashFrame.Name = "CashBadge"
	cashFrame.AnchorPoint = Vector2.new(1, 0.5)
	cashFrame.Position = UDim2.new(1, -48, 0.5, 0)
	cashFrame.Size = UDim2.fromOffset(172, 32)
	cashFrame.BackgroundColor3 = Color3.fromHex("#1A2232")
	addCorner(cashFrame, 9)
	addStroke(cashFrame, "#39FF88", 1.5)
	cashFrame.Parent = header

	cashBadgeLabel = Instance.new("TextLabel")
	cashBadgeLabel.Name = "CashBadgeLabel"
	cashBadgeLabel.Size = UDim2.new(1, -12, 1, -4)
	cashBadgeLabel.Position = UDim2.fromOffset(6, 2)
	cashBadgeLabel.BackgroundTransparency = 1
	cashBadgeLabel.Font = Enum.Font.GothamBold
	cashBadgeLabel.Text = "0 Cash"
	cashBadgeLabel.TextColor3 = Color3.fromHex("#39FF88")
	cashBadgeLabel.TextScaled = true
	addTextConstraint(cashBadgeLabel, 11, 16)
	cashBadgeLabel.Parent = cashFrame

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseButton"
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.new(1, 0, 0.5, 0)
	closeBtn.Size = UDim2.fromOffset(38, 34)
	closeBtn.BackgroundColor3 = Color3.fromHex("#252F44")
	closeBtn.Font = Enum.Font.GothamBlack
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.fromHex("#FFFFFF")
	closeBtn.TextScaled = true
	addCorner(closeBtn, 9)
	addTextConstraint(closeBtn, 14, 18)
	closeBtn.Parent = header
	closeBtn.Activated:Connect(function()
		PotionShopController.Close()
	end)

	local filterBar = Instance.new("Frame")
	filterBar.Name = "FilterBar"
	filterBar.Position = UDim2.fromOffset(0, 48)
	filterBar.Size = UDim2.new(1, 0, 0, 36)
	filterBar.BackgroundTransparency = 1
	filterBar.Parent = sheet

	local filterLayout = Instance.new("UIListLayout")
	filterLayout.FillDirection = Enum.FillDirection.Horizontal
	filterLayout.Padding = UDim.new(0, 8)
	filterLayout.SortOrder = Enum.SortOrder.LayoutOrder
	filterLayout.Parent = filterBar

	table.clear(filterButtons)
	for i, info in FILTERS do
		local btn = Instance.new("TextButton")
		btn.Name = "Filter_" .. info.Key
		btn.LayoutOrder = i
		btn.Size = UDim2.new(0.2, -7, 1, 0)
		btn.BackgroundColor3 = Color3.fromHex("#171F2E")
		btn.AutoButtonColor = false
		btn.Font = Enum.Font.GothamBold
		btn.Text = info.Label
		btn.TextColor3 = Color3.fromHex("#CBD5E1")
		btn.TextScaled = true
		addCorner(btn, 8)
		local stroke = addStroke(btn, "#2B364C", 1.5)
		addTextConstraint(btn, 10, 14)
		btn.Parent = filterBar

		filterButtons[info.Key] = {
			Key = info.Key,
			Button = btn,
			Stroke = stroke,
			AccentHex = info.AccentHex,
		}

		btn.Activated:Connect(function()
			activeFilter = info.Key
			rebuildCards(true)
		end)
	end

	itemsScroll = Instance.new("ScrollingFrame")
	itemsScroll.Name = "ItemsScroll"
	itemsScroll.Position = UDim2.fromOffset(0, 94)
	itemsScroll.Size = UDim2.new(1, 0, 1, -94)
	itemsScroll.BackgroundTransparency = 1
	itemsScroll.BorderSizePixel = 0
	itemsScroll.ScrollBarThickness = 6
	itemsScroll.ScrollBarImageColor3 = Color3.fromHex("#FF4FD8")
	itemsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	itemsScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	itemsScroll.Parent = sheet

	gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.new(1 / 3, -7, 0, 168)
	gridLayout.CellPadding = UDim2.fromOffset(10, 10)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = itemsScroll
end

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

function PotionShopController.Init(shopCallbacks: PotionShopCallbacks)
	callbacks = shopCallbacks
	buildUI()
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindViewport)
	bindViewport()
end

function PotionShopController.ApplyState(state: { [string]: any })
	if typeof(state) ~= "table" or state.Ready ~= true then
		return
	end
	currentState = state
	refreshCardsState()
end

function PotionShopController.Open()
	if not modalGui then
		return
	end
	updateResponsiveLayout()
	modalGui.Enabled = true
	rebuildCards(true)
end

function PotionShopController.Close()
	if modalGui then
		modalGui.Enabled = false
	end
end

function PotionShopController.IsOpen(): boolean
	return modalGui ~= nil and modalGui.Enabled
end

return PotionShopController
