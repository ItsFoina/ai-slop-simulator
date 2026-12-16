--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local PCPartCatalog = require(Shared:WaitForChild("PCPartCatalog"))
local WorkerConfig = require(Shared:WaitForChild("WorkerConfig"))
local PotionConfig = require(Shared:WaitForChild("PotionConfig"))
local SkillTreeConfig = require(Shared:WaitForChild("SkillTreeConfig"))
local ShopShowcaseBuilder = require(Shared:WaitForChild("ShopShowcaseBuilder"))

local ShopShowcaseCamera = require(script.Parent:WaitForChild("ShopShowcaseCamera"))

local ShopShowcaseUI = {}

export type StationKind = ShopShowcaseCamera.StationKind

export type ShowcaseCallbacks = {
	OnBuyItem: (itemId: string) -> { [string]: any },
	OnBuyPCPart: ((partId: string) -> { [string]: any })?,
	OnHireWorker: (roleId: string) -> { [string]: any },
	OnBuyPotion: ((potionId: string) -> { [string]: any })?,
	OnPlaceNow: (itemId: string) -> (),
	OnOpenChanged: ((isOpen: boolean) -> ())?,
}

type CategoryDef = {
	Key: string,
	Label: string,
	AccentHex: string,
}

type ShowcaseEntry = {
	Kind: StationKind,
	Id: string,
	Name: string,
	TierText: string,
	StatText: string,
	DescText: string,
	Price: number,
	AccentHex: string,
	PartDef: PCPartCatalog.PCPartDef?,
	ServerDef: ItemCatalog.ItemDefinition?,
	WorkerDef: WorkerConfig.WorkerRoleDef?,
	PotionDef: PotionConfig.PotionDef?,
}

local CATEGORIES_BY_STATION: { [StationKind]: { CategoryDef } } = {
	PCParts = {
		{ Key = "Case", Label = "Case", AccentHex = "#38E8FF" },
		{ Key = "Motherboard", Label = "Mobo", AccentHex = "#38E8FF" },
		{ Key = "CPU", Label = "CPU", AccentHex = "#38E8FF" },
		{ Key = "VGA", Label = "VGA", AccentHex = "#38E8FF" },
		{ Key = "RAM", Label = "RAM", AccentHex = "#38E8FF" },
		{ Key = "PSU", Label = "PSU", AccentHex = "#38E8FF" },
	},
	Servers = {
		{ Key = "Low", Label = "T1-T5", AccentHex = "#39FF88" },
		{ Key = "Mid", Label = "T6-T10", AccentHex = "#38E8FF" },
		{ Key = "High", Label = "T11-T15", AccentHex = "#FF4FD8" },
	},
	Workers = {
		{ Key = "All", Label = "All", AccentHex = "#FFD147" },
		{ Key = "PC", Label = "Office", AccentHex = "#38E8FF" },
		{ Key = "Patrol", Label = "Patrol", AccentHex = "#39FF88" },
	},
	Potions = {
		{ Key = "All", Label = "All", AccentHex = "#FF4FD8" },
		{ Key = "Cash", Label = "Cash", AccentHex = "#39FF88" },
		{ Key = "Slop", Label = "Slop", AccentHex = "#38E8FF" },
		{ Key = "SpeedMaker", Label = "Speed", AccentHex = "#FFD147" },
		{ Key = "Luck", Label = "Luck", AccentHex = "#FF4FD8" },
	},
}

local STATION_TITLES: { [StationKind]: { Title: string, AccentHex: string } } = {
	PCParts = { Title = "PC PARTS STORE", AccentHex = "#38E8FF" },
	Servers = { Title = "SERVER STORE", AccentHex = "#39FF88" },
	Workers = { Title = "HIRE STAFF", AccentHex = "#FFD147" },
	Potions = { Title = "POTION LAB", AccentHex = "#FF4FD8" },
}

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local modalGui: ScreenGui
local headerPill: Frame
local headerStroke: UIStroke
local stationTitleLabel: TextLabel
local hintLabel: TextLabel

local topRightBar: Frame
local cashBadgeLabel: TextLabel
local rosterBadgeFrame: Frame
local rosterBadgeLabel: TextLabel
local exitButton: TextButton

local categoryMenu: Frame
local categoryStroke: UIStroke
local categoryButtons: { { Def: CategoryDef, Button: TextButton, Stroke: UIStroke } } = {}

local prevButton: TextButton
local prevStroke: UIStroke
local nextButton: TextButton
local nextStroke: UIStroke

local itemDock: Frame
local dockStroke: UIStroke
local tierPill: TextLabel
local titleLabel: TextLabel
local ownedLabel: TextLabel
local statLabel: TextLabel
local descLabel: TextLabel
local buyButton: TextButton
local buyStroke: UIStroke
local buyButtonScale: UIScale
local placeButton: TextButton

local feedbackBanner: Frame
local feedbackStroke: UIStroke
local feedbackLabel: TextLabel
local feedbackScale: UIScale

local callbacks: ShowcaseCallbacks? = nil
local currentState: { [string]: any }? = nil
local activeStation: StationKind? = nil
local activeCategory = "Case"
local currentEntries: { ShowcaseEntry } = {}
local currentIndex = 1
local actionInFlight = false
local isOpen = false
local feedbackToken = 0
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

local function countWorkers(): (number, { [string]: number })
	local total = 0
	local byRole: { [string]: number } = {}
	if currentState and typeof(currentState.Workers) == "table" then
		for _, rec in currentState.Workers do
			if typeof(rec) == "table" and typeof(rec.RoleId) == "string" then
				total += 1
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
	local skillLevels = if currentState and typeof(currentState.SkillLevels) == "table"
		then currentState.SkillLevels
		else nil
	return SkillTreeConfig.GetMaxWorkers(skillLevels)
end

local function getOwnedCount(entry: ShowcaseEntry): number
	if not currentState then
		return 0
	end
	if entry.Kind == "PCParts" then
		local inv = currentState.PartInventory
		return if typeof(inv) == "table" and typeof(inv[entry.Id]) == "number" then math.floor(inv[entry.Id]) else 0
	elseif entry.Kind == "Servers" then
		local inv = currentState.Inventory
		return if typeof(inv) == "table" and typeof(inv[entry.Id]) == "number" then math.floor(inv[entry.Id]) else 0
	elseif entry.Kind == "Workers" then
		local _, byRole = countWorkers()
		return byRole[entry.Id] or 0
	elseif entry.Kind == "Potions" then
		local inv = currentState.PotionInventory
		return if typeof(inv) == "table" and typeof(inv[entry.Id]) == "number" then math.floor(inv[entry.Id]) else 0
	end
	return 0
end

local function buildEntries(station: StationKind, categoryKey: string): { ShowcaseEntry }
	local out: { ShowcaseEntry } = {}
	if station == "PCParts" then
		for _, def in PCPartCatalog.GetByCategory(categoryKey :: PCPartCatalog.PartCategory) do
			table.insert(out, {
				Kind = "PCParts",
				Id = def.Id,
				Name = def.Name,
				TierText = "T" .. tostring(def.Tier),
				StatText = def.StatLabel .. " • " .. tostring(def.Watts) .. "W",
				DescText = PCPartCatalog.CategoryLabels[def.Category] .. " Component • Tier " .. tostring(def.Tier),
				Price = def.Price,
				AccentHex = def.AccentHex,
				PartDef = def,
			})
		end
	elseif station == "Servers" then
		for _, def in ItemCatalog.GetByCategory("Servers") do
			local order = def.Order or 1
			local match = if categoryKey == "Low"
				then order <= 5
				elseif categoryKey == "Mid" then (order >= 6 and order <= 10)
				else order >= 11
			if match then
				table.insert(out, {
					Kind = "Servers",
					Id = def.Id,
					Name = def.Name,
					TierText = "T" .. tostring(order),
					StatText = def.StatLabel,
					DescText = "Global office boost when placed on center server slots",
					Price = def.Price,
					AccentHex = def.AccentHex,
					ServerDef = def,
				})
			end
		end
	elseif station == "Workers" then
		for _, roleDef in WorkerConfig.GetSortedRoles() do
			local isRoam = roleDef.JobType ~= "PC"
			local match = (categoryKey == "All")
				or (categoryKey == "PC" and not isRoam)
				or (categoryKey == "Patrol" and isRoam)
			if match then
				local statText = if not isRoam
					then string.format("%.2gx Auto • +%.0f%%/lv", roleDef.BaseMultiplier, roleDef.SkillBonusPerLevel * 100)
					else string.format("%.1fs Fix • Patrols Office", roleDef.BaseRepairSeconds or 3.0)
				local descText = roleDef.Description or "Automates custom PC Slop production"
				table.insert(out, {
					Kind = "Workers",
					Id = roleDef.Id,
					Name = roleDef.Name,
					TierText = roleDef.IconText,
					StatText = statText,
					DescText = descText,
					Price = roleDef.HirePrice,
					AccentHex = roleDef.AccentHex,
					WorkerDef = roleDef,
				})
			end
		end
	elseif station == "Potions" then
		local list = if categoryKey == "All"
			then PotionConfig.GetAll()
			else PotionConfig.GetByBoostType(categoryKey :: PotionConfig.BoostType)
		for _, def in list do
			table.insert(out, {
				Kind = "Potions",
				Id = def.Id,
				Name = def.Name,
				TierText = "T" .. tostring(def.Tier),
				StatText = def.StatLabel .. " • " .. PotionConfig.FormatDuration(def.DurationSeconds),
				DescText = def.Description,
				Price = def.Price,
				AccentHex = def.AccentHex,
				PotionDef = def,
			})
		end
	end
	return out
end

local function refreshDeviceAndLayout()
	if not modalGui or not headerPill or not topRightBar or not categoryMenu or not itemDock then
		return
	end
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local compact = vp.X < 760

	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		hintLabel.Text = "Drag to spin • [A]/[D] browse"
		exitButton.Text = "EXIT [Esc]"
	else
		hintLabel.Text = "Drag to spin • Tap arrows"
		exitButton.Text = "EXIT"
	end

	headerPill.Position = if compact then UDim2.fromOffset(10, 10) else UDim2.fromOffset(16, 14)
	headerPill.Size = if compact then UDim2.fromOffset(186, 46) else UDim2.fromOffset(252, 52)
	topRightBar.Position = if compact then UDim2.new(1, -10, 0, 10) else UDim2.new(1, -16, 0, 14)

	local menuW = if compact then 88 else 112
	local catCount = math.max(1, #categoryButtons)
	local catH = catCount * 38 + (catCount - 1) * 6 + 16
	categoryMenu.Position = if compact then UDim2.new(0, 10, 0.5, -24) else UDim2.new(0, 14, 0.5, -24)
	categoryMenu.Size = UDim2.fromOffset(menuW, catH)

	local arrowSz = if compact then 46 else 54
	prevButton.Size = UDim2.fromOffset(arrowSz, arrowSz)
	nextButton.Size = UDim2.fromOffset(arrowSz, arrowSz)
	prevButton.Position = if compact then UDim2.new(0, 106, 0.5, -24) else UDim2.new(0, 140, 0.5, -24)
	nextButton.Position = if compact then UDim2.new(1, -10, 0.5, -24) else UDim2.new(1, -18, 0.5, -24)

	itemDock.Size = if compact then UDim2.new(0.94, 0, 0, 124) else UDim2.fromOffset(448, 124)
	itemDock.Position = if compact then UDim2.new(0.5, 0, 1, -10) else UDim2.new(0.5, 0, 1, -14)

	if feedbackBanner then
		feedbackBanner.Size = if compact then UDim2.new(0.86, 0, 0, 32) else UDim2.fromOffset(320, 34)
		feedbackBanner.Position = UDim2.new(0.5, 0, 1, if compact then -140 else -148)
	end
end

local function refreshPurchaseBarOnly()
	if not isOpen or #currentEntries == 0 then
		return
	end
	local cash = if currentState and typeof(currentState.Cash) == "number" then currentState.Cash else 0
	cashBadgeLabel.Text = ItemCatalog.FormatNumber(cash) .. " Cash"

	local isWorkers = (activeStation == "Workers")
	rosterBadgeFrame.Visible = isWorkers
	if isWorkers then
		local total = countWorkers()
		rosterBadgeLabel.Text = string.format("Staff: %d / %d", total, getMaxWorkers())
	end

	local entry = currentEntries[currentIndex]
	if not entry then
		return
	end

	local owned = getOwnedCount(entry)
	if entry.Kind == "Potions" then
		ownedLabel.Text = "In Bag: x" .. tostring(owned)
	elseif entry.Kind == "Workers" then
		ownedLabel.Text = "Hired: " .. tostring(owned)
	else
		ownedLabel.Text = "Owned: x" .. tostring(owned)
	end

	local showPlace = (entry.Kind == "Servers" and owned > 0)
	placeButton.Visible = showPlace
	buyButton.Size = if showPlace then UDim2.new(1, -108, 0, 38) else UDim2.new(1, 0, 0, 38)

	local maxWorkers = getMaxWorkers()
	local totalWorkers = countWorkers()
	local capFull = (entry.Kind == "Workers" and totalWorkers >= maxWorkers)
	local canAfford = cash >= entry.Price

	if capFull then
		buyButton.BackgroundColor3 = Color3.fromHex("#273145")
		buyButton.TextColor3 = Color3.fromHex("#FFD147")
		buyButton.Text = if maxWorkers < WorkerConfig.MaxRosterSize then "CAP FULL (SKILLS)" else "ROSTER FULL"
		buyStroke.Color = Color3.fromHex("#475569")
	elseif canAfford then
		local verb = if entry.Kind == "Workers" then "HIRE $" else "BUY $"
		buyButton.BackgroundColor3 = Color3.fromHex(entry.AccentHex)
		buyButton.TextColor3 = Color3.fromHex("#0F172A")
		buyButton.Text = verb .. ItemCatalog.FormatNumber(entry.Price)
		buyStroke.Color = Color3.fromHex("#FFFFFF")
	else
		local verb = if entry.Kind == "Workers" then "HIRE $" else "BUY $"
		buyButton.BackgroundColor3 = Color3.fromHex("#171F2E")
		buyButton.TextColor3 = Color3.fromHex("#FF5A5F")
		buyButton.Text = verb .. ItemCatalog.FormatNumber(entry.Price)
		buyStroke.Color = Color3.fromHex("#FF5A5F")
	end
end

local function refreshCategoryHighlights()
	for _, ref in categoryButtons do
		local selected = (ref.Def.Key == activeCategory)
		ref.Button.BackgroundColor3 = if selected then Color3.fromHex("#1F2A3E") else Color3.fromHex("#171F2E")
		ref.Button.TextColor3 = if selected then Color3.fromHex(ref.Def.AccentHex) else Color3.fromHex("#CBD5E1")
		ref.Stroke.Color = if selected then Color3.fromHex(ref.Def.AccentHex) else Color3.fromHex("#2B364C")
		ref.Stroke.Thickness = if selected then 2 else 1.4
	end
end

local function showCurrentEntry(rebuildPreview: boolean)
	if not isOpen or #currentEntries == 0 then
		return
	end
	if currentIndex < 1 then
		currentIndex = #currentEntries
	elseif currentIndex > #currentEntries then
		currentIndex = 1
	end

	local entry = currentEntries[currentIndex]
	tierPill.Text = string.format("%s • %d / %d", entry.TierText, currentIndex, #currentEntries)
	tierPill.TextColor3 = Color3.fromHex(entry.AccentHex)
	titleLabel.Text = entry.Name
	statLabel.Text = entry.StatText
	statLabel.TextColor3 = Color3.fromHex(entry.AccentHex)
	descLabel.Text = entry.DescText

	dockStroke.Color = Color3.fromHex(entry.AccentHex)
	prevStroke.Color = Color3.fromHex(entry.AccentHex)
	nextStroke.Color = Color3.fromHex(entry.AccentHex)

	refreshPurchaseBarOnly()

	if rebuildPreview then
		local model: Model? = nil
		if entry.Kind == "PCParts" and entry.PartDef then
			model = ShopShowcaseBuilder.BuildPCPartModel(entry.PartDef)
		elseif entry.Kind == "Servers" and entry.ServerDef then
			model = ShopShowcaseBuilder.BuildServerModel(entry.ServerDef)
		elseif entry.Kind == "Workers" and entry.WorkerDef then
			model = ShopShowcaseBuilder.BuildWorkerModel(entry.WorkerDef)
		elseif entry.Kind == "Potions" and entry.PotionDef then
			model = ShopShowcaseBuilder.BuildPotionModel(entry.PotionDef)
		end
		ShopShowcaseCamera.SetPreviewModel(model, entry.AccentHex)
	end
end

local function selectCategory(categoryKey: string)
	if not activeStation then
		return
	end
	activeCategory = categoryKey
	currentEntries = buildEntries(activeStation, activeCategory)
	currentIndex = 1
	refreshCategoryHighlights()
	showCurrentEntry(true)
end

local function rebuildCategoryButtons(station: StationKind)
	for _, ch in categoryMenu:GetChildren() do
		if ch:IsA("TextButton") then
			ch:Destroy()
		end
	end
	table.clear(categoryButtons)

	local defs = CATEGORIES_BY_STATION[station] or {}
	local count = math.max(1, #defs)
	local totalH = count * 38 + (count - 1) * 6 + 16
	local cam = Workspace.CurrentCamera
	local compact = if cam then cam.ViewportSize.X < 760 else false
	categoryMenu.Size = UDim2.fromOffset(if compact then 88 else 112, totalH)

	for idx, def in defs do
		local btn = Instance.new("TextButton")
		btn.Name = "Cat_" .. def.Key
		btn.LayoutOrder = idx
		btn.Size = UDim2.new(1, 0, 0, 38)
		btn.BackgroundColor3 = Color3.fromHex("#171F2E")
		btn.AutoButtonColor = false
		btn.Font = Enum.Font.GothamBold
		btn.Text = def.Label
		btn.TextColor3 = Color3.fromHex("#CBD5E1")
		btn.TextScaled = true
		addCorner(btn, 9)
		local stroke = addStroke(btn, "#2B364C", 1.4)
		addTextConstraint(btn, 11, 15)
		btn.Parent = categoryMenu

		table.insert(categoryButtons, {
			Def = def,
			Button = btn,
			Stroke = stroke,
		})

		btn.Activated:Connect(function()
			selectCategory(def.Key)
		end)
	end
end

local function stepIndex(delta: number)
	if not isOpen or #currentEntries <= 1 then
		return
	end
	currentIndex += delta
	if currentIndex < 1 then
		currentIndex = #currentEntries
	elseif currentIndex > #currentEntries then
		currentIndex = 1
	end
	showCurrentEntry(true)
end

local function showFeedback(message: string, isError: boolean)
	if not feedbackBanner or not feedbackStroke or not feedbackLabel or not feedbackScale then
		return
	end
	feedbackToken += 1
	local myToken = feedbackToken
	local hex = if isError then "#FF5A5F" else "#39FF88"
	feedbackStroke.Color = Color3.fromHex(hex)
	feedbackLabel.TextColor3 = Color3.fromHex(hex)
	feedbackLabel.Text = message
	feedbackScale.Scale = 0.85
	feedbackBanner.Visible = true
	TweenService:Create(feedbackScale, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1,
	}):Play()

	task.delay(1.8, function()
		if feedbackToken == myToken and feedbackBanner and feedbackBanner.Parent then
			feedbackBanner.Visible = false
		end
	end)
end

local function shakeBuyButton()
	if not buyButton then
		return
	end
	task.spawn(function()
		for _, offset in { -6, 6, -4, 4, 0 } do
			if not buyButton or not buyButton.Parent then
				return
			end
			buyButton.Position = UDim2.new(0, offset, 1, 0)
			task.wait(0.036)
		end
		if buyButton and buyButton.Parent then
			buyButton.Position = UDim2.new(0, 0, 1, 0)
		end
	end)
end

local function handleBuyActivated()
	if not isOpen or actionInFlight or not callbacks or #currentEntries == 0 then
		return
	end
	local entry = currentEntries[currentIndex]
	if not entry then
		return
	end

	actionInFlight = true
	local res: { [string]: any }? = nil
	if entry.Kind == "PCParts" and callbacks.OnBuyPCPart then
		res = callbacks.OnBuyPCPart(entry.Id)
	elseif entry.Kind == "Servers" then
		res = callbacks.OnBuyItem(entry.Id)
	elseif entry.Kind == "Workers" then
		res = callbacks.OnHireWorker(entry.Id)
	elseif entry.Kind == "Potions" and callbacks.OnBuyPotion then
		res = callbacks.OnBuyPotion(entry.Id)
	end
	actionInFlight = false
	refreshPurchaseBarOnly()

	if typeof(res) == "table" and res.Success == true then
		local msg: string
		if entry.Kind == "Workers" then
			if typeof(res.Worker) == "table" and res.Worker.Name then
				msg = "Hired " .. tostring(res.Worker.Name) .. " (" .. entry.Name .. ")!"
			else
				msg = "Hired " .. entry.Name .. "!"
			end
		else
			msg = "Bought " .. entry.Name .. "!"
		end
		showFeedback(msg, false)
		ShopShowcaseCamera.PlayPurchaseCelebrate()
		if buyButtonScale then
			buyButtonScale.Scale = 1.05
			TweenService:Create(buyButtonScale, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Scale = 1,
			}):Play()
		end
	else
		local errMsg = if typeof(res) == "table" and res.Message
			then tostring(res.Message)
			else "Could not complete purchase"
		showFeedback(errMsg, true)
		shakeBuyButton()
	end
end

local function buildUI()
	local old = playerGui:FindFirstChild("AISlopShopShowcase")
	if old then
		old:Destroy()
	end

	modalGui = Instance.new("ScreenGui")
	modalGui.Name = "AISlopShopShowcase"
	modalGui.ResetOnSpawn = false
	modalGui.IgnoreGuiInset = false
	modalGui.DisplayOrder = 22
	modalGui.Enabled = false
	modalGui.Parent = playerGui

	-- Top-Left Header Pill
	headerPill = Instance.new("Frame")
	headerPill.Name = "HeaderPill"
	headerPill.Position = UDim2.fromOffset(16, 14)
	headerPill.Size = UDim2.fromOffset(252, 52)
	headerPill.BackgroundColor3 = Color3.fromHex("#111722")
	headerPill.BackgroundTransparency = 0.08
	addCorner(headerPill, 12)
	headerStroke = addStroke(headerPill, "#38E8FF", 1.8)
	headerPill.Parent = modalGui

	stationTitleLabel = Instance.new("TextLabel")
	stationTitleLabel.Name = "StationTitle"
	stationTitleLabel.Position = UDim2.fromOffset(12, 5)
	stationTitleLabel.Size = UDim2.new(1, -24, 0, 24)
	stationTitleLabel.BackgroundTransparency = 1
	stationTitleLabel.Font = Enum.Font.GothamBlack
	stationTitleLabel.Text = "PC PARTS STORE"
	stationTitleLabel.TextColor3 = Color3.fromHex("#FFFFFF")
	stationTitleLabel.TextXAlignment = Enum.TextXAlignment.Left
	stationTitleLabel.TextScaled = true
	addTextConstraint(stationTitleLabel, 13, 19)
	stationTitleLabel.Parent = headerPill

	hintLabel = Instance.new("TextLabel")
	hintLabel.Name = "HintLabel"
	hintLabel.Position = UDim2.fromOffset(12, 29)
	hintLabel.Size = UDim2.new(1, -24, 0, 18)
	hintLabel.BackgroundTransparency = 1
	hintLabel.Font = Enum.Font.Gotham
	hintLabel.Text = "Drag to spin • [A]/[D] browse"
	hintLabel.TextColor3 = Color3.fromHex("#94A3B8")
	hintLabel.TextXAlignment = Enum.TextXAlignment.Left
	hintLabel.TextScaled = true
	addTextConstraint(hintLabel, 9, 13)
	hintLabel.Parent = headerPill

	-- Top-Right Cash, Roster & Exit Bar
	topRightBar = Instance.new("Frame")
	topRightBar.Name = "TopRightBar"
	topRightBar.AnchorPoint = Vector2.new(1, 0)
	topRightBar.Position = UDim2.new(1, -16, 0, 14)
	topRightBar.Size = UDim2.fromOffset(410, 40)
	topRightBar.BackgroundTransparency = 1
	topRightBar.Parent = modalGui

	local topRightLayout = Instance.new("UIListLayout")
	topRightLayout.FillDirection = Enum.FillDirection.Horizontal
	topRightLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	topRightLayout.Padding = UDim.new(0, 8)
	topRightLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topRightLayout.Parent = topRightBar

	rosterBadgeFrame = Instance.new("Frame")
	rosterBadgeFrame.Name = "RosterBadge"
	rosterBadgeFrame.LayoutOrder = 1
	rosterBadgeFrame.Size = UDim2.fromOffset(122, 38)
	rosterBadgeFrame.BackgroundColor3 = Color3.fromHex("#111722")
	rosterBadgeFrame.BackgroundTransparency = 0.08
	rosterBadgeFrame.Visible = false
	addCorner(rosterBadgeFrame, 10)
	addStroke(rosterBadgeFrame, "#FFD147", 1.6)
	rosterBadgeFrame.Parent = topRightBar

	rosterBadgeLabel = Instance.new("TextLabel")
	rosterBadgeLabel.Name = "RosterLabel"
	rosterBadgeLabel.Size = UDim2.new(1, -12, 1, -4)
	rosterBadgeLabel.Position = UDim2.fromOffset(6, 2)
	rosterBadgeLabel.BackgroundTransparency = 1
	rosterBadgeLabel.Font = Enum.Font.GothamBold
	rosterBadgeLabel.Text = "Staff: 0 / 2"
	rosterBadgeLabel.TextColor3 = Color3.fromHex("#FFD147")
	rosterBadgeLabel.TextScaled = true
	addTextConstraint(rosterBadgeLabel, 11, 15)
	rosterBadgeLabel.Parent = rosterBadgeFrame

	local cashFrame = Instance.new("Frame")
	cashFrame.Name = "CashBadge"
	cashFrame.LayoutOrder = 2
	cashFrame.Size = UDim2.fromOffset(162, 38)
	cashFrame.BackgroundColor3 = Color3.fromHex("#111722")
	cashFrame.BackgroundTransparency = 0.08
	addCorner(cashFrame, 10)
	addStroke(cashFrame, "#39FF88", 1.6)
	cashFrame.Parent = topRightBar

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

	exitButton = Instance.new("TextButton")
	exitButton.Name = "ExitButton"
	exitButton.LayoutOrder = 3
	exitButton.Size = UDim2.fromOffset(98, 38)
	exitButton.BackgroundColor3 = Color3.fromHex("#1E2636")
	exitButton.AutoButtonColor = false
	exitButton.Font = Enum.Font.GothamBlack
	exitButton.Text = "EXIT [Esc]"
	exitButton.TextColor3 = Color3.fromHex("#FFFFFF")
	exitButton.TextScaled = true
	addCorner(exitButton, 10)
	addStroke(exitButton, "#EF4444", 1.8)
	addTextConstraint(exitButton, 11, 15)
	exitButton.Parent = topRightBar
	exitButton.Activated:Connect(function()
		ShopShowcaseUI.Close()
	end)

	-- Left Side Category Menu
	categoryMenu = Instance.new("Frame")
	categoryMenu.Name = "CategoryMenu"
	categoryMenu.AnchorPoint = Vector2.new(0, 0.5)
	categoryMenu.Position = UDim2.new(0, 14, 0.5, -24)
	categoryMenu.Size = UDim2.fromOffset(112, 240)
	categoryMenu.BackgroundColor3 = Color3.fromHex("#111722")
	categoryMenu.BackgroundTransparency = 0.1
	addCorner(categoryMenu, 12)
	categoryStroke = addStroke(categoryMenu, "#2B364C", 1.6)
	categoryMenu.Parent = modalGui

	local catPad = Instance.new("UIPadding")
	catPad.PaddingTop = UDim.new(0, 8)
	catPad.PaddingBottom = UDim.new(0, 8)
	catPad.PaddingLeft = UDim.new(0, 8)
	catPad.PaddingRight = UDim.new(0, 8)
	catPad.Parent = categoryMenu

	local catLayout = Instance.new("UIListLayout")
	catLayout.Padding = UDim.new(0, 6)
	catLayout.SortOrder = Enum.SortOrder.LayoutOrder
	catLayout.Parent = categoryMenu

	-- Left & Right Carousel Arrow Buttons
	prevButton = Instance.new("TextButton")
	prevButton.Name = "PrevButton"
	prevButton.AnchorPoint = Vector2.new(0, 0.5)
	prevButton.Position = UDim2.new(0, 140, 0.5, -24)
	prevButton.Size = UDim2.fromOffset(54, 54)
	prevButton.BackgroundColor3 = Color3.fromHex("#141923")
	prevButton.BackgroundTransparency = 0.1
	prevButton.AutoButtonColor = false
	prevButton.Font = Enum.Font.GothamBlack
	prevButton.Text = "<"
	prevButton.TextColor3 = Color3.fromHex("#FFFFFF")
	prevButton.TextScaled = true
	addCorner(prevButton, 14)
	prevStroke = addStroke(prevButton, "#38E8FF", 2)
	addTextConstraint(prevButton, 18, 28)
	prevButton.Parent = modalGui
	prevButton.Activated:Connect(function()
		stepIndex(-1)
	end)

	nextButton = Instance.new("TextButton")
	nextButton.Name = "NextButton"
	nextButton.AnchorPoint = Vector2.new(1, 0.5)
	nextButton.Position = UDim2.new(1, -18, 0.5, -24)
	nextButton.Size = UDim2.fromOffset(54, 54)
	nextButton.BackgroundColor3 = Color3.fromHex("#141923")
	nextButton.BackgroundTransparency = 0.1
	nextButton.AutoButtonColor = false
	nextButton.Font = Enum.Font.GothamBlack
	nextButton.Text = ">"
	nextButton.TextColor3 = Color3.fromHex("#FFFFFF")
	nextButton.TextScaled = true
	addCorner(nextButton, 14)
	nextStroke = addStroke(nextButton, "#38E8FF", 2)
	addTextConstraint(nextButton, 18, 28)
	nextButton.Parent = modalGui
	nextButton.Activated:Connect(function()
		stepIndex(1)
	end)

	-- Bottom Compact Info & Buy Dock
	itemDock = Instance.new("Frame")
	itemDock.Name = "ItemDock"
	itemDock.AnchorPoint = Vector2.new(0.5, 1)
	itemDock.Position = UDim2.new(0.5, 0, 1, -14)
	itemDock.Size = UDim2.fromOffset(448, 124)
	itemDock.BackgroundColor3 = Color3.fromHex("#111722")
	itemDock.BackgroundTransparency = 0.06
	addCorner(itemDock, 14)
	dockStroke = addStroke(itemDock, "#38E8FF", 2)
	itemDock.Parent = modalGui

	local dockPad = Instance.new("UIPadding")
	dockPad.PaddingTop = UDim.new(0, 10)
	dockPad.PaddingBottom = UDim.new(0, 10)
	dockPad.PaddingLeft = UDim.new(0, 14)
	dockPad.PaddingRight = UDim.new(0, 14)
	dockPad.Parent = itemDock

	tierPill = Instance.new("TextLabel")
	tierPill.Name = "TierPill"
	tierPill.Position = UDim2.fromOffset(0, 0)
	tierPill.Size = UDim2.fromOffset(90, 22)
	tierPill.BackgroundColor3 = Color3.fromHex("#1E2636")
	tierPill.Font = Enum.Font.GothamBlack
	tierPill.Text = "T1 • 1 / 15"
	tierPill.TextColor3 = Color3.fromHex("#38E8FF")
	tierPill.TextScaled = true
	addCorner(tierPill, 7)
	addTextConstraint(tierPill, 10, 13)
	tierPill.Parent = itemDock

	titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "TitleLabel"
	titleLabel.Position = UDim2.fromOffset(98, 0)
	titleLabel.Size = UDim2.new(1, -196, 0, 22)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.GothamBlack
	titleLabel.Text = "Item Name"
	titleLabel.TextColor3 = Color3.fromHex("#FFFFFF")
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.TextTruncate = Enum.TextTruncate.AtEnd
	titleLabel.TextScaled = true
	addTextConstraint(titleLabel, 12, 18)
	titleLabel.Parent = itemDock

	ownedLabel = Instance.new("TextLabel")
	ownedLabel.Name = "OwnedLabel"
	ownedLabel.AnchorPoint = Vector2.new(1, 0)
	ownedLabel.Position = UDim2.new(1, 0, 0, 0)
	ownedLabel.Size = UDim2.fromOffset(92, 22)
	ownedLabel.BackgroundColor3 = Color3.fromHex("#172030")
	ownedLabel.Font = Enum.Font.GothamBold
	ownedLabel.Text = "Owned: x0"
	ownedLabel.TextColor3 = Color3.fromHex("#CBD5E1")
	ownedLabel.TextScaled = true
	addCorner(ownedLabel, 7)
	addTextConstraint(ownedLabel, 10, 13)
	ownedLabel.Parent = itemDock

	statLabel = Instance.new("TextLabel")
	statLabel.Name = "StatLabel"
	statLabel.Position = UDim2.fromOffset(0, 26)
	statLabel.Size = UDim2.new(1, 0, 0, 20)
	statLabel.BackgroundTransparency = 1
	statLabel.Font = Enum.Font.GothamBold
	statLabel.Text = "+10/s"
	statLabel.TextColor3 = Color3.fromHex("#38E8FF")
	statLabel.TextXAlignment = Enum.TextXAlignment.Left
	statLabel.TextTruncate = Enum.TextTruncate.AtEnd
	statLabel.TextScaled = true
	addTextConstraint(statLabel, 10, 14)
	statLabel.Parent = itemDock

	descLabel = Instance.new("TextLabel")
	descLabel.Name = "DescLabel"
	descLabel.Position = UDim2.fromOffset(0, 46)
	descLabel.Size = UDim2.new(1, 0, 0, 16)
	descLabel.BackgroundTransparency = 1
	descLabel.Font = Enum.Font.Gotham
	descLabel.Text = "Component details"
	descLabel.TextColor3 = Color3.fromHex("#94A3B8")
	descLabel.TextXAlignment = Enum.TextXAlignment.Left
	descLabel.TextTruncate = Enum.TextTruncate.AtEnd
	descLabel.TextScaled = true
	addTextConstraint(descLabel, 9, 12)
	descLabel.Parent = itemDock

	buyButton = Instance.new("TextButton")
	buyButton.Name = "BuyButton"
	buyButton.AnchorPoint = Vector2.new(0, 1)
	buyButton.Position = UDim2.new(0, 0, 1, 0)
	buyButton.Size = UDim2.new(1, 0, 0, 38)
	buyButton.BackgroundColor3 = Color3.fromHex("#38E8FF")
	buyButton.AutoButtonColor = false
	buyButton.Font = Enum.Font.GothamBlack
	buyButton.Text = "BUY $500"
	buyButton.TextColor3 = Color3.fromHex("#0F172A")
	buyButton.TextScaled = true
	addCorner(buyButton, 10)
	buyStroke = addStroke(buyButton, "#FFFFFF", 1.4)
	addTextConstraint(buyButton, 12, 17)
	buyButton.Parent = itemDock
	buyButtonScale = Instance.new("UIScale")
	buyButtonScale.Scale = 1
	buyButtonScale.Parent = buyButton
	buyButton.Activated:Connect(handleBuyActivated)

	placeButton = Instance.new("TextButton")
	placeButton.Name = "PlaceButton"
	placeButton.AnchorPoint = Vector2.new(1, 1)
	placeButton.Position = UDim2.new(1, 0, 1, 0)
	placeButton.Size = UDim2.fromOffset(100, 38)
	placeButton.BackgroundColor3 = Color3.fromHex("#39FF88")
	placeButton.AutoButtonColor = false
	placeButton.Font = Enum.Font.GothamBlack
	placeButton.Text = "PLACE"
	placeButton.TextColor3 = Color3.fromHex("#0F172A")
	placeButton.TextScaled = true
	placeButton.Visible = false
	addCorner(placeButton, 10)
	addStroke(placeButton, "#FFFFFF", 1.4)
	addTextConstraint(placeButton, 12, 16)
	placeButton.Parent = itemDock
	placeButton.Activated:Connect(function()
		local entry = currentEntries[currentIndex]
		if not entry or not callbacks then
			return
		end
		ShopShowcaseUI.Close()
		callbacks.OnPlaceNow(entry.Id)
	end)

	-- Floating In-Showroom Purchase Feedback Banner
	feedbackBanner = Instance.new("Frame")
	feedbackBanner.Name = "FeedbackBanner"
	feedbackBanner.AnchorPoint = Vector2.new(0.5, 1)
	feedbackBanner.Position = UDim2.new(0.5, 0, 1, -148)
	feedbackBanner.Size = UDim2.fromOffset(320, 34)
	feedbackBanner.BackgroundColor3 = Color3.fromHex("#141923")
	feedbackBanner.BackgroundTransparency = 0.06
	feedbackBanner.Visible = false
	addCorner(feedbackBanner, 10)
	feedbackStroke = addStroke(feedbackBanner, "#39FF88", 1.8)
	feedbackBanner.Parent = modalGui

	feedbackScale = Instance.new("UIScale")
	feedbackScale.Scale = 1
	feedbackScale.Parent = feedbackBanner

	feedbackLabel = Instance.new("TextLabel")
	feedbackLabel.Name = "FeedbackLabel"
	feedbackLabel.Position = UDim2.fromOffset(10, 2)
	feedbackLabel.Size = UDim2.new(1, -20, 1, -4)
	feedbackLabel.BackgroundTransparency = 1
	feedbackLabel.Font = Enum.Font.GothamBlack
	feedbackLabel.Text = ""
	feedbackLabel.TextColor3 = Color3.fromHex("#39FF88")
	feedbackLabel.TextTruncate = Enum.TextTruncate.AtEnd
	feedbackLabel.TextScaled = true
	addTextConstraint(feedbackLabel, 11, 16)
	feedbackLabel.Parent = feedbackBanner
end

local function bindViewport()
	if viewportConn then
		viewportConn:Disconnect()
		viewportConn = nil
	end
	local cam = Workspace.CurrentCamera
	if cam then
		viewportConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(refreshDeviceAndLayout)
	end
	refreshDeviceAndLayout()
end

function ShopShowcaseUI.Init(showcaseCallbacks: ShowcaseCallbacks)
	callbacks = showcaseCallbacks
	buildUI()

	ShopShowcaseCamera.Init({
		OnExit = function()
			if isOpen then
				isOpen = false
				activeStation = nil
				if modalGui then
					modalGui.Enabled = false
				end
				if callbacks and callbacks.OnOpenChanged then
					callbacks.OnOpenChanged(false)
				end
			end
		end,
	})

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if not isOpen or gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Left or input.KeyCode == Enum.KeyCode.A then
			stepIndex(-1)
		elseif input.KeyCode == Enum.KeyCode.Right or input.KeyCode == Enum.KeyCode.D then
			stepIndex(1)
		elseif input.KeyCode == Enum.KeyCode.Escape then
			ShopShowcaseUI.Close()
		end
	end)

	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindViewport)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshDeviceAndLayout)
	bindViewport()
end

function ShopShowcaseUI.ApplyState(state: { [string]: any })
	if typeof(state) ~= "table" or state.Ready ~= true then
		return
	end
	currentState = state
	refreshPurchaseBarOnly()
end

function ShopShowcaseUI.Open(station: StationKind)
	if not modalGui then
		return
	end
	local titleInfo = STATION_TITLES[station]
	local catList = CATEGORIES_BY_STATION[station]
	if not titleInfo or not catList or #catList == 0 then
		return
	end

	if isOpen and activeStation == station then
		return
	end
	if isOpen then
		ShopShowcaseUI.Close()
	end

	if not ShopShowcaseCamera.Enter(station) then
		return
	end

	isOpen = true
	activeStation = station
	feedbackToken += 1
	if feedbackBanner then
		feedbackBanner.Visible = false
	end
	stationTitleLabel.Text = titleInfo.Title
	headerStroke.Color = Color3.fromHex(titleInfo.AccentHex)
	categoryStroke.Color = Color3.fromHex(titleInfo.AccentHex)

	rebuildCategoryButtons(station)
	refreshDeviceAndLayout()
	modalGui.Enabled = true
	if callbacks and callbacks.OnOpenChanged then
		callbacks.OnOpenChanged(true)
	end

	selectCategory(catList[1].Key)
end

function ShopShowcaseUI.Close()
	if not isOpen then
		if ShopShowcaseCamera.IsActive() then
			ShopShowcaseCamera.Exit()
		end
		return
	end
	isOpen = false
	activeStation = nil
	feedbackToken += 1
	if feedbackBanner then
		feedbackBanner.Visible = false
	end
	if modalGui then
		modalGui.Enabled = false
	end
	ShopShowcaseCamera.Exit()
	if callbacks and callbacks.OnOpenChanged then
		callbacks.OnOpenChanged(false)
	end
end

function ShopShowcaseUI.IsOpen(): boolean
	return isOpen
end

function ShopShowcaseUI.GetActiveStation(): StationKind?
	return activeStation
end

return ShopShowcaseUI
