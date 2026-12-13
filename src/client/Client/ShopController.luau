--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local WorkerConfig = require(Shared:WaitForChild("WorkerConfig"))
local PCPartCatalog = require(Shared:WaitForChild("PCPartCatalog"))
local SkillTreeConfig = require(Shared:WaitForChild("SkillTreeConfig"))

local ShopController = {}

export type ShopMode = "PCParts" | "Servers" | "Workers"

export type ShopCallbacks = {
	OnBuyItem: (itemId: string) -> { [string]: any },
	OnBuyPCPart: ((partId: string) -> { [string]: any })?,
	OnHireWorker: (roleId: string) -> { [string]: any },
	OnPlaceNow: (itemId: string) -> (),
}

type CardRefs = {
	Root: Frame,
	BuyButton: TextButton,
	BuyStroke: UIStroke,
	OwnedLabel: TextLabel,
	ItemDef: ItemCatalog.ItemDefinition?,
	PartDef: PCPartCatalog.PCPartDef?,
	RoleDef: WorkerConfig.WorkerRoleDef?,
	Pending: boolean,
	FeedbackUntil: number,
}

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local modalGui: ScreenGui
local sheet: Frame
local headerTitle: TextLabel
local rosterBadgeFrame: Frame
local rosterBadgeLabel: TextLabel
local cashBadgeFrame: Frame
local cashBadgeLabel: TextLabel
local closeButton: TextButton
local partTabBar: Frame
local partTabButtons: { [PCPartCatalog.PartCategory]: { Btn: TextButton, Stroke: UIStroke } } = {}
local itemsScroll: ScrollingFrame
local gridLayout: UIGridLayout

local cardRefsById: { [string]: CardRefs } = {}
local activeMode: ShopMode = "PCParts"
local activePartCategory: PCPartCatalog.PartCategory = "Case"
local currentState: { [string]: any }? = nil
local callbacks: ShopCallbacks? = nil
local anyActionInFlight = false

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

local function countWorkers(): (number, { [string]: number })
	local total = 0
	local byRole: { [string]: number } = {}
	if currentState and typeof(currentState.Workers) == "table" then
		for _, rec in currentState.Workers do
			total += 1
			if typeof(rec) == "table" and typeof(rec.RoleId) == "string" then
				byRole[rec.RoleId] = (byRole[rec.RoleId] or 0) + 1
			end
		end
	end
	return total, byRole
end

local function getMaxWorkers(): number
	if currentState and typeof(currentState.MaxWorkers) == "number" then
		return currentState.MaxWorkers
	end
	local skillLevels = if currentState and typeof(currentState.SkillLevels) == "table" then currentState.SkillLevels else nil
	return SkillTreeConfig.GetMaxWorkers(skillLevels)
end

local function updateResponsiveLayout()
	if not sheet or not gridLayout then
		return
	end
	local cam = Workspace.CurrentCamera
	local viewport = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local isNarrow = viewport.X < 600
	local cols = if isNarrow then 2 else 3
	if isNarrow then
		sheet.Size = UDim2.fromScale(0.94, 0.78)
	elseif viewport.Y < 520 then
		sheet.Size = UDim2.fromScale(0.86, 0.84)
	else
		sheet.Size = UDim2.fromScale(0.82, 0.74)
	end

	local paddingAdjust = math.ceil((10 * (cols - 1)) / cols)
	gridLayout.CellSize = UDim2.new(1 / cols, -paddingAdjust, 0, 178)

	if cashBadgeFrame and rosterBadgeFrame then
		cashBadgeFrame.Size = UDim2.fromOffset(if isNarrow then 104 else 128, 36)
		cashBadgeFrame.Position = UDim2.new(1, -56, 0.5, 0)
		rosterBadgeFrame.Size = UDim2.fromOffset(if isNarrow then 76 else 92, 36)
		rosterBadgeFrame.Position = UDim2.new(1, if isNarrow then -166 else -192, 0.5, 0)
	end
end

local function refreshPartTabVisuals()
	for cat, refs in partTabButtons do
		local selected = (activePartCategory == cat)
		refs.Btn.BackgroundColor3 = if selected then Color3.fromHex("#1B3B4B") else Color3.fromHex("#1E2636")
		refs.Btn.TextColor3 = if selected then Color3.fromHex("#38E8FF") else Color3.fromHex("#CBD5E1")
		refs.Stroke.Color = if selected then Color3.fromHex("#38E8FF") else Color3.fromHex("#2B364C")
		refs.Stroke.Thickness = if selected then 2 else 1.5
	end
end

local function refreshCardVisual(refs: CardRefs)
	local cash = if currentState then (currentState.Cash or 0) else 0
	local now = os.clock()

	if refs.PartDef then
		local partInv = if currentState and typeof(currentState.PartInventory) == "table"
			then currentState.PartInventory
			else {}
		local owned = partInv[refs.PartDef.Id] or 0
		refs.OwnedLabel.Visible = owned > 0
		refs.OwnedLabel.Text = "Owned: " .. tostring(owned)

		if refs.Pending then
			refs.BuyButton.BackgroundColor3 = Color3.fromHex("#FFD147")
			refs.BuyButton.TextColor3 = Color3.fromHex("#0F172A")
			refs.BuyButton.Text = "..."
			refs.BuyStroke.Color = Color3.fromHex("#FFFFFF")
		elseif now < refs.FeedbackUntil then
			refs.BuyButton.BackgroundColor3 = Color3.fromHex("#22C55E")
			refs.BuyButton.TextColor3 = Color3.fromHex("#0F172A")
			refs.BuyButton.Text = "Bought!"
			refs.BuyStroke.Color = Color3.fromHex("#FFFFFF")
		elseif cash >= refs.PartDef.Price then
			refs.BuyButton.BackgroundColor3 = Color3.fromHex("#FFD147")
			refs.BuyButton.TextColor3 = Color3.fromHex("#0F172A")
			refs.BuyButton.Text = ItemCatalog.FormatNumber(refs.PartDef.Price) .. " Cash"
			refs.BuyStroke.Color = Color3.fromHex("#2B364C")
		else
			refs.BuyButton.BackgroundColor3 = Color3.fromHex("#273145")
			refs.BuyButton.TextColor3 = Color3.fromHex("#FF5A5F")
			refs.BuyButton.Text = ItemCatalog.FormatNumber(refs.PartDef.Price) .. " Cash"
			refs.BuyStroke.Color = Color3.fromHex("#FF5A5F")
		end
	elseif refs.ItemDef then
		local inv = if currentState and typeof(currentState.Inventory) == "table" then currentState.Inventory else {}
		local owned = inv[refs.ItemDef.Id] or 0
		refs.OwnedLabel.Visible = owned > 0
		refs.OwnedLabel.Text = "Owned: " .. tostring(owned)

		if refs.Pending then
			refs.BuyButton.BackgroundColor3 = Color3.fromHex("#FFD147")
			refs.BuyButton.TextColor3 = Color3.fromHex("#0F172A")
			refs.BuyButton.Text = "..."
			refs.BuyStroke.Color = Color3.fromHex("#FFFFFF")
		elseif now < refs.FeedbackUntil then
			refs.BuyButton.BackgroundColor3 = Color3.fromHex("#22C55E")
			refs.BuyButton.TextColor3 = Color3.fromHex("#0F172A")
			refs.BuyButton.Text = "Place Now"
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
	elseif refs.RoleDef then
		local rosterCount, byRole = countWorkers()
		local maxWorkers = getMaxWorkers()
		local owned = byRole[refs.RoleDef.Id] or 0
		local isFull = rosterCount >= maxWorkers
		refs.OwnedLabel.Visible = owned > 0
		refs.OwnedLabel.Text = "Owned: " .. tostring(owned)

		if refs.Pending then
			refs.BuyButton.BackgroundColor3 = Color3.fromHex("#FFD147")
			refs.BuyButton.TextColor3 = Color3.fromHex("#0F172A")
			refs.BuyButton.Text = "..."
			refs.BuyStroke.Color = Color3.fromHex("#FFFFFF")
		elseif now < refs.FeedbackUntil then
			refs.BuyButton.BackgroundColor3 = Color3.fromHex("#22C55E")
			refs.BuyButton.TextColor3 = Color3.fromHex("#0F172A")
			refs.BuyButton.Text = "Hired!"
			refs.BuyStroke.Color = Color3.fromHex("#FFFFFF")
		elseif isFull then
			refs.BuyButton.BackgroundColor3 = Color3.fromHex("#273145")
			refs.BuyButton.TextColor3 = Color3.fromHex("#94A3B8")
			refs.BuyButton.Text = if maxWorkers < WorkerConfig.MaxRosterSize
				then "CAP FULL (SKILLS)"
				else "ROSTER FULL"
			refs.BuyStroke.Color = Color3.fromHex("#2B364C")
		elseif cash >= refs.RoleDef.HirePrice then
			refs.BuyButton.BackgroundColor3 = Color3.fromHex("#FFD147")
			refs.BuyButton.TextColor3 = Color3.fromHex("#0F172A")
			refs.BuyButton.Text = "HIRE • " .. ItemCatalog.FormatNumber(refs.RoleDef.HirePrice)
			refs.BuyStroke.Color = Color3.fromHex("#2B364C")
		else
			refs.BuyButton.BackgroundColor3 = Color3.fromHex("#273145")
			refs.BuyButton.TextColor3 = Color3.fromHex("#FF5A5F")
			refs.BuyButton.Text = "Need " .. ItemCatalog.FormatNumber(refs.RoleDef.HirePrice)
			refs.BuyStroke.Color = Color3.fromHex("#FF5A5F")
		end
	end
end

local function refreshAllCards()
	for _, refs in cardRefsById do
		refreshCardVisual(refs)
	end
	if activeMode == "PCParts" then
		refreshPartTabVisuals()
	end
	if cashBadgeLabel then
		local cash = if currentState then (currentState.Cash or 0) else 0
		cashBadgeLabel.Text = ItemCatalog.FormatNumber(cash) .. " Cash"
	end
	if rosterBadgeLabel and rosterBadgeFrame then
		local isWorkers = (activeMode == "Workers")
		rosterBadgeFrame.Visible = isWorkers
		if isWorkers then
			local total = countWorkers()
			rosterBadgeLabel.Text = tostring(total) .. " / " .. tostring(getMaxWorkers())
		end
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

local function createCardFrame(
	cardName: string,
	iconText: string,
	accentHex: string,
	titleText: string,
	statText: string
): (Frame, TextButton, UIStroke, TextLabel)
	local card = Instance.new("Frame")
	card.Name = cardName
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
	icon.BackgroundColor3 = Color3.fromHex(accentHex)
	icon.Font = Enum.Font.GothamBold
	icon.Text = iconText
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
	nameLbl.Text = titleText
	addTextConstraint(nameLbl, 13, 20)
	nameLbl.Parent = card

	local statPill = Instance.new("TextLabel")
	statPill.Name = "StatPill"
	statPill.Position = UDim2.fromOffset(0, 78)
	statPill.Size = UDim2.new(1, 0, 0, 24)
	statPill.BackgroundColor3 = Color3.fromHex("#141923")
	statPill.Font = Enum.Font.GothamMedium
	statPill.TextColor3 = Color3.fromHex(accentHex)
	statPill.TextScaled = true
	statPill.Text = statText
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

	return card, buyBtn, buyStroke, ownedLbl
end

local function renderMode(mode: ShopMode)
	activeMode = mode

	if headerTitle then
		if mode == "PCParts" then
			headerTitle.Text = "PC PARTS STORE"
			headerTitle.TextColor3 = Color3.fromHex("#38E8FF")
		elseif mode == "Servers" then
			headerTitle.Text = "SERVER STORE"
			headerTitle.TextColor3 = Color3.fromHex("#39FF88")
		else
			headerTitle.Text = "HIRE STAFF"
			headerTitle.TextColor3 = Color3.fromHex("#FFD147")
		end
	end

	local isPCParts = (mode == "PCParts")
	if partTabBar then
		partTabBar.Visible = isPCParts
	end
	if itemsScroll then
		itemsScroll.Position = if isPCParts then UDim2.fromOffset(0, 100) else UDim2.fromOffset(0, 62)
		itemsScroll.Size = if isPCParts then UDim2.new(1, 0, 1, -100) else UDim2.new(1, 0, 1, -62)
	end

	for _, child in itemsScroll:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	table.clear(cardRefsById)
	itemsScroll.CanvasPosition = Vector2.zero

	if mode == "Workers" then
		for idx, def in WorkerConfig.GetSortedRoles() do
			local stat: string
			if WorkerConfig.IsServerEngineer(def.Id) then
				stat = string.format("Auto-Fix Server • %.1fs Fix", def.BaseRepairSeconds or 3.2)
			elseif WorkerConfig.IsRoamingRole(def.Id) then
				stat = string.format("Auto-Fix VGA • %.1fs Fix", def.BaseRepairSeconds or 3.0)
			else
				stat = string.format("Base x%.2f • +%.2f/Lv", def.BaseMultiplier, def.SkillBonusPerLevel)
			end
			local card, buyBtn, buyStroke, ownedLbl = createCardFrame("Card_" .. def.Id, def.IconText, def.AccentHex, def.Name, stat)
			card.LayoutOrder = idx
			local refs: CardRefs = {
				Root = card,
				BuyButton = buyBtn,
				BuyStroke = buyStroke,
				OwnedLabel = ownedLbl,
				ItemDef = nil,
				PartDef = nil,
				RoleDef = def,
				Pending = false,
				FeedbackUntil = 0,
			}
			cardRefsById[def.Id] = refs
			refreshCardVisual(refs)

			buyBtn.Activated:Connect(function()
				if not callbacks or anyActionInFlight or refs.Pending then
					return
				end
				anyActionInFlight = true
				refs.Pending = true
				refreshCardVisual(refs)

				local res = callbacks.OnHireWorker(def.Id)

				refs.Pending = false
				anyActionInFlight = false

				if res and res.Success then
					refs.FeedbackUntil = os.clock() + 1.4
					refreshAllCards()
					task.delay(1.45, function()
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
	elseif mode == "PCParts" then
		for idx, def in PCPartCatalog.GetByCategory(activePartCategory) do
			local statText = "T" .. tostring(def.Tier) .. " • " .. def.StatLabel
			local card, buyBtn, buyStroke, ownedLbl = createCardFrame("Card_" .. def.Id, def.IconText, def.AccentHex, def.Name, statText)
			card.LayoutOrder = idx
			local refs: CardRefs = {
				Root = card,
				BuyButton = buyBtn,
				BuyStroke = buyStroke,
				OwnedLabel = ownedLbl,
				ItemDef = nil,
				PartDef = def,
				RoleDef = nil,
				Pending = false,
				FeedbackUntil = 0,
			}
			cardRefsById[def.Id] = refs
			refreshCardVisual(refs)

			buyBtn.Activated:Connect(function()
				if not callbacks or not callbacks.OnBuyPCPart or anyActionInFlight or refs.Pending then
					return
				end

				anyActionInFlight = true
				refs.Pending = true
				refreshCardVisual(refs)

				local res = callbacks.OnBuyPCPart(def.Id)

				refs.Pending = false
				anyActionInFlight = false

				if res and res.Success then
					refs.FeedbackUntil = os.clock() + 1.2
					refreshAllCards()
					task.delay(1.25, function()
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
	else
		for idx, def in ItemCatalog.GetByCategory(mode) do
			local statText = "T" .. tostring(def.Order) .. " • " .. def.StatLabel
			local card, buyBtn, buyStroke, ownedLbl = createCardFrame("Card_" .. def.Id, def.IconText, def.AccentHex, def.Name, statText)
			card.LayoutOrder = idx
			local refs: CardRefs = {
				Root = card,
				BuyButton = buyBtn,
				BuyStroke = buyStroke,
				OwnedLabel = ownedLbl,
				ItemDef = def,
				PartDef = nil,
				RoleDef = nil,
				Pending = false,
				FeedbackUntil = 0,
			}
			cardRefsById[def.Id] = refs
			refreshCardVisual(refs)

			buyBtn.Activated:Connect(function()
				if not callbacks then
					return
				end
				if os.clock() < refs.FeedbackUntil then
					callbacks.OnPlaceNow(def.Id)
					return
				end
				if anyActionInFlight or refs.Pending then
					return
				end

				anyActionInFlight = true
				refs.Pending = true
				refreshCardVisual(refs)

				local res = callbacks.OnBuyItem(def.Id)

				refs.Pending = false
				anyActionInFlight = false

				if res and res.Success then
					refs.FeedbackUntil = os.clock() + 1.8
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

	refreshAllCards()
end

function ShopController.GetCurrentMode(): ShopMode
	return activeMode
end

function ShopController.IsOpen(): boolean
	return modalGui ~= nil and modalGui.Enabled
end

function ShopController.Open(mode: ShopMode?)
	if not modalGui then
		return
	end
	local targetMode: ShopMode = mode or activeMode
	updateResponsiveLayout()
	renderMode(targetMode)
	modalGui.Enabled = true
end

function ShopController.Close()
	if modalGui then
		modalGui.Enabled = false
	end
end

function ShopController.ApplyState(state: { [string]: any })
	if not state or state.Ready ~= true then
		return
	end
	currentState = state
	if modalGui and modalGui.Enabled then
		refreshAllCards()
	end
end

function ShopController.Init(shopCallbacks: ShopCallbacks)
	callbacks = shopCallbacks
	table.clear(cardRefsById)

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
	sheet.Size = UDim2.fromScale(0.82, 0.72)
	sheet.BackgroundColor3 = Color3.fromHex("#141923")
	sheet.Active = true
	addCorner(sheet, 12)
	addStroke(sheet, "#2B364C", 2)
	sheet.Parent = modalGui

	local sizeCap = Instance.new("UISizeConstraint")
	sizeCap.MinSize = Vector2.new(280, 300)
	sizeCap.MaxSize = Vector2.new(760, 520)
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

	headerTitle = Instance.new("TextLabel")
	headerTitle.Name = "HeaderTitle"
	headerTitle.Size = UDim2.new(0.42, 0, 1, 0)
	headerTitle.BackgroundTransparency = 1
	headerTitle.Font = Enum.Font.GothamBold
	headerTitle.TextColor3 = Color3.fromHex("#38E8FF")
	headerTitle.TextXAlignment = Enum.TextXAlignment.Left
	headerTitle.TextScaled = true
	headerTitle.Text = "PC STORE"
	addTextConstraint(headerTitle, 18, 28)
	headerTitle.Parent = header

	rosterBadgeFrame = Instance.new("Frame")
	rosterBadgeFrame.Name = "RosterBadge"
	rosterBadgeFrame.AnchorPoint = Vector2.new(1, 0.5)
	rosterBadgeFrame.Position = UDim2.new(1, -192, 0.5, 0)
	rosterBadgeFrame.Size = UDim2.fromOffset(92, 36)
	rosterBadgeFrame.BackgroundColor3 = Color3.fromHex("#1E2636")
	rosterBadgeFrame.Visible = false
	addCorner(rosterBadgeFrame, 10)
	addStroke(rosterBadgeFrame, "#38E8FF", 2)
	rosterBadgeFrame.Parent = header

	rosterBadgeLabel = Instance.new("TextLabel")
	rosterBadgeLabel.Size = UDim2.new(1, -10, 1, -6)
	rosterBadgeLabel.Position = UDim2.fromOffset(5, 3)
	rosterBadgeLabel.BackgroundTransparency = 1
	rosterBadgeLabel.Font = Enum.Font.GothamBold
	rosterBadgeLabel.TextColor3 = Color3.fromHex("#38E8FF")
	rosterBadgeLabel.TextScaled = true
	rosterBadgeLabel.Text = "0 / 15"
	addTextConstraint(rosterBadgeLabel, 11, 18)
	rosterBadgeLabel.Parent = rosterBadgeFrame

	cashBadgeFrame = Instance.new("Frame")
	cashBadgeFrame.Name = "CashBadge"
	cashBadgeFrame.AnchorPoint = Vector2.new(1, 0.5)
	cashBadgeFrame.Position = UDim2.new(1, -56, 0.5, 0)
	cashBadgeFrame.Size = UDim2.fromOffset(128, 36)
	cashBadgeFrame.BackgroundColor3 = Color3.fromHex("#1E2636")
	addCorner(cashBadgeFrame, 10)
	addStroke(cashBadgeFrame, "#FFD147", 2)
	cashBadgeFrame.Parent = header

	cashBadgeLabel = Instance.new("TextLabel")
	cashBadgeLabel.Size = UDim2.new(1, -10, 1, -6)
	cashBadgeLabel.Position = UDim2.fromOffset(5, 3)
	cashBadgeLabel.BackgroundTransparency = 1
	cashBadgeLabel.Font = Enum.Font.GothamBold
	cashBadgeLabel.TextColor3 = Color3.fromHex("#FFD147")
	cashBadgeLabel.TextScaled = true
	cashBadgeLabel.Text = "0 Cash"
	addTextConstraint(cashBadgeLabel, 11, 18)
	cashBadgeLabel.Parent = cashBadgeFrame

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

	table.clear(partTabButtons)
	partTabBar = Instance.new("Frame")
	partTabBar.Name = "PartTabBar"
	partTabBar.Position = UDim2.fromOffset(0, 56)
	partTabBar.Size = UDim2.new(1, 0, 0, 36)
	partTabBar.BackgroundTransparency = 1
	partTabBar.Visible = false
	partTabBar.Parent = sheet

	local catCount = #PCPartCatalog.Categories
	for idx, category in PCPartCatalog.Categories do
		local tabBtn = Instance.new("TextButton")
		tabBtn.Name = "Tab_" .. category
		tabBtn.Position = UDim2.new((idx - 1) / catCount, 3, 0, 0)
		tabBtn.Size = UDim2.new(1 / catCount, -6, 1, 0)
		tabBtn.BackgroundColor3 = Color3.fromHex("#1E2636")
		tabBtn.Font = Enum.Font.GothamBold
		tabBtn.Text = PCPartCatalog.CategoryLabels[category] or category
		tabBtn.TextColor3 = Color3.fromHex("#CBD5E1")
		tabBtn.TextScaled = true
		addCorner(tabBtn, 8)
		local tabStroke = addStroke(tabBtn, "#2B364C", 1.5)
		addTextConstraint(tabBtn, 10, 15)
		tabBtn.Parent = partTabBar

		partTabButtons[category] = {
			Btn = tabBtn,
			Stroke = tabStroke,
		}

		tabBtn.Activated:Connect(function()
			if activePartCategory ~= category then
				activePartCategory = category
				if activeMode == "PCParts" then
					renderMode("PCParts")
				end
			end
		end)
	end

	itemsScroll = Instance.new("ScrollingFrame")
	itemsScroll.Name = "ItemsScroll"
	itemsScroll.Position = UDim2.fromOffset(0, 62)
	itemsScroll.Size = UDim2.new(1, 0, 1, -62)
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
end

return ShopController
