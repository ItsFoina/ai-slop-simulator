--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ItemCatalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ItemCatalog"))

local ShopController = {}

export type ShopCallbacks = {
	OnBuyItem: (itemId: string) -> { [string]: any },
	OnPlaceNow: (itemId: string) -> (),
}

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local modalGui: ScreenGui
local sheet: Frame
local cashBadgeLabel: TextLabel
local closeButton: TextButton
local itemsScroll: ScrollingFrame
local gridLayout: UIGridLayout
local tabButtons: { [string]: TextButton } = {}
local tabStrokes: { [string]: UIStroke } = {}

type CardRefs = {
	Root: Frame,
	BuyButton: TextButton,
	BuyStroke: UIStroke,
	OwnedLabel: TextLabel,
	ItemDef: ItemCatalog.ItemDefinition,
	Pending: boolean,
	PlaceNowUntil: number,
}

local cardRefsById: { [string]: CardRefs } = {}
local activeCategory = "PCs"
local currentState: { [string]: any }? = nil
local callbacks: ShopCallbacks? = nil
local anyPurchaseInFlight = false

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
	local viewport = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local cols = 3
	if viewport.X < 600 then
		cols = 2
		sheet.Size = UDim2.fromScale(0.94, 0.76)
	elseif viewport.Y < 520 then
		cols = 3
		sheet.Size = UDim2.fromScale(0.86, 0.86)
	else
		cols = 3
		sheet.Size = UDim2.fromScale(0.82, 0.78)
	end

	local paddingAdjust = math.ceil((10 * (cols - 1)) / cols)
	gridLayout.CellSize = UDim2.new(1 / cols, -paddingAdjust, 0, 178)
end

local function refreshCardVisual(refs: CardRefs)
	local cash = if currentState then (currentState.Cash or 0) else 0
	local inv = if currentState and typeof(currentState.Inventory) == "table" then currentState.Inventory else {}
	local owned = inv[refs.ItemDef.Id] or 0

	refs.OwnedLabel.Visible = owned > 0
	refs.OwnedLabel.Text = "Owned: " .. tostring(owned)

	local now = os.clock()
	if refs.Pending then
		refs.BuyButton.BackgroundColor3 = Color3.fromHex("#FFD147")
		refs.BuyButton.TextColor3 = Color3.fromHex("#0F172A")
		refs.BuyButton.Text = "..."
		refs.BuyStroke.Color = Color3.fromHex("#FFFFFF")
	elseif now < refs.PlaceNowUntil then
		refs.BuyButton.BackgroundColor3 = Color3.fromHex("#22C55E")
		refs.BuyButton.TextColor3 = Color3.fromHex("#0F172A")
		refs.BuyButton.Text = if ItemCatalog.IsWorker(refs.ItemDef.Id) then "Assign Now" else "Place Now"
		refs.BuyStroke.Color = Color3.fromHex("#FFFFFF")
	elseif cash >= refs.ItemDef.Price then
		refs.BuyButton.BackgroundColor3 = Color3.fromHex("#FFD147")
		refs.BuyButton.TextColor3 = Color3.fromHex("#0F172A")
		refs.BuyButton.Text = ItemCatalog.FormatNumber(refs.ItemDef.Price) .. " Cash"
		refs.BuyStroke.Color = Color3.fromHex("#2B364C")
	else
		refs.BuyButton.BackgroundColor3 = Color3.fromHex("#273145")
		refs.BuyButton.TextColor3 = Color3.fromHex("#FF5A5F")
		refs.BuyButton.Text = ItemCatalog.FormatNumber(refs.ItemDef.Price) .. " Cash"
		refs.BuyStroke.Color = Color3.fromHex("#FF5A5F")
	end
end

local function refreshAllCards()
	for _, refs in cardRefsById do
		refreshCardVisual(refs)
	end
	if cashBadgeLabel then
		local cash = if currentState then (currentState.Cash or 0) else 0
		cashBadgeLabel.Text = ItemCatalog.FormatNumber(cash) .. " Cash"
	end
end

local function shakeButton(btn: TextButton)
	local orig = UDim2.new(0, 0, 1, -48)
	task.spawn(function()
		for _, offset in { -6, 6, -4, 4, 0 } do
			if not btn.Parent then
				return
			end
			btn.Position = UDim2.new(0, offset, 1, -48)
			task.wait(0.04)
		end
		if btn.Parent then
			btn.Position = orig
		end
	end)
end

local function renderCategory(category: string)
	activeCategory = category
	for catName, btn in tabButtons do
		local isSelected = (catName == category)
		btn.BackgroundColor3 = if isSelected then Color3.fromHex("#273145") else Color3.fromHex("#1E2636")
		btn.TextColor3 = if isSelected then Color3.fromHex("#FFFFFF") else Color3.fromHex("#A9B4C7")
		if tabStrokes[catName] then
			tabStrokes[catName].Color = if isSelected then Color3.fromHex("#38E8FF") else Color3.fromHex("#2B364C")
		end
	end

	for _, child in itemsScroll:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	table.clear(cardRefsById)

	local defs = ItemCatalog.GetByCategory(category)
	for _, def in defs do
		local card = Instance.new("Frame")
		card.Name = "Card_" .. def.Id
		card.BackgroundColor3 = Color3.fromHex("#1E2636")
		addCorner(card, 12)
		addStroke(card, "#2B364C", 2)
		card.Parent = itemsScroll

		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, 10)
		pad.PaddingBottom = UDim.new(0, 10)
		pad.PaddingLeft = UDim.new(0, 10)
		pad.PaddingRight = UDim.new(0, 10)
		pad.Parent = card

		local icon = Instance.new("TextLabel")
		icon.Name = "Icon"
		icon.Size = UDim2.fromOffset(44, 44)
		icon.BackgroundColor3 = Color3.fromHex(def.AccentHex)
		icon.Font = Enum.Font.GothamBold
		icon.Text = def.IconText
		icon.TextColor3 = Color3.fromHex("#0F172A")
		icon.TextScaled = true
		addCorner(icon, 10)
		addTextConstraint(icon, 12, 18)
		icon.Parent = card

		local ownedLbl = Instance.new("TextLabel")
		ownedLbl.Name = "OwnedLabel"
		ownedLbl.AnchorPoint = Vector2.new(1, 0)
		ownedLbl.Position = UDim2.new(1, 0, 0, 2)
		ownedLbl.Size = UDim2.fromOffset(76, 22)
		ownedLbl.BackgroundColor3 = Color3.fromHex("#141923")
		ownedLbl.Font = Enum.Font.GothamBold
		ownedLbl.TextColor3 = Color3.fromHex("#39FF88")
		ownedLbl.TextScaled = true
		ownedLbl.Visible = false
		addCorner(ownedLbl, 6)
		addStroke(ownedLbl, "#39FF88", 1)
		addTextConstraint(ownedLbl, 10, 14)
		ownedLbl.Parent = card

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Name = "NameLabel"
		nameLbl.Position = UDim2.fromOffset(0, 50)
		nameLbl.Size = UDim2.new(1, 0, 0, 24)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.TextColor3 = Color3.fromHex("#FFFFFF")
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextScaled = true
		nameLbl.Text = def.Name
		addTextConstraint(nameLbl, 13, 20)
		nameLbl.Parent = card

		local statPill = Instance.new("TextLabel")
		statPill.Name = "StatPill"
		statPill.Position = UDim2.fromOffset(0, 78)
		statPill.Size = UDim2.new(1, 0, 0, 24)
		statPill.BackgroundColor3 = Color3.fromHex("#141923")
		statPill.Font = Enum.Font.GothamMedium
		statPill.TextColor3 = Color3.fromHex(def.AccentHex)
		statPill.TextScaled = true
		statPill.Text = def.StatLabel
		addCorner(statPill, 6)
		addTextConstraint(statPill, 11, 16)
		statPill.Parent = card

		local buyBtn = Instance.new("TextButton")
		buyBtn.Name = "BuyButton"
		buyBtn.Position = UDim2.new(0, 0, 1, -48)
		buyBtn.Size = UDim2.new(1, 0, 0, 48)
		buyBtn.AutoButtonColor = false
		buyBtn.Font = Enum.Font.GothamBold
		buyBtn.TextScaled = true
		addCorner(buyBtn, 10)
		local buyStroke = addStroke(buyBtn, "#2B364C", 2)
		addTextConstraint(buyBtn, 13, 20)
		buyBtn.Parent = card

		local refs: CardRefs = {
			Root = card,
			BuyButton = buyBtn,
			BuyStroke = buyStroke,
			OwnedLabel = ownedLbl,
			ItemDef = def,
			Pending = false,
			PlaceNowUntil = 0,
		}
		cardRefsById[def.Id] = refs
		refreshCardVisual(refs)

		buyBtn.Activated:Connect(function()
			if not callbacks then
				return
			end
			if os.clock() < refs.PlaceNowUntil then
				callbacks.OnPlaceNow(def.Id)
				return
			end
			if anyPurchaseInFlight or refs.Pending then
				return
			end

			anyPurchaseInFlight = true
			refs.Pending = true
			refreshCardVisual(refs)

			local res = callbacks.OnBuyItem(def.Id)

			refs.Pending = false
			anyPurchaseInFlight = false

			if res and res.Success then
				refs.PlaceNowUntil = os.clock() + 1.8
				refreshAllCards()
				task.delay(1.85, function()
					if cardRefsById[def.Id] == refs then
						refreshCardVisual(refs)
					end
				end)
			else
				refreshCardVisual(refs)
				shakeButton(buyBtn)
			end
		end)
	end
end

function ShopController.IsOpen(): boolean
	return modalGui ~= nil and modalGui.Enabled
end

function ShopController.Open()
	if not modalGui then
		return
	end
	updateResponsiveLayout()
	refreshAllCards()
	modalGui.Enabled = true
end

function ShopController.Close()
	if not modalGui then
		return
	end
	modalGui.Enabled = false
end

function ShopController.Toggle()
	if ShopController.IsOpen() then
		ShopController.Close()
	else
		ShopController.Open()
	end
end

function ShopController.ApplyState(state: { [string]: any })
	if not state or state.Ready ~= true then
		return
	end
	currentState = state
	refreshAllCards()
end

function ShopController.Init(shopCallbacks: ShopCallbacks)
	callbacks = shopCallbacks

	local existing = playerGui:FindFirstChild("AISlopShopModal")
	if existing then
		existing:Destroy()
	end

	modalGui = Instance.new("ScreenGui")
	modalGui.Name = "AISlopShopModal"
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
	sheet.Size = UDim2.fromScale(0.84, 0.78)
	sheet.BackgroundColor3 = Color3.fromHex("#141923")
	sheet.Active = true
	addCorner(sheet, 12)
	addStroke(sheet, "#2B364C", 2)
	sheet.Parent = modalGui

	local sizeCap = Instance.new("UISizeConstraint")
	sizeCap.MinSize = Vector2.new(280, 320)
	sizeCap.MaxSize = Vector2.new(760, 560)
	sizeCap.Parent = sheet

	local sheetPad = Instance.new("UIPadding")
	sheetPad.PaddingTop = UDim.new(0, 12)
	sheetPad.PaddingBottom = UDim.new(0, 12)
	sheetPad.PaddingLeft = UDim.new(0, 12)
	sheetPad.PaddingRight = UDim.new(0, 12)
	sheetPad.Parent = sheet

	-- Header
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 48)
	header.BackgroundTransparency = 1
	header.Parent = sheet

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(0.35, 0, 1, 0)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextColor3 = Color3.fromHex("#FFFFFF")
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextScaled = true
	title.Text = "SHOP"
	addTextConstraint(title, 20, 30)
	title.Parent = header

	local cashBadge = Instance.new("Frame")
	cashBadge.Name = "CashBadge"
	cashBadge.AnchorPoint = Vector2.new(1, 0.5)
	cashBadge.Position = UDim2.new(1, -58, 0.5, 0)
	cashBadge.Size = UDim2.fromOffset(132, 36)
	cashBadge.BackgroundColor3 = Color3.fromHex("#1E2636")
	addCorner(cashBadge, 10)
	addStroke(cashBadge, "#FFD147", 2)
	cashBadge.Parent = header

	cashBadgeLabel = Instance.new("TextLabel")
	cashBadgeLabel.Size = UDim2.new(1, -12, 1, -6)
	cashBadgeLabel.Position = UDim2.fromOffset(6, 3)
	cashBadgeLabel.BackgroundTransparency = 1
	cashBadgeLabel.Font = Enum.Font.GothamBold
	cashBadgeLabel.TextColor3 = Color3.fromHex("#FFD147")
	cashBadgeLabel.TextScaled = true
	cashBadgeLabel.Text = "0 Cash"
	addTextConstraint(cashBadgeLabel, 12, 20)
	cashBadgeLabel.Parent = cashBadge

	closeButton = Instance.new("TextButton")
	closeButton.Name = "CloseButton"
	closeButton.AnchorPoint = Vector2.new(1, 0.5)
	closeButton.Position = UDim2.new(1, 0, 0.5, 0)
	closeButton.Size = UDim2.fromOffset(48, 48)
	closeButton.BackgroundColor3 = Color3.fromHex("#1E2636")
	closeButton.Font = Enum.Font.GothamBold
	closeButton.TextColor3 = Color3.fromHex("#FF5A5F")
	closeButton.TextScaled = true
	closeButton.Text = "X"
	addCorner(closeButton, 10)
	addStroke(closeButton, "#FF5A5F", 2)
	addTextConstraint(closeButton, 18, 26)
	closeButton.Parent = header

	-- Category Tabs
	local tabBar = Instance.new("Frame")
	tabBar.Name = "TabBar"
	tabBar.Position = UDim2.fromOffset(0, 58)
	tabBar.Size = UDim2.new(1, 0, 0, 48)
	tabBar.BackgroundTransparency = 1
	tabBar.Parent = sheet

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 8)
	tabLayout.Parent = tabBar

	local tabCount = #ItemCatalog.Categories
	for _, catName in ItemCatalog.Categories do
		local tBtn = Instance.new("TextButton")
		tBtn.Name = "Tab_" .. catName
		tBtn.Size = UDim2.new(1 / tabCount, -math.ceil(8 * (tabCount - 1) / tabCount), 1, 0)
		tBtn.BackgroundColor3 = Color3.fromHex("#1E2636")
		tBtn.AutoButtonColor = false
		tBtn.Font = Enum.Font.GothamBold
		tBtn.TextColor3 = Color3.fromHex("#A9B4C7")
		tBtn.TextScaled = true
		tBtn.Text = catName
		addCorner(tBtn, 10)
		local tStroke = addStroke(tBtn, "#2B364C", 2)
		addTextConstraint(tBtn, 14, 22)
		tBtn.Parent = tabBar

		tabButtons[catName] = tBtn
		tabStrokes[catName] = tStroke

		tBtn.Activated:Connect(function()
			renderCategory(catName)
		end)
	end

	-- Scrollable Grid
	itemsScroll = Instance.new("ScrollingFrame")
	itemsScroll.Name = "ItemsScroll"
	itemsScroll.Position = UDim2.fromOffset(0, 116)
	itemsScroll.Size = UDim2.new(1, 0, 1, -116)
	itemsScroll.BackgroundTransparency = 1
	itemsScroll.BorderSizePixel = 0
	itemsScroll.ScrollBarThickness = 6
	itemsScroll.ScrollBarImageColor3 = Color3.fromHex("#38E8FF")
	itemsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	itemsScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	itemsScroll.Parent = sheet

	gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellPadding = UDim2.fromOffset(10, 10)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = itemsScroll

	scrim.Activated:Connect(ShopController.Close)
	closeButton.Activated:Connect(ShopController.Close)

	local cam = Workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveLayout)
	end

	updateResponsiveLayout()
	renderCategory(activeCategory)
end

return ShopController