--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local PCPartCatalog = require(Shared:WaitForChild("PCPartCatalog"))
local PotionConfig = require(Shared:WaitForChild("PotionConfig"))

local InventoryController = {}

export type InventoryTab = "Potions" | "Parts" | "Servers" | "PCs"

export type InventoryCallbacks = {
	OnPlaceItem: (itemId: string) -> (),
	OnUsePotion: ((potionId: string) -> { [string]: any })?,
}

type TabButtonRef = {
	Id: InventoryTab,
	Button: TextButton,
	Stroke: UIStroke,
	AccentHex: string,
}

type FilterKey = "All" | PCPartCatalog.PartCategory

type FilterButtonRef = {
	Key: FilterKey,
	Button: TextButton,
	Stroke: UIStroke,
}

local TABS: { { Id: InventoryTab, Label: string, AccentHex: string } } = {
	{ Id = "Potions", Label = "POTIONS", AccentHex = "#FF4FD8" },
	{ Id = "Parts", Label = "PC PARTS", AccentHex = "#38E8FF" },
	{ Id = "Servers", Label = "SERVERS", AccentHex = "#39FF88" },
	{ Id = "PCs", Label = "MY PCs", AccentHex = "#FFD147" },
}

local PART_FILTERS: { { Key: FilterKey, Label: string } } = {
	{ Key = "All", Label = "All" },
	{ Key = "Case", Label = "Case" },
	{ Key = "Motherboard", Label = "Mobo" },
	{ Key = "CPU", Label = "CPU" },
	{ Key = "VGA", Label = "VGA" },
	{ Key = "RAM", Label = "RAM" },
	{ Key = "PSU", Label = "PSU" },
}

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local modalGui: ScreenGui
local sheet: Frame
local countPill: TextLabel
local itemsScroll: ScrollingFrame
local gridLayout: UIGridLayout
local partFilterBar: Frame
local emptyLabel: TextLabel

local tabButtons: { [InventoryTab]: TabButtonRef } = {}
local filterButtons: { [FilterKey]: FilterButtonRef } = {}

local callbacks: InventoryCallbacks? = nil
local currentState: { [string]: any }? = nil
local activeTab: InventoryTab = "Parts"
local activePartFilter: FilterKey = "All"
local busy = false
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

local function getPlacedPCMap(): { [string]: number }
	local map: { [string]: number } = {}
	if currentState and typeof(currentState.GridSlots) == "table" then
		for k, itemId in currentState.GridSlots do
			local slotIdx = if typeof(k) == "number" then k else tonumber(k)
			if slotIdx and typeof(itemId) == "string" then
				map[itemId] = slotIdx
			end
		end
	end
	return map
end

local function countBagTotals(): (number, number, number, number, number)
	local potions, parts, servers, storedPCs = 0, 0, 0, 0
	if currentState then
		if typeof(currentState.PotionInventory) == "table" then
			for _, qty in currentState.PotionInventory do
				if typeof(qty) == "number" and qty > 0 then
					potions += math.floor(qty)
				end
			end
		end
		if typeof(currentState.PartInventory) == "table" then
			for partId, qty in currentState.PartInventory do
				if PCPartCatalog.GetPart(partId) and typeof(qty) == "number" and qty > 0 then
					parts += math.floor(qty)
				end
			end
		end
		if typeof(currentState.Inventory) == "table" then
			servers = ItemCatalog.CountInventory(currentState.Inventory)
		end
		if typeof(currentState.CustomPCs) == "table" then
			local placed = getPlacedPCMap()
			for pcId in currentState.CustomPCs do
				if not placed[pcId] then
					storedPCs += 1
				end
			end
		end
	end
	return potions + parts + servers + storedPCs, potions, parts, servers, storedPCs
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
	gridLayout.CellSize = UDim2.new(1 / cols, -paddingAdjust, 0, 156)
end

local function refreshHeaderAndTabs()
	local total, potions, parts, servers, storedPCs = countBagTotals()
	if countPill then
		countPill.Text = ItemCatalog.FormatNumber(total) .. (if total == 1 then " Item Stored" else " Items Stored")
	end

	local countsByTab: { [InventoryTab]: number } = {
		Potions = potions,
		Parts = parts,
		Servers = servers,
		PCs = storedPCs,
	}
	for _, info in TABS do
		local ref = tabButtons[info.Id]
		if ref then
			local selected = (activeTab == info.Id)
			local tabCount = countsByTab[info.Id] or 0
			ref.Button.Text = if tabCount > 0
				then string.format("%s (%s)", info.Label, ItemCatalog.FormatNumber(tabCount))
				else info.Label
			ref.Button.BackgroundColor3 = if selected then Color3.fromHex("#1F2A3E") else Color3.fromHex("#171F2E")
			ref.Button.TextColor3 = if selected then Color3.fromHex(ref.AccentHex) else Color3.fromHex("#CBD5E1")
			ref.Stroke.Color = if selected then Color3.fromHex(ref.AccentHex) else Color3.fromHex("#2B364C")
			ref.Stroke.Thickness = if selected then 2 else 1.4
		end
	end

	for key, fRef in filterButtons do
		local selected = (activePartFilter == key)
		fRef.Button.BackgroundColor3 = if selected then Color3.fromHex("#1B3B4B") else Color3.fromHex("#192233")
		fRef.Button.TextColor3 = if selected then Color3.fromHex("#38E8FF") else Color3.fromHex("#94A3B8")
		fRef.Stroke.Color = if selected then Color3.fromHex("#38E8FF") else Color3.fromHex("#2B364C")
		fRef.Stroke.Thickness = if selected then 1.8 else 1.2
	end
end

local function createCardFrame(
	name: string,
	layoutOrder: number,
	iconText: string,
	accentHex: string,
	titleText: string,
	statText: string,
	qtyBadgeText: string?
): Frame
	local card = Instance.new("Frame")
	card.Name = name
	card.LayoutOrder = layoutOrder
	card.BackgroundColor3 = Color3.fromHex("#1E2636")
	addCorner(card, 11)
	addStroke(card, "#2B364C", 1.6)
	card.Parent = itemsScroll

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 9)
	pad.PaddingBottom = UDim.new(0, 9)
	pad.PaddingLeft = UDim.new(0, 9)
	pad.PaddingRight = UDim.new(0, 9)
	pad.Parent = card

	local icon = Instance.new("TextLabel")
	icon.Name = "Icon"
	icon.Size = UDim2.fromOffset(38, 38)
	icon.BackgroundColor3 = Color3.fromHex(accentHex)
	icon.Font = Enum.Font.GothamBlack
	icon.Text = iconText
	icon.TextColor3 = Color3.fromHex("#0F172A")
	icon.TextScaled = true
	addCorner(icon, 8)
	addTextConstraint(icon, 10, 14)
	icon.Parent = card

	if qtyBadgeText and #qtyBadgeText > 0 then
		local qtyBadge = Instance.new("TextLabel")
		qtyBadge.Name = "QtyBadge"
		qtyBadge.AnchorPoint = Vector2.new(1, 0)
		qtyBadge.Position = UDim2.new(1, 0, 0, 2)
		qtyBadge.Size = UDim2.fromOffset(62, 22)
		qtyBadge.BackgroundColor3 = Color3.fromHex("#141923")
		qtyBadge.Font = Enum.Font.GothamBold
		qtyBadge.Text = qtyBadgeText
		qtyBadge.TextColor3 = Color3.fromHex("#39FF88")
		qtyBadge.TextScaled = true
		addCorner(qtyBadge, 6)
		addStroke(qtyBadge, "#39FF88", 1.3)
		addTextConstraint(qtyBadge, 10, 13)
		qtyBadge.Parent = card
	end

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Position = UDim2.fromOffset(0, 44)
	titleLbl.Size = UDim2.new(1, 0, 0, 22)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.Text = titleText
	titleLbl.TextColor3 = Color3.fromHex("#FFFFFF")
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.TextScaled = true
	addTextConstraint(titleLbl, 11, 16)
	titleLbl.Parent = card

	local statLbl = Instance.new("TextLabel")
	statLbl.Name = "StatLabel"
	statLbl.Position = UDim2.fromOffset(0, 68)
	statLbl.Size = UDim2.new(1, 0, 0, 22)
	statLbl.BackgroundColor3 = Color3.fromHex("#141923")
	statLbl.Font = Enum.Font.GothamBold
	statLbl.Text = statText
	statLbl.TextColor3 = Color3.fromHex(accentHex)
	statLbl.TextTruncate = Enum.TextTruncate.AtEnd
	statLbl.TextScaled = true
	addCorner(statLbl, 6)
	addTextConstraint(statLbl, 9, 12)
	statLbl.Parent = card

	return card
end

local function addFooterPill(card: Frame, text: string, bgHex: string, textHex: string, strokeHex: string)
	local pill = Instance.new("TextLabel")
	pill.Name = "FooterPill"
	pill.AnchorPoint = Vector2.new(0, 1)
	pill.Position = UDim2.new(0, 0, 1, 0)
	pill.Size = UDim2.new(1, 0, 0, 36)
	pill.BackgroundColor3 = Color3.fromHex(bgHex)
	pill.Font = Enum.Font.GothamBold
	pill.Text = text
	pill.TextColor3 = Color3.fromHex(textHex)
	pill.TextScaled = true
	addCorner(pill, 8)
	addStroke(pill, strokeHex, 1.4)
	addTextConstraint(pill, 10, 14)
	pill.Parent = card
end

local function addFooterButton(card: Frame, text: string, bgHex: string, textHex: string, onActivated: () -> ())
	local btn = Instance.new("TextButton")
	btn.Name = "ActionButton"
	btn.AnchorPoint = Vector2.new(0, 1)
	btn.Position = UDim2.new(0, 0, 1, 0)
	btn.Size = UDim2.new(1, 0, 0, 36)
	btn.BackgroundColor3 = Color3.fromHex(bgHex)
	btn.AutoButtonColor = false
	btn.Font = Enum.Font.GothamBlack
	btn.Text = text
	btn.TextColor3 = Color3.fromHex(textHex)
	btn.TextScaled = true
	addCorner(btn, 8)
	addStroke(btn, "#FFFFFF", 1.2)
	addTextConstraint(btn, 11, 15)
	btn.Parent = card
	btn.Activated:Connect(onActivated)
end

local function renderItems(resetScroll: boolean?)
	if not modalGui or not modalGui.Enabled then
		return
	end
	refreshHeaderAndTabs()

	local isParts = (activeTab == "Parts")
	partFilterBar.Visible = isParts
	itemsScroll.Position = if isParts then UDim2.fromOffset(0, 134) else UDim2.fromOffset(0, 96)
	itemsScroll.Size = if isParts then UDim2.new(1, 0, 1, -134) else UDim2.new(1, 0, 1, -96)
	if resetScroll then
		itemsScroll.CanvasPosition = Vector2.zero
	end

	for _, ch in itemsScroll:GetChildren() do
		if ch:IsA("Frame") then
			ch:Destroy()
		end
	end

	local renderedCount = 0

	if activeTab == "Potions" then
		local potInv = if currentState and typeof(currentState.PotionInventory) == "table"
			then currentState.PotionInventory
			else {}
		local activePotions = if currentState and typeof(currentState.ActivePotions) == "table"
			then currentState.ActivePotions
			else {}
		local serverNow = Workspace:GetServerTimeNow()
		local idx = 0
		for _, def in PotionConfig.GetAll() do
			local qty = potInv[def.Id] or 0
			if typeof(qty) == "number" and qty > 0 then
				idx += 1
				renderedCount += 1
				local statText = def.StatLabel .. " • " .. PotionConfig.FormatDuration(def.DurationSeconds)
				local card = createCardFrame(
					"Card_" .. def.Id,
					idx,
					def.IconText,
					def.AccentHex,
					def.Name,
					statText,
					"x" .. tostring(math.floor(qty))
				)
				local activeEntry = activePotions[def.BoostType]
				local isBoostActive = typeof(activeEntry) == "table"
					and ((typeof(activeEntry.EndsAt) == "number" and activeEntry.EndsAt > serverNow)
						or (typeof(activeEntry.RemainingSeconds) == "number" and activeEntry.RemainingSeconds > 0))
				local btnText = "USE"
				if isBoostActive then
					local activeMult = activeEntry.Multiplier or 1
					if def.Multiplier > activeMult then
						btnText = "UPGRADE"
					else
						btnText = "EXTEND"
					end
				end
				addFooterButton(card, btnText, def.AccentHex, "#0F172A", function()
					if busy or not callbacks or not callbacks.OnUsePotion then
						return
					end
					busy = true
					callbacks.OnUsePotion(def.Id)
					busy = false
				end)
			end
		end
		emptyLabel.Text = "No potions in bag — Visit Potion Lab in Town Hub!"
	elseif activeTab == "Parts" then
		local partInv = if currentState and typeof(currentState.PartInventory) == "table"
			then currentState.PartInventory
			else {}
		local cats: { PCPartCatalog.PartCategory } = if activePartFilter == "All"
			then PCPartCatalog.Categories
			else { activePartFilter :: PCPartCatalog.PartCategory }
		local idx = 0
		for _, cat in cats do
			for _, def in PCPartCatalog.GetByCategory(cat) do
				local qty = partInv[def.Id] or 0
				if qty > 0 then
					idx += 1
					renderedCount += 1
					local statText = "T" .. tostring(def.Tier) .. " • " .. def.StatLabel
					local card = createCardFrame("Card_" .. def.Id, idx, def.IconText, def.AccentHex, def.Name, statText, "x" .. tostring(qty))
					addFooterPill(card, "OWNED: x" .. tostring(qty), "#17472A", "#39FF88", "#22C55E")
				end
			end
		end
		emptyLabel.Text = "No PC parts stored — Buy parts at PC Parts Store in Town Hub!"
	elseif activeTab == "Servers" then
		local inv = if currentState and typeof(currentState.Inventory) == "table" then currentState.Inventory else {}
		local idx = 0
		for _, def in ItemCatalog.GetByCategory("Servers") do
			local qty = inv[def.Id] or 0
			if qty > 0 then
				idx += 1
				renderedCount += 1
				local statText = "T" .. tostring(def.Order) .. " • " .. def.StatLabel
				local card = createCardFrame("Card_" .. def.Id, idx, def.IconText, def.AccentHex, def.Name, statText, "x" .. tostring(qty))
				addFooterButton(card, "PLACE", "#39FF88", "#0F172A", function()
					InventoryController.Close()
					if callbacks then
						callbacks.OnPlaceItem(def.Id)
					end
				end)
			end
		end
		emptyLabel.Text = "No stored servers — Buy servers at Server Store or store one in Build Mode!"
	elseif activeTab == "PCs" then
		local customMap = if currentState and typeof(currentState.CustomPCs) == "table"
			then currentState.CustomPCs
			else {}
		local placedMap = getPlacedPCMap()
		local list: { PCPartCatalog.CustomPCRecord } = {}
		for _, rec in customMap do
			if typeof(rec) == "table" and typeof(rec.Id) == "string" then
				table.insert(list, rec)
			end
		end
		table.sort(list, function(a, b)
			local na = tonumber(string.match(a.Id, "^pc_(%d+)$")) or 0
			local nb = tonumber(string.match(b.Id, "^pc_(%d+)$")) or 0
			if na ~= nb then
				return na < nb
			end
			return a.Id < b.Id
		end)
		for idx, rec in list do
			renderedCount += 1
			local caseDef = PCPartCatalog.GetPart(rec.Parts.Case)
			local stats = PCPartCatalog.ComputePCStats(rec.Parts)
			local accentHex = if caseDef then caseDef.AccentHex else "#FFD147"
			local statText = string.format(
				"+%s/clk • %s/s • %dW",
				ItemCatalog.FormatNumber(stats.SlopPerClick),
				ItemCatalog.FormatNumber(stats.AutoBaseSlopPerSecond),
				stats.TotalWatts
			)
			local placedSlot = placedMap[rec.Id]
			local card = createCardFrame("Card_" .. rec.Id, idx, "PC", accentHex, rec.Name, statText, nil)
			if placedSlot then
				addFooterPill(card, "IN OFFICE (Slot #" .. tostring(placedSlot) .. ")", "#1B2838", "#38E8FF", "#2B364C")
			else
				addFooterButton(card, "PLACE", "#FFD147", "#0F172A", function()
					InventoryController.Close()
					if callbacks then
						callbacks.OnPlaceItem(rec.Id)
					end
				end)
			end
		end
		emptyLabel.Text = "No custom PCs built yet — Build your first PC at the Workstation!"
	end

	emptyLabel.Visible = (renderedCount == 0)
end

local function pickSmartDefaultTab(): InventoryTab
	local _, potions, parts, servers, storedPCs = countBagTotals()
	if potions > 0 then
		return "Potions"
	elseif servers > 0 then
		return "Servers"
	elseif parts > 0 then
		return "Parts"
	elseif storedPCs > 0 then
		return "PCs"
	end
	return "Parts"
end

function InventoryController.IsOpen(): boolean
	return modalGui ~= nil and modalGui.Enabled
end

function InventoryController.Open(tabOpt: InventoryTab?)
	if not modalGui then
		return
	end
	activeTab = tabOpt or pickSmartDefaultTab()
	updateResponsiveLayout()
	modalGui.Enabled = true
	renderItems(true)
end

function InventoryController.Close()
	if modalGui then
		modalGui.Enabled = false
	end
end

function InventoryController.Toggle()
	if InventoryController.IsOpen() then
		InventoryController.Close()
	else
		InventoryController.Open()
	end
end

function InventoryController.ApplyState(state: { [string]: any })
	if typeof(state) ~= "table" or state.Ready ~= true then
		return
	end
	currentState = state
	if modalGui and modalGui.Enabled then
		renderItems(false)
	end
end

function InventoryController.Init(cbs: InventoryCallbacks)
	callbacks = cbs
	table.clear(tabButtons)
	table.clear(filterButtons)

	local existing = playerGui:FindFirstChild("AISlopInventoryModal")
	if existing then
		existing:Destroy()
	end

	modalGui = Instance.new("ScreenGui")
	modalGui.Name = "AISlopInventoryModal"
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
	sheet.Size = UDim2.fromOffset(680, 456)
	sheet.BackgroundColor3 = Color3.fromHex("#141923")
	sheet.Active = true
	addCorner(sheet, 12)
	addStroke(sheet, "#FF4FD8", 2)
	sheet.Parent = modalGui

	local sizeCap = Instance.new("UISizeConstraint")
	sizeCap.MinSize = Vector2.new(320, 300)
	sizeCap.MaxSize = Vector2.new(760, 520)
	sizeCap.Parent = sheet

	local sheetPad = Instance.new("UIPadding")
	sheetPad.PaddingTop = UDim.new(0, 12)
	sheetPad.PaddingBottom = UDim.new(0, 12)
	sheetPad.PaddingLeft = UDim.new(0, 14)
	sheetPad.PaddingRight = UDim.new(0, 14)
	sheetPad.Parent = sheet

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 44)
	header.BackgroundTransparency = 1
	header.Parent = sheet

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "TitleLabel"
	titleLbl.Size = UDim2.fromOffset(180, 34)
	titleLbl.Position = UDim2.fromOffset(0, 5)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBlack
	titleLbl.Text = "INVENTORY"
	titleLbl.TextColor3 = Color3.fromHex("#FF4FD8")
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextScaled = true
	addTextConstraint(titleLbl, 16, 24)
	titleLbl.Parent = header

	countPill = Instance.new("TextLabel")
	countPill.Name = "ItemCountPill"
	countPill.AnchorPoint = Vector2.new(1, 0.5)
	countPill.Position = UDim2.new(1, -46, 0.5, 0)
	countPill.Size = UDim2.fromOffset(146, 30)
	countPill.BackgroundColor3 = Color3.fromHex("#1E2636")
	countPill.Font = Enum.Font.GothamBold
	countPill.Text = "0 Items Stored"
	countPill.TextColor3 = Color3.fromHex("#FFD147")
	countPill.TextScaled = true
	addCorner(countPill, 8)
	addStroke(countPill, "#2B364C", 1.5)
	addTextConstraint(countPill, 10, 14)
	countPill.Parent = header

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseButton"
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.new(1, 0, 0.5, 0)
	closeBtn.Size = UDim2.fromOffset(38, 38)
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

	local tabBar = Instance.new("Frame")
	tabBar.Name = "TabBar"
	tabBar.Position = UDim2.fromOffset(0, 52)
	tabBar.Size = UDim2.new(1, 0, 0, 36)
	tabBar.BackgroundTransparency = 1
	tabBar.Parent = sheet

	for idx, info in TABS do
		local btn = Instance.new("TextButton")
		btn.Name = "Tab_" .. info.Id
		btn.Position = UDim2.new((idx - 1) / #TABS, 3, 0, 0)
		btn.Size = UDim2.new(1 / #TABS, -6, 1, 0)
		btn.BackgroundColor3 = Color3.fromHex("#171F2E")
		btn.AutoButtonColor = false
		btn.Font = Enum.Font.GothamBold
		btn.Text = info.Label
		btn.TextColor3 = Color3.fromHex("#CBD5E1")
		btn.TextScaled = true
		addCorner(btn, 8)
		local stroke = addStroke(btn, "#2B364C", 1.4)
		addTextConstraint(btn, 10, 14)
		btn.Parent = tabBar

		tabButtons[info.Id] = {
			Id = info.Id,
			Button = btn,
			Stroke = stroke,
			AccentHex = info.AccentHex,
		}
		btn.Activated:Connect(function()
			if activeTab ~= info.Id then
				activeTab = info.Id
				renderItems(true)
			end
		end)
	end

	partFilterBar = Instance.new("Frame")
	partFilterBar.Name = "PartFilterBar"
	partFilterBar.Position = UDim2.fromOffset(0, 94)
	partFilterBar.Size = UDim2.new(1, 0, 0, 32)
	partFilterBar.BackgroundTransparency = 1
	partFilterBar.Visible = false
	partFilterBar.Parent = sheet

	for idx, fInfo in PART_FILTERS do
		local fBtn = Instance.new("TextButton")
		fBtn.Name = "Filter_" .. fInfo.Key
		fBtn.Position = UDim2.new((idx - 1) / #PART_FILTERS, 2, 0, 0)
		fBtn.Size = UDim2.new(1 / #PART_FILTERS, -4, 1, 0)
		fBtn.BackgroundColor3 = Color3.fromHex("#192233")
		fBtn.AutoButtonColor = false
		fBtn.Font = Enum.Font.GothamBold
		fBtn.Text = fInfo.Label
		fBtn.TextColor3 = Color3.fromHex("#94A3B8")
		fBtn.TextScaled = true
		addCorner(fBtn, 7)
		local fStroke = addStroke(fBtn, "#2B364C", 1.2)
		addTextConstraint(fBtn, 9, 13)
		fBtn.Parent = partFilterBar

		filterButtons[fInfo.Key] = {
			Key = fInfo.Key,
			Button = fBtn,
			Stroke = fStroke,
		}
		fBtn.Activated:Connect(function()
			if activePartFilter ~= fInfo.Key then
				activePartFilter = fInfo.Key
				renderItems(true)
			end
		end)
	end

	itemsScroll = Instance.new("ScrollingFrame")
	itemsScroll.Name = "ItemsScroll"
	itemsScroll.Position = UDim2.fromOffset(0, 96)
	itemsScroll.Size = UDim2.new(1, 0, 1, -96)
	itemsScroll.BackgroundTransparency = 1
	itemsScroll.BorderSizePixel = 0
	itemsScroll.ScrollBarThickness = 5
	itemsScroll.ScrollBarImageColor3 = Color3.fromHex("#FF4FD8")
	itemsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	itemsScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	itemsScroll.Parent = sheet

	gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellPadding = UDim2.fromOffset(10, 10)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = itemsScroll

	emptyLabel = Instance.new("TextLabel")
	emptyLabel.Name = "EmptyLabel"
	emptyLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	emptyLabel.Position = UDim2.fromScale(0.5, 0.55)
	emptyLabel.Size = UDim2.new(0.86, 0, 0, 64)
	emptyLabel.BackgroundTransparency = 1
	emptyLabel.Font = Enum.Font.GothamMedium
	emptyLabel.Text = "Your bag is empty"
	emptyLabel.TextColor3 = Color3.fromHex("#94A3B8")
	emptyLabel.TextWrapped = true
	emptyLabel.TextScaled = true
	emptyLabel.Visible = false
	addTextConstraint(emptyLabel, 12, 17)
	emptyLabel.Parent = sheet

	scrim.Activated:Connect(InventoryController.Close)
	closeBtn.Activated:Connect(InventoryController.Close)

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

return InventoryController
