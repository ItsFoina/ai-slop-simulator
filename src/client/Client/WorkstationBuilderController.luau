--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local PCPartCatalog = require(Shared:WaitForChild("PCPartCatalog"))
local PCVisualBuilder = require(Shared:WaitForChild("PCVisualBuilder"))

local WorkstationCameraController = require(script.Parent:WaitForChild("WorkstationCameraController"))
local PCNameModal = require(script.Parent:WaitForChild("PCNameModal"))

export type BuilderCallbacks = {
	OnInstallPart: (partId: string) -> { [string]: any },
	OnRemovePart: (category: PCPartCatalog.PartCategory) -> { [string]: any },
	OnFinishBuild: (customName: string?) -> { [string]: any },
	OnLoadPC: (pcId: string) -> { [string]: any },
}

type SlotRowRefs = {
	Btn: TextButton,
	Stroke: UIStroke,
	ValueLabel: TextLabel,
	RemoveBtn: TextButton,
}

local WorkstationBuilderController = {}

local callbacks: BuilderCallbacks? = nil
local currentState: { [string]: any }? = nil
local activePlot: Model? = nil
local isOpen = false
local busy = false
local leftTab: "Slots" | "MyPCs" = "Slots"
local selectedCategory: PCPartCatalog.PartCategory = "Case"

local builderRoot: Frame
local slotsPanel: Frame
local slotsTitle: TextLabel
local myPCsButton: TextButton
local slotsListFrame: Frame
local slotRowRefs: { [PCPartCatalog.PartCategory]: SlotRowRefs } = {}
local myPCsScroll: ScrollingFrame
local emptyMyPCsLabel: TextLabel

local pickerPanel: Frame
local pickerTitle: TextLabel
local partsScroll: ScrollingFrame
local emptyPartsLabel: TextLabel
local powerLabel: TextLabel
local powerBarFill: Frame
local outputLabel: TextLabel
local finishButton: TextButton
local finishStroke: UIStroke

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

local function getWorkbenchParts(): PCPartCatalog.PCBuildSlots
	if currentState and typeof(currentState.WorkbenchPC) == "table" and typeof(currentState.WorkbenchPC.Parts) == "table" then
		return currentState.WorkbenchPC.Parts :: PCPartCatalog.PCBuildSlots
	end
	return {}
end

local function isEditingExistingPC(): (boolean, string?)
	if currentState and typeof(currentState.WorkbenchPC) == "table" and typeof(currentState.WorkbenchPC.EditingPCId) == "string" then
		local nm = if typeof(currentState.WorkbenchPC.EditingName) == "string" then currentState.WorkbenchPC.EditingName else nil
		return true, nm
	end
	return false, nil
end

local function syncAssemblyModel()
	local plot = activePlot or WorkstationCameraController.GetActivePlot()
	if not plot then
		return
	end
	local ws = plot:FindFirstChild("Workstation")
	local buildDesk = if ws then ws:FindFirstChild("BuildDesk") else nil
	if not buildDesk then
		return
	end

	local existing = buildDesk:FindFirstChild("WorkbenchAssembly")
	if existing then
		existing:Destroy()
	end

	local parts = getWorkbenchParts()
	local caseAnchor = buildDesk:FindFirstChild("CaseAnchor")
	if caseAnchor and caseAnchor:IsA("BasePart") and parts.Case ~= nil then
		local highlight: PCPartCatalog.PartCategory? = if leftTab == "Slots" then selectedCategory else nil
		local model = PCVisualBuilder.BuildCaseAssembly(parts, caseAnchor.CFrame, 1.0, true, highlight, "WorkbenchAssembly")
		if model then
			model.Parent = buildDesk
		end
	end

	local buildPad = buildDesk:FindFirstChild("CaseBuildPad")
	local zoneGui = if buildPad then buildPad:FindFirstChild("BuildZoneGui") else nil
	if zoneGui and zoneGui:IsA("SurfaceGui") then
		zoneGui.Enabled = (parts.Case == nil)
	end
end

local function updateResponsiveLayout()
	if not builderRoot or not slotsPanel or not pickerPanel then
		return
	end
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local compact = vp.X < 760

	if compact then
		slotsPanel.Position = UDim2.fromOffset(10, 64)
		slotsPanel.Size = UDim2.new(0, 168, 1, -74)
		pickerPanel.Position = UDim2.new(1, -10, 0, 52)
		pickerPanel.Size = UDim2.new(0, 182, 1, -62)
	else
		slotsPanel.Position = UDim2.fromOffset(16, 76)
		slotsPanel.Size = UDim2.new(0, 226, 1, -92)
		pickerPanel.Position = UDim2.new(1, -16, 0, 62)
		pickerPanel.Size = UDim2.new(0, 248, 1, -78)
	end
end

local function countCustomPCs(): number
	if not currentState or typeof(currentState.CustomPCs) ~= "table" then
		return 0
	end
	local total = 0
	for _ in currentState.CustomPCs do
		total += 1
	end
	return total
end

local function refreshSlotsPanel()
	local parts = getWorkbenchParts()
	local editing, editName = isEditingExistingPC()
	local pcCount = countCustomPCs()

	if leftTab == "Slots" then
		slotsTitle.Text = if editing then ("EDIT: " .. (editName or "PC")) else "BUILD SLOTS"
		slotsTitle.TextColor3 = if editing then Color3.fromHex("#FFD147") else Color3.fromHex("#38E8FF")
		myPCsButton.Text = "MY PCs (" .. tostring(pcCount) .. ")"
		myPCsButton.BackgroundColor3 = Color3.fromHex("#1E2636")
		slotsListFrame.Visible = true
		myPCsScroll.Visible = false
	else
		slotsTitle.Text = "MY CUSTOM PCs"
		slotsTitle.TextColor3 = Color3.fromHex("#FFD147")
		myPCsButton.Text = "SLOTS"
		myPCsButton.BackgroundColor3 = Color3.fromHex("#1B3B4B")
		slotsListFrame.Visible = false
		myPCsScroll.Visible = true
	end

	local hasCase = parts.Case ~= nil
	local hasMobo = parts.Motherboard ~= nil

	for _, category in PCPartCatalog.Categories do
		local refs = slotRowRefs[category]
		if refs then
			local partId = (parts :: { [string]: any })[category]
			local def = PCPartCatalog.GetPart(partId)
			local isSelected = (leftTab == "Slots" and selectedCategory == category)

			refs.Btn.BackgroundColor3 = if isSelected then Color3.fromHex("#1B3B4B") else Color3.fromHex("#1E2636")
			refs.Stroke.Color = if isSelected
				then Color3.fromHex("#38E8FF")
				elseif def then Color3.fromHex(def.AccentHex)
				else Color3.fromHex("#2B364C")
			refs.Stroke.Thickness = if isSelected then 2 else 1.3

			if def then
				refs.ValueLabel.Text = def.Name
				refs.ValueLabel.TextColor3 = Color3.fromHex("#FFFFFF")
				refs.RemoveBtn.Visible = true
			else
				refs.RemoveBtn.Visible = false
				if category == "Case" then
					refs.ValueLabel.Text = "Select Case"
					refs.ValueLabel.TextColor3 = Color3.fromHex("#94A3B8")
				elseif not hasCase then
					refs.ValueLabel.Text = "Need Case"
					refs.ValueLabel.TextColor3 = Color3.fromHex("#64748B")
				elseif (category == "CPU" or category == "VGA" or category == "RAM") and not hasMobo then
					refs.ValueLabel.Text = "Need Mobo"
					refs.ValueLabel.TextColor3 = Color3.fromHex("#64748B")
				else
					refs.ValueLabel.Text = "Empty"
					refs.ValueLabel.TextColor3 = Color3.fromHex("#94A3B8")
				end
			end
		end
	end
end

local refreshAll: () -> ()

local function refreshMyPCsList()
	for _, ch in myPCsScroll:GetChildren() do
		if ch:IsA("Frame") then
			ch:Destroy()
		end
	end

	local customMap = if currentState and typeof(currentState.CustomPCs) == "table"
		then currentState.CustomPCs
		else {}
	local gridMap = if currentState and typeof(currentState.GridSlots) == "table"
		then currentState.GridSlots
		else {}
	local placedPCs: { [string]: boolean } = {}
	for _, slotItemId in gridMap do
		if typeof(slotItemId) == "string" then
			placedPCs[slotItemId] = true
		end
	end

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

	emptyMyPCsLabel.Visible = (#list == 0)

	for idx, rec in list do
		local stats = PCPartCatalog.ComputePCStats(rec.Parts)
		local inOffice = placedPCs[rec.Id] == true

		local card = Instance.new("Frame")
		card.Name = "PCCard_" .. rec.Id
		card.Size = UDim2.new(1, -6, 0, 72)
		card.LayoutOrder = idx
		card.BackgroundColor3 = Color3.fromHex("#1E2636")
		addCorner(card, 9)
		addStroke(card, if inOffice then "#39FF88" else "#2B364C", 1.3)
		card.Parent = myPCsScroll

		local nm = Instance.new("TextLabel")
		nm.Name = "PCName"
		nm.Position = UDim2.fromOffset(8, 6)
		nm.Size = UDim2.new(1, -76, 0, 20)
		nm.BackgroundTransparency = 1
		nm.Font = Enum.Font.GothamBold
		nm.Text = tostring(rec.Name or rec.Id)
		nm.TextColor3 = Color3.fromHex("#FFFFFF")
		nm.TextXAlignment = Enum.TextXAlignment.Left
		nm.TextTruncate = Enum.TextTruncate.AtEnd
		nm.TextScaled = true
		addTextConstraint(nm, 10, 14)
		nm.Parent = card

		local st = Instance.new("TextLabel")
		st.Name = "PCStats"
		st.Position = UDim2.fromOffset(8, 28)
		st.Size = UDim2.new(1, -16, 0, 18)
		st.BackgroundTransparency = 1
		st.Font = Enum.Font.GothamMedium
		st.Text = string.format(
			"+%s/clk • %s/s • %dW",
			ItemCatalog.FormatNumber(stats.SlopPerClick),
			ItemCatalog.FormatNumber(stats.AutoBaseSlopPerSecond),
			stats.TotalWatts
		)
		st.TextColor3 = Color3.fromHex("#38E8FF")
		st.TextXAlignment = Enum.TextXAlignment.Left
		st.TextScaled = true
		addTextConstraint(st, 9, 12)
		st.Parent = card

		local editBtn = Instance.new("TextButton")
		editBtn.Name = "EditBtn"
		editBtn.AnchorPoint = Vector2.new(1, 0)
		editBtn.Position = UDim2.new(1, -6, 0, 6)
		editBtn.Size = UDim2.fromOffset(60, 24)
		editBtn.BackgroundColor3 = if inOffice then Color3.fromHex("#273145") else Color3.fromHex("#FFD147")
		editBtn.Font = Enum.Font.GothamBold
		editBtn.Text = if inOffice then "IN USE" else "EDIT"
		editBtn.TextColor3 = if inOffice then Color3.fromHex("#94A3B8") else Color3.fromHex("#0F172A")
		editBtn.TextScaled = true
		addCorner(editBtn, 6)
		addTextConstraint(editBtn, 9, 12)
		editBtn.Parent = card

		editBtn.Activated:Connect(function()
			if busy or not callbacks or inOffice then
				return
			end
			busy = true
			local res = callbacks.OnLoadPC(rec.Id)
			busy = false
			if res and res.Success then
				leftTab = "Slots"
				selectedCategory = "CPU"
				refreshAll()
			end
		end)
	end
end

local function selectNextRecommendedSlot(installedCat: PCPartCatalog.PartCategory)
	local parts = getWorkbenchParts()
	if installedCat == "Case" and parts.Motherboard == nil then
		selectedCategory = "Motherboard"
		return
	end
	for _, cat in PCPartCatalog.Categories do
		if (parts :: { [string]: any })[cat] == nil then
			selectedCategory = cat
			return
		end
	end
end

local function refreshPickerPanel()
	local catLabel = string.upper(PCPartCatalog.CategoryLabels[selectedCategory] or selectedCategory)
	pickerTitle.Text = "OWNED " .. catLabel

	for _, ch in partsScroll:GetChildren() do
		if ch:IsA("Frame") then
			ch:Destroy()
		end
	end

	local partInv = if currentState and typeof(currentState.PartInventory) == "table"
		then currentState.PartInventory
		else {}
	local wbParts = getWorkbenchParts()
	local installedId = (wbParts :: { [string]: any })[selectedCategory]
	local ownedDefs: { PCPartCatalog.PCPartDef } = {}
	for _, def in PCPartCatalog.GetByCategory(selectedCategory) do
		local qty = partInv[def.Id] or 0
		if qty > 0 then
			table.insert(ownedDefs, def)
		end
	end

	emptyPartsLabel.Text = "No " .. (PCPartCatalog.CategoryLabels[selectedCategory] or selectedCategory) .. " owned — Buy at PC Parts Store"
	emptyPartsLabel.Visible = (#ownedDefs == 0)

	local hasCase = wbParts.Case ~= nil
	local hasMobo = wbParts.Motherboard ~= nil
	local orderBlocked = (selectedCategory ~= "Case" and not hasCase)
		or ((selectedCategory == "CPU" or selectedCategory == "VGA" or selectedCategory == "RAM") and not hasMobo)

	for idx, def in ownedDefs do
		local qty = partInv[def.Id] or 0
		local isSameInstalled = (installedId == def.Id)

		local card = Instance.new("Frame")
		card.Name = "PartCard_" .. def.Id
		card.Size = UDim2.new(1, -6, 0, 82)
		card.LayoutOrder = idx
		card.BackgroundColor3 = Color3.fromHex("#1E2636")
		addCorner(card, 9)
		addStroke(card, def.AccentHex, 1.3)
		card.Parent = partsScroll

		local nm = Instance.new("TextLabel")
		nm.Name = "PartName"
		nm.Position = UDim2.fromOffset(8, 5)
		nm.Size = UDim2.new(1, -70, 0, 20)
		nm.BackgroundTransparency = 1
		nm.Font = Enum.Font.GothamBold
		nm.Text = def.Name
		nm.TextColor3 = Color3.fromHex("#FFFFFF")
		nm.TextXAlignment = Enum.TextXAlignment.Left
		nm.TextTruncate = Enum.TextTruncate.AtEnd
		nm.TextScaled = true
		addTextConstraint(nm, 10, 14)
		nm.Parent = card

		local ownedLbl = Instance.new("TextLabel")
		ownedLbl.Name = "OwnedCount"
		ownedLbl.AnchorPoint = Vector2.new(1, 0)
		ownedLbl.Position = UDim2.new(1, -8, 0, 6)
		ownedLbl.Size = UDim2.fromOffset(56, 18)
		ownedLbl.BackgroundTransparency = 1
		ownedLbl.Font = Enum.Font.GothamBold
		ownedLbl.Text = "Owned: " .. tostring(qty)
		ownedLbl.TextColor3 = Color3.fromHex("#39FF88")
		ownedLbl.TextXAlignment = Enum.TextXAlignment.Right
		ownedLbl.TextScaled = true
		addTextConstraint(ownedLbl, 9, 12)
		ownedLbl.Parent = card

		local statLbl = Instance.new("TextLabel")
		statLbl.Name = "PartStat"
		statLbl.Position = UDim2.fromOffset(8, 25)
		statLbl.Size = UDim2.new(1, -16, 0, 18)
		statLbl.BackgroundTransparency = 1
		statLbl.Font = Enum.Font.GothamMedium
		statLbl.Text = "T" .. tostring(def.Tier) .. " • " .. def.StatLabel
		statLbl.TextColor3 = Color3.fromHex(def.AccentHex)
		statLbl.TextXAlignment = Enum.TextXAlignment.Left
		statLbl.TextScaled = true
		addTextConstraint(statLbl, 9, 12)
		statLbl.Parent = card

		local installBtn = Instance.new("TextButton")
		installBtn.Name = "InstallBtn"
		installBtn.Position = UDim2.fromOffset(8, 47)
		installBtn.Size = UDim2.new(1, -16, 0, 28)
		installBtn.Font = Enum.Font.GothamBold
		installBtn.TextScaled = true
		addCorner(installBtn, 7)
		addTextConstraint(installBtn, 10, 13)
		installBtn.Parent = card

		if isSameInstalled then
			installBtn.BackgroundColor3 = Color3.fromHex("#273145")
			installBtn.TextColor3 = Color3.fromHex("#94A3B8")
			installBtn.Text = "INSTALLED"
		elseif orderBlocked then
			installBtn.BackgroundColor3 = Color3.fromHex("#273145")
			installBtn.TextColor3 = Color3.fromHex("#94A3B8")
			installBtn.Text = if not hasCase then "NEED CASE" else "NEED MOBO"
		elseif installedId ~= nil then
			installBtn.BackgroundColor3 = Color3.fromHex("#FFD147")
			installBtn.TextColor3 = Color3.fromHex("#0F172A")
			installBtn.Text = "SWAP"
		else
			installBtn.BackgroundColor3 = Color3.fromHex("#38E8FF")
			installBtn.TextColor3 = Color3.fromHex("#0F172A")
			installBtn.Text = "INSTALL"
		end

		installBtn.Activated:Connect(function()
			if busy or not callbacks or isSameInstalled then
				return
			end
			busy = true
			local res = callbacks.OnInstallPart(def.Id)
			busy = false
			if res and res.Success then
				selectNextRecommendedSlot(def.Category)
				refreshAll()
			end
		end)
	end

	-- Stats & Power footer
	local stats = PCPartCatalog.ComputePCStats(wbParts)
	if stats.WattCapacity <= 0 then
		powerLabel.Text = string.format("Power: %dW / No PSU", stats.TotalWatts)
		powerLabel.TextColor3 = Color3.fromHex("#94A3B8")
		powerBarFill.Size = UDim2.fromScale(0, 1)
		powerBarFill.BackgroundColor3 = Color3.fromHex("#64748B")
	elseif stats.IsPowerValid then
		powerLabel.Text = string.format("Power: %dW / %dW", stats.TotalWatts, stats.WattCapacity)
		powerLabel.TextColor3 = Color3.fromHex("#39FF88")
		powerBarFill.Size = UDim2.fromScale(math.clamp(stats.TotalWatts / stats.WattCapacity, 0, 1), 1)
		powerBarFill.BackgroundColor3 = Color3.fromHex("#39FF88")
	else
		powerLabel.Text = string.format("Power: %dW / %dW OVERLOAD!", stats.TotalWatts, stats.WattCapacity)
		powerLabel.TextColor3 = Color3.fromHex("#FF5A5F")
		powerBarFill.Size = UDim2.fromScale(1, 1)
		powerBarFill.BackgroundColor3 = Color3.fromHex("#FF5A5F")
	end

	outputLabel.Text = string.format(
		"+%s /clk • %s Auto/s",
		ItemCatalog.FormatNumber(stats.SlopPerClick),
		ItemCatalog.FormatNumber(stats.AutoBaseSlopPerSecond)
	)

	local editing = isEditingExistingPC()
	if stats.IsComplete then
		finishButton.BackgroundColor3 = Color3.fromHex("#39FF88")
		finishButton.TextColor3 = Color3.fromHex("#0F172A")
		finishButton.Text = if editing then "SAVE UPGRADE" else "FINISH BUILD"
		finishStroke.Color = Color3.fromHex("#FFFFFF")
	elseif #stats.MissingCategories > 0 then
		local names: { string } = {}
		for _, c in stats.MissingCategories do
			table.insert(names, PCPartCatalog.CategoryLabels[c] or c)
		end
		finishButton.BackgroundColor3 = Color3.fromHex("#273145")
		finishButton.TextColor3 = Color3.fromHex("#94A3B8")
		finishButton.Text = "Missing: " .. table.concat(names, ", ")
		finishStroke.Color = Color3.fromHex("#334155")
	else
		finishButton.BackgroundColor3 = Color3.fromHex("#273145")
		finishButton.TextColor3 = Color3.fromHex("#FF5A5F")
		finishButton.Text = "PSU Overload!"
		finishStroke.Color = Color3.fromHex("#FF5A5F")
	end
end

refreshAll = function()
	if not builderRoot then
		return
	end
	refreshSlotsPanel()
	if leftTab == "MyPCs" then
		refreshMyPCsList()
	end
	refreshPickerPanel()
	syncAssemblyModel()
end

function WorkstationBuilderController.OnWorkbenchOpened(plot: Model)
	activePlot = plot
	isOpen = true
	leftTab = "Slots"

	local parts = getWorkbenchParts()
	selectedCategory = "Case"
	for _, cat in PCPartCatalog.Categories do
		if (parts :: { [string]: any })[cat] == nil then
			selectedCategory = cat
			break
		end
	end

	WorkstationCameraController.SetStatusDockVisible(false)
	updateResponsiveLayout()
	if builderRoot then
		builderRoot.Visible = true
	end
	refreshAll()
end

function WorkstationBuilderController.OnWorkbenchClosed()
	isOpen = false
	PCNameModal.Close()
	if builderRoot then
		builderRoot.Visible = false
	end
	WorkstationCameraController.SetStatusDockVisible(true)
	activePlot = nil
end

function WorkstationBuilderController.HandleEscape(): boolean
	if PCNameModal.IsOpen() then
		PCNameModal.Close()
		return true
	end
	return false
end

function WorkstationBuilderController.ApplyState(state: { [string]: any })
	if typeof(state) ~= "table" or state.Ready ~= true then
		return
	end
	currentState = state
	if isOpen or WorkstationCameraController.IsActive() then
		refreshAll()
	end
end

function WorkstationBuilderController.Init(cbs: BuilderCallbacks)
	callbacks = cbs
	table.clear(slotRowRefs)

	local overlayGui = WorkstationCameraController.GetOverlayGui()
	if not overlayGui then
		warn("[WorkstationBuilderController] WorkstationCameraController must Init first!")
		return
	end

	local oldRoot = overlayGui:FindFirstChild("WorkbenchBuilderRoot")
	if oldRoot then
		oldRoot:Destroy()
	end

	builderRoot = Instance.new("Frame")
	builderRoot.Name = "WorkbenchBuilderRoot"
	builderRoot.Size = UDim2.fromScale(1, 1)
	builderRoot.BackgroundTransparency = 1
	builderRoot.Visible = false
	builderRoot.Parent = overlayGui

	-- Left Dock: Build Slots + My PCs
	slotsPanel = Instance.new("Frame")
	slotsPanel.Name = "SlotsPanel"
	slotsPanel.Position = UDim2.fromOffset(16, 76)
	slotsPanel.Size = UDim2.new(0, 226, 1, -92)
	slotsPanel.BackgroundColor3 = Color3.fromHex("#141923")
	slotsPanel.BackgroundTransparency = 0.06
	slotsPanel.Active = true
	addCorner(slotsPanel, 12)
	addStroke(slotsPanel, "#2B364C", 1.8)
	slotsPanel.Parent = builderRoot

	local slotsConstraint = Instance.new("UISizeConstraint")
	slotsConstraint.MinSize = Vector2.new(164, 240)
	slotsConstraint.MaxSize = Vector2.new(238, 460)
	slotsConstraint.Parent = slotsPanel

	local slotsPad = Instance.new("UIPadding")
	slotsPad.PaddingTop = UDim.new(0, 10)
	slotsPad.PaddingBottom = UDim.new(0, 10)
	slotsPad.PaddingLeft = UDim.new(0, 10)
	slotsPad.PaddingRight = UDim.new(0, 10)
	slotsPad.Parent = slotsPanel

	local leftHeader = Instance.new("Frame")
	leftHeader.Name = "Header"
	leftHeader.Size = UDim2.new(1, 0, 0, 30)
	leftHeader.BackgroundTransparency = 1
	leftHeader.Parent = slotsPanel

	slotsTitle = Instance.new("TextLabel")
	slotsTitle.Name = "SlotsTitle"
	slotsTitle.Size = UDim2.new(0.58, -4, 1, 0)
	slotsTitle.BackgroundTransparency = 1
	slotsTitle.Font = Enum.Font.GothamBlack
	slotsTitle.Text = "BUILD SLOTS"
	slotsTitle.TextColor3 = Color3.fromHex("#38E8FF")
	slotsTitle.TextXAlignment = Enum.TextXAlignment.Left
	slotsTitle.TextTruncate = Enum.TextTruncate.AtEnd
	slotsTitle.TextScaled = true
	addTextConstraint(slotsTitle, 10, 15)
	slotsTitle.Parent = leftHeader

	myPCsButton = Instance.new("TextButton")
	myPCsButton.Name = "MyPCsButton"
	myPCsButton.AnchorPoint = Vector2.new(1, 0.5)
	myPCsButton.Position = UDim2.new(1, 0, 0.5, 0)
	myPCsButton.Size = UDim2.new(0.42, 0, 0, 26)
	myPCsButton.BackgroundColor3 = Color3.fromHex("#1E2636")
	myPCsButton.Font = Enum.Font.GothamBold
	myPCsButton.Text = "MY PCs (0)"
	myPCsButton.TextColor3 = Color3.fromHex("#FFD147")
	myPCsButton.TextScaled = true
	addCorner(myPCsButton, 7)
	addStroke(myPCsButton, "#FFD147", 1.2)
	addTextConstraint(myPCsButton, 9, 12)
	myPCsButton.Parent = leftHeader

	myPCsButton.Activated:Connect(function()
		leftTab = if leftTab == "Slots" then "MyPCs" else "Slots"
		refreshAll()
	end)

	slotsListFrame = Instance.new("Frame")
	slotsListFrame.Name = "SlotsList"
	slotsListFrame.Position = UDim2.fromOffset(0, 38)
	slotsListFrame.Size = UDim2.new(1, 0, 1, -38)
	slotsListFrame.BackgroundTransparency = 1
	slotsListFrame.Parent = slotsPanel

	local slotsLayout = Instance.new("UIListLayout")
	slotsLayout.Padding = UDim.new(0, 6)
	slotsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	slotsLayout.Parent = slotsListFrame

	for idx, category in PCPartCatalog.Categories do
		local rowBtn = Instance.new("TextButton")
		rowBtn.Name = "SlotRow_" .. category
		rowBtn.Size = UDim2.new(1, 0, 0, 44)
		rowBtn.LayoutOrder = idx
		rowBtn.BackgroundColor3 = Color3.fromHex("#1E2636")
		rowBtn.AutoButtonColor = false
		rowBtn.Text = ""
		addCorner(rowBtn, 9)
		local rowStroke = addStroke(rowBtn, "#2B364C", 1.3)
		rowBtn.Parent = slotsListFrame

		local catLbl = Instance.new("TextLabel")
		catLbl.Name = "CatLabel"
		catLbl.Position = UDim2.fromOffset(9, 4)
		catLbl.Size = UDim2.new(1, -44, 0, 15)
		catLbl.BackgroundTransparency = 1
		catLbl.Font = Enum.Font.GothamBold
		catLbl.Text = string.upper(PCPartCatalog.CategoryLabels[category] or category)
		catLbl.TextColor3 = Color3.fromHex("#38E8FF")
		catLbl.TextXAlignment = Enum.TextXAlignment.Left
		catLbl.TextScaled = true
		addTextConstraint(catLbl, 8, 11)
		catLbl.Parent = rowBtn

		local valLbl = Instance.new("TextLabel")
		valLbl.Name = "ValueLabel"
		valLbl.Position = UDim2.fromOffset(9, 20)
		valLbl.Size = UDim2.new(1, -44, 0, 19)
		valLbl.BackgroundTransparency = 1
		valLbl.Font = Enum.Font.GothamBold
		valLbl.Text = "Empty"
		valLbl.TextColor3 = Color3.fromHex("#94A3B8")
		valLbl.TextXAlignment = Enum.TextXAlignment.Left
		valLbl.TextTruncate = Enum.TextTruncate.AtEnd
		valLbl.TextScaled = true
		addTextConstraint(valLbl, 10, 13)
		valLbl.Parent = rowBtn

		local remBtn = Instance.new("TextButton")
		remBtn.Name = "RemoveBtn"
		remBtn.AnchorPoint = Vector2.new(1, 0.5)
		remBtn.Position = UDim2.new(1, -7, 0.5, 0)
		remBtn.Size = UDim2.fromOffset(26, 26)
		remBtn.BackgroundColor3 = Color3.fromHex("#EF4444")
		remBtn.Font = Enum.Font.GothamBold
		remBtn.Text = "X"
		remBtn.TextColor3 = Color3.fromHex("#FFFFFF")
		remBtn.TextScaled = true
		remBtn.Visible = false
		addCorner(remBtn, 6)
		addTextConstraint(remBtn, 10, 13)
		remBtn.Parent = rowBtn

		slotRowRefs[category] = {
			Btn = rowBtn,
			Stroke = rowStroke,
			ValueLabel = valLbl,
			RemoveBtn = remBtn,
		}

		rowBtn.Activated:Connect(function()
			selectedCategory = category
			leftTab = "Slots"
			refreshAll()
		end)

		remBtn.Activated:Connect(function()
			if busy or not callbacks then
				return
			end
			busy = true
			local res = callbacks.OnRemovePart(category)
			busy = false
			if res and res.Success then
				selectedCategory = category
				refreshAll()
			end
		end)
	end

	myPCsScroll = Instance.new("ScrollingFrame")
	myPCsScroll.Name = "MyPCsScroll"
	myPCsScroll.Position = UDim2.fromOffset(0, 38)
	myPCsScroll.Size = UDim2.new(1, 0, 1, -38)
	myPCsScroll.BackgroundTransparency = 1
	myPCsScroll.BorderSizePixel = 0
	myPCsScroll.ScrollBarThickness = 5
	myPCsScroll.ScrollBarImageColor3 = Color3.fromHex("#FFD147")
	myPCsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	myPCsScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	myPCsScroll.Visible = false
	myPCsScroll.Parent = slotsPanel

	local myPCsLayout = Instance.new("UIListLayout")
	myPCsLayout.Padding = UDim.new(0, 6)
	myPCsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	myPCsLayout.Parent = myPCsScroll

	emptyMyPCsLabel = Instance.new("TextLabel")
	emptyMyPCsLabel.Name = "EmptyMyPCsLabel"
	emptyMyPCsLabel.Position = UDim2.fromOffset(0, 12)
	emptyMyPCsLabel.Size = UDim2.new(1, 0, 0, 44)
	emptyMyPCsLabel.BackgroundTransparency = 1
	emptyMyPCsLabel.Font = Enum.Font.GothamMedium
	emptyMyPCsLabel.Text = "No custom PCs built yet"
	emptyMyPCsLabel.TextColor3 = Color3.fromHex("#94A3B8")
	emptyMyPCsLabel.TextWrapped = true
	emptyMyPCsLabel.TextScaled = true
	addTextConstraint(emptyMyPCsLabel, 10, 13)
	emptyMyPCsLabel.Parent = myPCsScroll

	-- Right Dock: Owned Parts Picker + Stats & Finish Footer
	pickerPanel = Instance.new("Frame")
	pickerPanel.Name = "PickerPanel"
	pickerPanel.AnchorPoint = Vector2.new(1, 0)
	pickerPanel.Position = UDim2.new(1, -16, 0, 62)
	pickerPanel.Size = UDim2.new(0, 248, 1, -78)
	pickerPanel.BackgroundColor3 = Color3.fromHex("#141923")
	pickerPanel.BackgroundTransparency = 0.06
	pickerPanel.Active = true
	addCorner(pickerPanel, 12)
	addStroke(pickerPanel, "#2B364C", 1.8)
	pickerPanel.Parent = builderRoot

	local pickerConstraint = Instance.new("UISizeConstraint")
	pickerConstraint.MinSize = Vector2.new(178, 260)
	pickerConstraint.MaxSize = Vector2.new(258, 480)
	pickerConstraint.Parent = pickerPanel

	local pickerPad = Instance.new("UIPadding")
	pickerPad.PaddingTop = UDim.new(0, 10)
	pickerPad.PaddingBottom = UDim.new(0, 10)
	pickerPad.PaddingLeft = UDim.new(0, 10)
	pickerPad.PaddingRight = UDim.new(0, 10)
	pickerPad.Parent = pickerPanel

	pickerTitle = Instance.new("TextLabel")
	pickerTitle.Name = "PickerTitle"
	pickerTitle.Size = UDim2.new(1, 0, 0, 24)
	pickerTitle.BackgroundTransparency = 1
	pickerTitle.Font = Enum.Font.GothamBlack
	pickerTitle.Text = "OWNED CASE"
	pickerTitle.TextColor3 = Color3.fromHex("#38E8FF")
	pickerTitle.TextXAlignment = Enum.TextXAlignment.Left
	pickerTitle.TextScaled = true
	addTextConstraint(pickerTitle, 11, 16)
	pickerTitle.Parent = pickerPanel

	partsScroll = Instance.new("ScrollingFrame")
	partsScroll.Name = "PartsScroll"
	partsScroll.Position = UDim2.fromOffset(0, 30)
	partsScroll.Size = UDim2.new(1, 0, 1, -184)
	partsScroll.BackgroundTransparency = 1
	partsScroll.BorderSizePixel = 0
	partsScroll.ScrollBarThickness = 5
	partsScroll.ScrollBarImageColor3 = Color3.fromHex("#38E8FF")
	partsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	partsScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	partsScroll.Parent = pickerPanel

	local partsLayout = Instance.new("UIListLayout")
	partsLayout.Padding = UDim.new(0, 6)
	partsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	partsLayout.Parent = partsScroll

	emptyPartsLabel = Instance.new("TextLabel")
	emptyPartsLabel.Name = "EmptyPartsLabel"
	emptyPartsLabel.Position = UDim2.fromOffset(0, 14)
	emptyPartsLabel.Size = UDim2.new(1, 0, 0, 48)
	emptyPartsLabel.BackgroundTransparency = 1
	emptyPartsLabel.Font = Enum.Font.GothamMedium
	emptyPartsLabel.Text = "No parts owned — Buy at PC Parts Store"
	emptyPartsLabel.TextColor3 = Color3.fromHex("#94A3B8")
	emptyPartsLabel.TextWrapped = true
	emptyPartsLabel.TextScaled = true
	addTextConstraint(emptyPartsLabel, 10, 13)
	emptyPartsLabel.Parent = partsScroll

	local divider = Instance.new("Frame")
	divider.Name = "Divider"
	divider.Position = UDim2.new(0, 0, 1, -148)
	divider.Size = UDim2.new(1, 0, 0, 2)
	divider.BackgroundColor3 = Color3.fromHex("#2B364C")
	divider.BorderSizePixel = 0
	divider.Parent = pickerPanel

	local statsFooter = Instance.new("Frame")
	statsFooter.Name = "StatsFooter"
	statsFooter.AnchorPoint = Vector2.new(0, 1)
	statsFooter.Position = UDim2.new(0, 0, 1, 0)
	statsFooter.Size = UDim2.new(1, 0, 0, 140)
	statsFooter.BackgroundTransparency = 1
	statsFooter.Parent = pickerPanel

	powerLabel = Instance.new("TextLabel")
	powerLabel.Name = "PowerLabel"
	powerLabel.Position = UDim2.fromOffset(0, 4)
	powerLabel.Size = UDim2.new(1, 0, 0, 20)
	powerLabel.BackgroundTransparency = 1
	powerLabel.Font = Enum.Font.GothamBold
	powerLabel.Text = "Power: 0W / No PSU"
	powerLabel.TextColor3 = Color3.fromHex("#94A3B8")
	powerLabel.TextXAlignment = Enum.TextXAlignment.Left
	powerLabel.TextScaled = true
	addTextConstraint(powerLabel, 10, 13)
	powerLabel.Parent = statsFooter

	local powerBarBg = Instance.new("Frame")
	powerBarBg.Name = "PowerBarBg"
	powerBarBg.Position = UDim2.fromOffset(0, 28)
	powerBarBg.Size = UDim2.new(1, 0, 0, 10)
	powerBarBg.BackgroundColor3 = Color3.fromHex("#0F172A")
	addCorner(powerBarBg, 5)
	powerBarBg.Parent = statsFooter

	powerBarFill = Instance.new("Frame")
	powerBarFill.Name = "PowerBarFill"
	powerBarFill.Size = UDim2.fromScale(0, 1)
	powerBarFill.BackgroundColor3 = Color3.fromHex("#39FF88")
	addCorner(powerBarFill, 5)
	powerBarFill.Parent = powerBarBg

	outputLabel = Instance.new("TextLabel")
	outputLabel.Name = "OutputLabel"
	outputLabel.Position = UDim2.fromOffset(0, 46)
	outputLabel.Size = UDim2.new(1, 0, 0, 24)
	outputLabel.BackgroundColor3 = Color3.fromHex("#1E2636")
	outputLabel.Font = Enum.Font.GothamBold
	outputLabel.Text = "+0 /clk • 0 Auto/s"
	outputLabel.TextColor3 = Color3.fromHex("#38E8FF")
	outputLabel.TextScaled = true
	addCorner(outputLabel, 7)
	addTextConstraint(outputLabel, 10, 14)
	outputLabel.Parent = statsFooter

	finishButton = Instance.new("TextButton")
	finishButton.Name = "FinishButton"
	finishButton.AnchorPoint = Vector2.new(0, 1)
	finishButton.Position = UDim2.new(0, 0, 1, 0)
	finishButton.Size = UDim2.new(1, 0, 0, 52)
	finishButton.BackgroundColor3 = Color3.fromHex("#273145")
	finishButton.Font = Enum.Font.GothamBlack
	finishButton.Text = "Missing: Case, Mobo, CPU, VGA, RAM, PSU"
	finishButton.TextColor3 = Color3.fromHex("#94A3B8")
	finishButton.TextWrapped = true
	finishButton.TextScaled = true
	addCorner(finishButton, 10)
	finishStroke = addStroke(finishButton, "#334155", 1.8)
	addTextConstraint(finishButton, 10, 16)
	finishButton.Parent = statsFooter

	finishButton.Activated:Connect(function()
		if busy or not callbacks then
			return
		end
		local editing = isEditingExistingPC()
		local stats = PCPartCatalog.ComputePCStats(getWorkbenchParts())
		if not editing and stats.IsComplete then
			local summary = string.format(
				"+%s /clk • %s Auto/s",
				ItemCatalog.FormatNumber(stats.SlopPerClick),
				ItemCatalog.FormatNumber(stats.AutoBaseSlopPerSecond)
			)
			PCNameModal.Open(summary)
			return
		end

		busy = true
		local res = callbacks.OnFinishBuild(nil)
		busy = false
		if res and res.Success then
			selectedCategory = "Case"
			refreshAll()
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
	bindViewport()

	PCNameModal.Init(overlayGui, {
		OnSubmit = function(customName: string)
			if not callbacks then
				return { Success = false, Message = "Workbench unavailable" }
			end
			busy = true
			local res = callbacks.OnFinishBuild(customName)
			busy = false
			if res and res.Success then
				selectedCategory = "Case"
				refreshAll()
			end
			return res
		end,
	})
end

return WorkstationBuilderController
