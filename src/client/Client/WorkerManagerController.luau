--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GridConfig = require(Shared:WaitForChild("GridConfig"))
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local WorkerConfig = require(Shared:WaitForChild("WorkerConfig"))

local WorkerProfilePanel = require(script.Parent:WaitForChild("WorkerProfilePanel"))

local WorkerManagerController = {}

export type WorkerCallbacks = {
	OnHireWorker: (roleId: string) -> { [string]: any },
	OnStartAssignMode: (workerId: string) -> (),
	OnFireWorker: (workerId: string) -> { [string]: any },
}

type TeamRowRefs = {
	Root: TextButton,
	Stroke: UIStroke,
	LevelBadge: TextLabel,
	StatusLabel: TextLabel,
	XpFill: Frame,
	XpText: TextLabel,
	StatePill: TextLabel,
	StatePillStroke: UIStroke,
	WorkerId: string,
}

type HireCardRefs = {
	Root: Frame,
	OwnedLabel: TextLabel,
	HireButton: TextButton,
	HireStroke: UIStroke,
	RoleDef: WorkerConfig.WorkerRoleDef,
}

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local modalGui: ScreenGui
local modalContainer: Frame
local profileFrame: Frame
local sheet: Frame
local cashBadgeLabel: TextLabel
local rosterBadgeLabel: TextLabel
local rosterBadgeFrame: Frame
local cashBadgeFrame: Frame
local closeButton: TextButton
local tabMyTeam: TextButton
local tabMyTeamStroke: UIStroke
local tabHire: TextButton
local tabHireStroke: UIStroke
local subHeaderLabel: TextLabel
local justHiredBanner: TextButton
local teamScroll: ScrollingFrame
local emptyTeamLabel: TextLabel
local hireScroll: ScrollingFrame

local activeTab: "MyTeam" | "Hire" = "MyTeam"
local selectedWorkerId: string? = nil
local justHiredWorkerId: string? = nil
local lastTeamFingerprint = ""
local splitTween: Tween? = nil
local busy = false
local currentState: { [string]: any }? = nil
local callbacks: WorkerCallbacks? = nil

local teamRefsById: { [string]: TeamRowRefs } = {}
local hireRefsByRole: { [string]: HireCardRefs } = {}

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

local function parseWorkerOrder(workerId: string): number
	return tonumber(string.match(workerId, "%d+")) or 0
end

local function getWorkersMap(): { [string]: WorkerConfig.WorkerRecord }
	if currentState and typeof(currentState.Workers) == "table" then
		return currentState.Workers
	end
	return {}
end

local function getSlotWorkersMap(): { [any]: string }
	if currentState and typeof(currentState.SlotWorkers) == "table" then
		return currentState.SlotWorkers
	end
	return {}
end

local function buildAssignedSlotLookup(): { [string]: number }
	local lookup: { [string]: number } = {}
	for slotKey, wId in getSlotWorkersMap() do
		local slotIdx = tonumber(slotKey)
		if slotIdx and typeof(wId) == "string" then
			lookup[wId] = slotIdx
		end
	end
	return lookup
end

local function getSortedWorkerIds(): { string }
	local ids: { string } = {}
	for wId in getWorkersMap() do
		table.insert(ids, wId)
	end
	table.sort(ids, function(a, b)
		local na = parseWorkerOrder(a)
		local nb = parseWorkerOrder(b)
		if na ~= nb then
			return na < nb
		end
		return a < b
	end)
	return ids
end

local refreshAll: () -> ()

local function updateSplitLayout(animate: boolean)
	if not modalContainer or not sheet or not profileFrame then
		return
	end
	local workers = getWorkersMap()
	if selectedWorkerId and (activeTab ~= "MyTeam" or not workers[selectedWorkerId]) then
		selectedWorkerId = nil
	end
	local hasSelection = (activeTab == "MyTeam") and (selectedWorkerId ~= nil) and (workers[selectedWorkerId] ~= nil)

	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1024, 768)
	local isNarrow = vp.X < 580

	local targetPos: UDim2
	local targetSize: UDim2
	if hasSelection then
		profileFrame.Visible = true
		if isNarrow then
			profileFrame.Size = UDim2.new(0.42, -4, 1, 0)
			targetPos = UDim2.new(0.71, 2, 0.5, 0)
			targetSize = UDim2.new(0.58, -4, 1, 0)
		else
			profileFrame.Size = UDim2.new(0.35, -6, 1, 0)
			targetPos = UDim2.new(0.675, 3, 0.5, 0)
			targetSize = UDim2.new(0.65, -6, 1, 0)
		end
	else
		profileFrame.Visible = false
		WorkerProfilePanel.ResetConfirm()
		targetPos = UDim2.fromScale(0.5, 0.5)
		targetSize = UDim2.new(0.84, 0, 1, 0)
	end

	local compactHeader = hasSelection or vp.X < 560
	cashBadgeFrame.Size = UDim2.fromOffset(if compactHeader then 96 else 124, 34)
	cashBadgeFrame.Position = UDim2.new(1, -54, 0.5, 0)
	rosterBadgeFrame.Size = UDim2.fromOffset(if compactHeader then 72 else 98, 34)
	rosterBadgeFrame.Position = UDim2.new(1, if compactHeader then -156 else -186, 0.5, 0)

	if splitTween then
		splitTween:Cancel()
		splitTween = nil
	end

	if animate and modalGui and modalGui.Enabled then
		splitTween = TweenService:Create(
			sheet,
			TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = targetPos, Size = targetSize }
		)
		splitTween:Play()
	else
		sheet.Position = targetPos
		sheet.Size = targetSize
	end
end

local function setTab(tab: "MyTeam" | "Hire", animateSplit: boolean?)
	activeTab = tab
	if tab ~= "MyTeam" then
		selectedWorkerId = nil
	end
	teamScroll.Visible = (tab == "MyTeam")
	hireScroll.Visible = (tab == "Hire")

	local teamActive = (tab == "MyTeam")
	tabMyTeam.TextColor3 = Color3.fromHex(if teamActive then "#FFFFFF" else "#A9B4C7")
	tabMyTeamStroke.Color = Color3.fromHex(if teamActive then "#FFD147" else "#2B364C")
	tabMyTeamStroke.Thickness = if teamActive then 3 else 2

	tabHire.TextColor3 = Color3.fromHex(if not teamActive then "#FFFFFF" else "#A9B4C7")
	tabHireStroke.Color = Color3.fromHex(if not teamActive then "#FFD147" else "#2B364C")
	tabHireStroke.Thickness = if not teamActive then 3 else 2

	if teamActive then
		subHeaderLabel.Text = "Select a worker to view profile • Assigned staff earn +1 XP/s"
	else
		subHeaderLabel.Text = "One-time hire fee • Permanent staff • Max " .. tostring(WorkerConfig.MaxRosterSize) .. " workers"
	end

	updateSplitLayout(if animateSplit == nil then true else animateSplit)
	refreshAll()
end

local function createTeamRow(worker: WorkerConfig.WorkerRecord, layoutOrder: number): TeamRowRefs
	local roleDef = WorkerConfig.GetRole(worker.RoleId)
	local accentHex = if roleDef then roleDef.AccentHex else "#38E8FF"
	local iconText = if roleDef then roleDef.IconText else "WRK"
	local roleName = if roleDef then roleDef.Name else worker.RoleId

	local row = Instance.new("TextButton")
	row.Name = "Worker_" .. worker.Id
	row.LayoutOrder = layoutOrder
	row.Size = UDim2.new(1, 0, 0, 86)
	row.BackgroundColor3 = Color3.fromHex("#1E2636")
	row.AutoButtonColor = false
	row.Text = ""
	addCorner(row, 12)
	local stroke = addStroke(row, "#2B364C", 2)
	row.Parent = teamScroll

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = row

	local icon = Instance.new("TextLabel")
	icon.Name = "RoleIcon"
	icon.Size = UDim2.fromOffset(38, 38)
	icon.Position = UDim2.fromOffset(0, 2)
	icon.BackgroundColor3 = Color3.fromHex(accentHex)
	icon.Font = Enum.Font.GothamBold
	icon.Text = iconText
	icon.TextColor3 = Color3.fromHex("#0F172A")
	icon.TextScaled = true
	addCorner(icon, 9)
	addTextConstraint(icon, 10, 15)
	icon.Parent = row

	local levelBadge = Instance.new("TextLabel")
	levelBadge.Name = "LevelBadge"
	levelBadge.Position = UDim2.fromOffset(0, 44)
	levelBadge.Size = UDim2.fromOffset(38, 20)
	levelBadge.BackgroundColor3 = Color3.fromHex("#141923")
	levelBadge.Font = Enum.Font.GothamBold
	levelBadge.TextColor3 = Color3.fromHex("#FFD147")
	levelBadge.TextScaled = true
	levelBadge.Text = "Lv.1"
	addCorner(levelBadge, 6)
	addStroke(levelBadge, "#FFD147", 1)
	addTextConstraint(levelBadge, 9, 12)
	levelBadge.Parent = row

	local infoCol = Instance.new("Frame")
	infoCol.Name = "InfoCol"
	infoCol.Position = UDim2.fromOffset(48, 0)
	infoCol.Size = UDim2.new(1, -122, 1, 0)
	infoCol.BackgroundTransparency = 1
	infoCol.Parent = row

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Name = "NameLabel"
	nameLbl.Size = UDim2.new(1, 0, 0, 22)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.TextColor3 = Color3.fromHex("#FFFFFF")
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextScaled = true
	nameLbl.Text = worker.Name .. " • " .. roleName
	addTextConstraint(nameLbl, 12, 17)
	nameLbl.Parent = infoCol

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Name = "StatusLabel"
	statusLbl.Position = UDim2.fromOffset(0, 23)
	statusLbl.Size = UDim2.new(1, 0, 0, 18)
	statusLbl.BackgroundTransparency = 1
	statusLbl.Font = Enum.Font.GothamMedium
	statusLbl.TextColor3 = Color3.fromHex("#A9B4C7")
	statusLbl.TextXAlignment = Enum.TextXAlignment.Left
	statusLbl.TextScaled = true
	statusLbl.Text = "Idle"
	addTextConstraint(statusLbl, 10, 14)
	statusLbl.Parent = infoCol

	local xpTrack = Instance.new("Frame")
	xpTrack.Name = "XpTrack"
	xpTrack.Position = UDim2.fromOffset(0, 46)
	xpTrack.Size = UDim2.new(1, 0, 0, 18)
	xpTrack.BackgroundColor3 = Color3.fromHex("#141923")
	addCorner(xpTrack, 6)
	addStroke(xpTrack, "#2B364C", 1)
	xpTrack.Parent = infoCol

	local xpFill = Instance.new("Frame")
	xpFill.Name = "XpFill"
	xpFill.Size = UDim2.fromScale(0, 1)
	xpFill.BackgroundColor3 = Color3.fromHex("#38E8FF")
	xpFill.BorderSizePixel = 0
	addCorner(xpFill, 6)
	xpFill.Parent = xpTrack

	local xpText = Instance.new("TextLabel")
	xpText.Name = "XpText"
	xpText.Size = UDim2.fromScale(1, 1)
	xpText.BackgroundTransparency = 1
	xpText.ZIndex = 2
	xpText.Font = Enum.Font.GothamBold
	xpText.TextColor3 = Color3.fromHex("#FFFFFF")
	xpText.TextScaled = true
	xpText.Text = "0 / 20 XP"
	addTextConstraint(xpText, 9, 12)
	xpText.Parent = xpTrack

	local statePill = Instance.new("TextLabel")
	statePill.Name = "StatePill"
	statePill.AnchorPoint = Vector2.new(1, 0.5)
	statePill.Position = UDim2.new(1, 0, 0.5, 0)
	statePill.Size = UDim2.fromOffset(64, 28)
	statePill.BackgroundColor3 = Color3.fromHex("#141923")
	statePill.Font = Enum.Font.GothamBold
	statePill.TextColor3 = Color3.fromHex("#94A3B8")
	statePill.TextScaled = true
	statePill.Text = "IDLE"
	addCorner(statePill, 7)
	local statePillStroke = addStroke(statePill, "#2B364C", 1.5)
	addTextConstraint(statePill, 10, 13)
	statePill.Parent = row

	local wId = worker.Id
	row.Activated:Connect(function()
		if busy then
			return
		end
		if selectedWorkerId == wId then
			selectedWorkerId = nil
		else
			selectedWorkerId = wId
		end
		updateSplitLayout(true)
		refreshAll()
	end)

	return {
		Root = row,
		Stroke = stroke,
		LevelBadge = levelBadge,
		StatusLabel = statusLbl,
		XpFill = xpFill,
		XpText = xpText,
		StatePill = statePill,
		StatePillStroke = statePillStroke,
		WorkerId = wId,
	}
end

local function refreshTeamList()
	local workers = getWorkersMap()
	local assignedLookup = buildAssignedSlotLookup()
	local gridSlots = if currentState and typeof(currentState.GridSlots) == "table" then currentState.GridSlots else nil
	local sortedIds = getSortedWorkerIds()
	local fingerprint = table.concat(sortedIds, ",")

	if fingerprint ~= lastTeamFingerprint then
		for _, child in teamScroll:GetChildren() do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		table.clear(teamRefsById)
		for idx, wId in sortedIds do
			local rec = workers[wId]
			if rec then
				teamRefsById[wId] = createTeamRow(rec, idx)
			end
		end
		lastTeamFingerprint = fingerprint
	end

	emptyTeamLabel.Visible = (#sortedIds == 0)

	for _, wId in sortedIds do
		local rec = workers[wId]
		local refs = teamRefsById[wId]
		if rec and refs then
			local mult = WorkerConfig.GetEffectiveMultiplier(rec.RoleId, rec.Level)
			local multStr = string.format("x%.2f", mult)
			local assignedSlot = assignedLookup[wId]
			local isMax = rec.Level >= WorkerConfig.MaxLevel
			local isSelected = (selectedWorkerId == wId)

			refs.LevelBadge.Text = if isMax then "MAX" else ("Lv." .. tostring(rec.Level))
			refs.LevelBadge.TextColor3 = Color3.fromHex(if isMax then "#39FF88" else "#FFD147")

			if assignedSlot then
				local slotRate = GridConfig.PreviewWorkerAutoRate(gridSlots, assignedSlot, rec.RoleId, rec.Level)
				refs.StatusLabel.Text = multStr .. " • Slot " .. tostring(assignedSlot) .. " (+" .. ItemCatalog.FormatNumber(slotRate) .. "/s)"
				refs.StatusLabel.TextColor3 = Color3.fromHex("#39FF88")
			else
				refs.StatusLabel.Text = multStr .. " Slop • Idle"
				refs.StatusLabel.TextColor3 = Color3.fromHex("#A9B4C7")
			end

			if isSelected then
				refs.Stroke.Color = Color3.fromHex("#38E8FF")
				refs.Stroke.Thickness = 3
				refs.Root.BackgroundColor3 = Color3.fromHex("#233044")
				refs.StatePill.Text = "VIEWING"
				refs.StatePill.BackgroundColor3 = Color3.fromHex("#19404F")
				refs.StatePill.TextColor3 = Color3.fromHex("#38E8FF")
				refs.StatePillStroke.Color = Color3.fromHex("#38E8FF")
			elseif assignedSlot then
				refs.Stroke.Color = Color3.fromHex("#22C55E")
				refs.Stroke.Thickness = 2
				refs.Root.BackgroundColor3 = Color3.fromHex("#1E2636")
				refs.StatePill.Text = "ACTIVE"
				refs.StatePill.BackgroundColor3 = Color3.fromHex("#17472A")
				refs.StatePill.TextColor3 = Color3.fromHex("#39FF88")
				refs.StatePillStroke.Color = Color3.fromHex("#22C55E")
			else
				refs.Stroke.Color = Color3.fromHex("#2B364C")
				refs.Stroke.Thickness = 2
				refs.Root.BackgroundColor3 = Color3.fromHex("#1E2636")
				refs.StatePill.Text = "IDLE"
				refs.StatePill.BackgroundColor3 = Color3.fromHex("#141923")
				refs.StatePill.TextColor3 = Color3.fromHex("#94A3B8")
				refs.StatePillStroke.Color = Color3.fromHex("#2B364C")
			end

			if isMax then
				refs.XpFill.Size = UDim2.fromScale(1, 1)
				refs.XpFill.BackgroundColor3 = Color3.fromHex("#FFD147")
				refs.XpText.Text = "MAX LEVEL"
			else
				local reqXp = WorkerConfig.GetXpForNextLevel(rec.Level)
				local ratio = math.clamp(rec.XP / math.max(1, reqXp), 0, 1)
				refs.XpFill.Size = UDim2.new(ratio, 0, 1, 0)
				refs.XpFill.BackgroundColor3 = Color3.fromHex(if assignedSlot then "#22C55E" else "#38E8FF")
				refs.XpText.Text = tostring(rec.XP) .. " / " .. tostring(reqXp) .. " XP"
			end
		end
	end

	if activeTab == "MyTeam" and selectedWorkerId and workers[selectedWorkerId] then
		WorkerProfilePanel.Update(workers[selectedWorkerId], currentState)
	end
end

local function refreshHireList()
	local workers = getWorkersMap()
	local cash = if currentState then (currentState.Cash or 0) else 0
	local rosterCount = 0
	local roleCounts: { [string]: number } = {}
	for _, rec in workers do
		rosterCount += 1
		roleCounts[rec.RoleId] = (roleCounts[rec.RoleId] or 0) + 1
	end
	local isFull = rosterCount >= WorkerConfig.MaxRosterSize

	for roleId, refs in hireRefsByRole do
		local owned = roleCounts[roleId] or 0
		refs.OwnedLabel.Text = "Owned: " .. tostring(owned)
		refs.OwnedLabel.Visible = owned > 0

		local def = refs.RoleDef
		if isFull then
			refs.HireButton.BackgroundColor3 = Color3.fromHex("#2A3346")
			refs.HireButton.TextColor3 = Color3.fromHex("#94A3B8")
			refs.HireButton.Text = "ROSTER FULL"
			refs.HireStroke.Color = Color3.fromHex("#2B364C")
		elseif cash >= def.HirePrice then
			refs.HireButton.BackgroundColor3 = Color3.fromHex("#FFD147")
			refs.HireButton.TextColor3 = Color3.fromHex("#0F172A")
			refs.HireButton.Text = "HIRE • " .. ItemCatalog.FormatNumber(def.HirePrice)
			refs.HireStroke.Color = Color3.fromHex("#FFF3C4")
		else
			refs.HireButton.BackgroundColor3 = Color3.fromHex("#2A3346")
			refs.HireButton.TextColor3 = Color3.fromHex("#FF5A5F")
			refs.HireButton.Text = "Need " .. ItemCatalog.FormatNumber(def.HirePrice)
			refs.HireStroke.Color = Color3.fromHex("#FF5A5F")
		end
	end

	local bannerWorker = if justHiredWorkerId then workers[justHiredWorkerId] else nil
	if bannerWorker and activeTab == "Hire" then
		justHiredBanner.Visible = true
		justHiredBanner.Text = "Hired " .. bannerWorker.Name .. "! Tap to open Profile ->"
	else
		justHiredBanner.Visible = false
	end
end

refreshAll = function()
	if not modalGui or not modalGui.Enabled then
		return
	end
	local cash = if currentState then (currentState.Cash or 0) else 0
	local workers = getWorkersMap()
	local rosterCount = 0
	for _ in workers do
		rosterCount += 1
	end

	cashBadgeLabel.Text = ItemCatalog.FormatNumber(cash) .. " Cash"
	rosterBadgeLabel.Text = tostring(rosterCount) .. " / " .. tostring(WorkerConfig.MaxRosterSize)
	tabMyTeam.Text = "My Team (" .. tostring(rosterCount) .. ")"

	teamScroll.Visible = (activeTab == "MyTeam")
	hireScroll.Visible = (activeTab == "Hire")
	refreshTeamList()
	refreshHireList()
end

function WorkerManagerController.IsOpen(): boolean
	return modalGui ~= nil and modalGui.Enabled
end

function WorkerManagerController.Open(initialTab: ("MyTeam" | "Hire")?, selectWorkerId: string?)
	if not modalGui then
		return
	end
	selectedWorkerId = selectWorkerId
	justHiredWorkerId = nil
	WorkerProfilePanel.ResetConfirm()
	modalGui.Enabled = true
	setTab(initialTab or activeTab, false)
end

function WorkerManagerController.Close()
	if modalGui then
		selectedWorkerId = nil
		justHiredWorkerId = nil
		WorkerProfilePanel.ResetConfirm()
		profileFrame.Visible = false
		modalGui.Enabled = false
	end
end

function WorkerManagerController.Toggle()
	if WorkerManagerController.IsOpen() then
		WorkerManagerController.Close()
	else
		WorkerManagerController.Open()
	end
end

function WorkerManagerController.ApplyState(state: { [string]: any })
	if not state or state.Ready ~= true then
		return
	end
	currentState = state
	if modalGui and modalGui.Enabled then
		local workers = getWorkersMap()
		if selectedWorkerId and not workers[selectedWorkerId] then
			selectedWorkerId = nil
			updateSplitLayout(true)
		end
		refreshAll()
	end
end

local function buildHireCards()
	for idx, def in WorkerConfig.GetSortedRoles() do
		local card = Instance.new("Frame")
		card.Name = "Hire_" .. def.Id
		card.LayoutOrder = idx
		card.Size = UDim2.new(1, 0, 0, 100)
		card.BackgroundColor3 = Color3.fromHex("#1E2636")
		addCorner(card, 12)
		addStroke(card, "#2B364C", 2)
		card.Parent = hireScroll

		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, 10)
		pad.PaddingBottom = UDim.new(0, 10)
		pad.PaddingLeft = UDim.new(0, 12)
		pad.PaddingRight = UDim.new(0, 12)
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

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Name = "NameLabel"
		nameLbl.Position = UDim2.fromOffset(54, 0)
		nameLbl.Size = UDim2.new(1, -214, 0, 26)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.TextColor3 = Color3.fromHex("#FFFFFF")
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextScaled = true
		nameLbl.Text = def.Name
		addTextConstraint(nameLbl, 13, 20)
		nameLbl.Parent = card

		local statLbl = Instance.new("TextLabel")
		statLbl.Name = "StatLabel"
		statLbl.Position = UDim2.fromOffset(54, 28)
		statLbl.Size = UDim2.new(1, -214, 0, 22)
		statLbl.BackgroundTransparency = 1
		statLbl.Font = Enum.Font.GothamMedium
		statLbl.TextColor3 = Color3.fromHex(def.AccentHex)
		statLbl.TextXAlignment = Enum.TextXAlignment.Left
		statLbl.TextScaled = true
		statLbl.Text = string.format("Base x%.2f • +%.2f/Lv", def.BaseMultiplier, def.SkillBonusPerLevel)
		addTextConstraint(statLbl, 11, 16)
		statLbl.Parent = card

		local ownedLbl = Instance.new("TextLabel")
		ownedLbl.Name = "OwnedLabel"
		ownedLbl.Position = UDim2.fromOffset(0, 54)
		ownedLbl.Size = UDim2.fromOffset(88, 22)
		ownedLbl.BackgroundColor3 = Color3.fromHex("#141923")
		ownedLbl.Font = Enum.Font.GothamBold
		ownedLbl.TextColor3 = Color3.fromHex("#39FF88")
		ownedLbl.TextScaled = true
		ownedLbl.Visible = false
		addCorner(ownedLbl, 6)
		addStroke(ownedLbl, "#39FF88", 1)
		addTextConstraint(ownedLbl, 10, 13)
		ownedLbl.Parent = card

		local hireBtn = Instance.new("TextButton")
		hireBtn.Name = "HireButton"
		hireBtn.AnchorPoint = Vector2.new(1, 0.5)
		hireBtn.Position = UDim2.new(1, 0, 0.5, 0)
		hireBtn.Size = UDim2.fromOffset(146, 50)
		hireBtn.AutoButtonColor = false
		hireBtn.Font = Enum.Font.GothamBold
		hireBtn.TextScaled = true
		addCorner(hireBtn, 10)
		local hireStroke = addStroke(hireBtn, "#2B364C", 2)
		addTextConstraint(hireBtn, 12, 18)
		hireBtn.Parent = card

		local roleId = def.Id
		hireBtn.Activated:Connect(function()
			if busy or not callbacks then
				return
			end
			busy = true
			local res = callbacks.OnHireWorker(roleId)
			busy = false
			if res and res.Success and typeof(res.Worker) == "table" and res.Worker.Id then
				justHiredWorkerId = res.Worker.Id
			end
			refreshAll()
		end)

		hireRefsByRole[roleId] = {
			Root = card,
			OwnedLabel = ownedLbl,
			HireButton = hireBtn,
			HireStroke = hireStroke,
			RoleDef = def,
		}
	end
end

local function createScrollFrame(name: string, barColorHex: string, visible: boolean): ScrollingFrame
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = name
	scroll.Position = UDim2.fromOffset(0, 138)
	scroll.Size = UDim2.new(1, 0, 1, -138)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = Color3.fromHex(barColorHex)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.Visible = visible
	scroll.Parent = sheet

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 3)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 3)
	pad.PaddingRight = UDim.new(0, 3)
	pad.Parent = scroll

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll

	return scroll
end

function WorkerManagerController.Init(workerCallbacks: WorkerCallbacks)
	callbacks = workerCallbacks
	table.clear(teamRefsById)
	table.clear(hireRefsByRole)
	lastTeamFingerprint = ""
	selectedWorkerId = nil

	local existing = playerGui:FindFirstChild("AISlopWorkerModal")
	if existing then
		existing:Destroy()
	end

	modalGui = Instance.new("ScreenGui")
	modalGui.Name = "AISlopWorkerModal"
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

	modalContainer = Instance.new("Frame")
	modalContainer.Name = "ModalContainer"
	modalContainer.AnchorPoint = Vector2.new(0.5, 0.5)
	modalContainer.Position = UDim2.fromScale(0.5, 0.5)
	modalContainer.Size = UDim2.fromScale(0.92, 0.80)
	modalContainer.BackgroundTransparency = 1
	modalContainer.Parent = modalGui

	local sizeCap = Instance.new("UISizeConstraint")
	sizeCap.MinSize = Vector2.new(300, 340)
	sizeCap.MaxSize = Vector2.new(920, 580)
	sizeCap.Parent = modalContainer

	profileFrame = WorkerProfilePanel.Create(modalContainer, {
		OnStartAssignMode = function(workerId: string)
			if callbacks then
				callbacks.OnStartAssignMode(workerId)
			end
		end,
		OnFireWorker = function(workerId: string)
			if not callbacks then
				return { Success = false }
			end
			local res = callbacks.OnFireWorker(workerId)
			if res and res.Success then
				selectedWorkerId = nil
				updateSplitLayout(true)
				refreshAll()
			end
			return res
		end,
		OnClose = function()
			selectedWorkerId = nil
			updateSplitLayout(true)
			refreshAll()
		end,
	})

	sheet = Instance.new("Frame")
	sheet.Name = "Sheet"
	sheet.AnchorPoint = Vector2.new(0.5, 0.5)
	sheet.Position = UDim2.fromScale(0.5, 0.5)
	sheet.Size = UDim2.new(0.84, 0, 1, 0)
	sheet.BackgroundColor3 = Color3.fromHex("#141923")
	sheet.Active = true
	addCorner(sheet, 12)
	addStroke(sheet, "#2B364C", 2)
	sheet.Parent = modalContainer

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
	title.Size = UDim2.new(0.38, 0, 1, 0)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextColor3 = Color3.fromHex("#FFFFFF")
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextScaled = true
	title.Text = "WORKERS"
	addTextConstraint(title, 16, 26)
	title.Parent = header

	rosterBadgeFrame = Instance.new("Frame")
	rosterBadgeFrame.Name = "RosterBadge"
	rosterBadgeFrame.AnchorPoint = Vector2.new(1, 0.5)
	rosterBadgeFrame.Position = UDim2.new(1, -186, 0.5, 0)
	rosterBadgeFrame.Size = UDim2.fromOffset(98, 34)
	rosterBadgeFrame.BackgroundColor3 = Color3.fromHex("#1E2636")
	addCorner(rosterBadgeFrame, 10)
	addStroke(rosterBadgeFrame, "#38E8FF", 2)
	rosterBadgeFrame.Parent = header

	rosterBadgeLabel = Instance.new("TextLabel")
	rosterBadgeLabel.Size = UDim2.new(1, -8, 1, -6)
	rosterBadgeLabel.Position = UDim2.fromOffset(4, 3)
	rosterBadgeLabel.BackgroundTransparency = 1
	rosterBadgeLabel.Font = Enum.Font.GothamBold
	rosterBadgeLabel.TextColor3 = Color3.fromHex("#38E8FF")
	rosterBadgeLabel.TextScaled = true
	rosterBadgeLabel.Text = "0 / 15"
	addTextConstraint(rosterBadgeLabel, 10, 16)
	rosterBadgeLabel.Parent = rosterBadgeFrame

	cashBadgeFrame = Instance.new("Frame")
	cashBadgeFrame.Name = "CashBadge"
	cashBadgeFrame.AnchorPoint = Vector2.new(1, 0.5)
	cashBadgeFrame.Position = UDim2.new(1, -54, 0.5, 0)
	cashBadgeFrame.Size = UDim2.fromOffset(124, 34)
	cashBadgeFrame.BackgroundColor3 = Color3.fromHex("#1E2636")
	addCorner(cashBadgeFrame, 10)
	addStroke(cashBadgeFrame, "#FFD147", 2)
	cashBadgeFrame.Parent = header

	cashBadgeLabel = Instance.new("TextLabel")
	cashBadgeLabel.Size = UDim2.new(1, -8, 1, -6)
	cashBadgeLabel.Position = UDim2.fromOffset(4, 3)
	cashBadgeLabel.BackgroundTransparency = 1
	cashBadgeLabel.Font = Enum.Font.GothamBold
	cashBadgeLabel.TextColor3 = Color3.fromHex("#FFD147")
	cashBadgeLabel.TextScaled = true
	cashBadgeLabel.Text = "0 Cash"
	addTextConstraint(cashBadgeLabel, 10, 16)
	cashBadgeLabel.Parent = cashBadgeFrame

	closeButton = Instance.new("TextButton")
	closeButton.Name = "CloseButton"
	closeButton.AnchorPoint = Vector2.new(1, 0.5)
	closeButton.Position = UDim2.new(1, 0, 0.5, 0)
	closeButton.Size = UDim2.fromOffset(46, 46)
	closeButton.BackgroundColor3 = Color3.fromHex("#1E2636")
	closeButton.Font = Enum.Font.GothamBold
	closeButton.TextColor3 = Color3.fromHex("#FF5A5F")
	closeButton.TextScaled = true
	closeButton.Text = "X"
	addCorner(closeButton, 10)
	addStroke(closeButton, "#FF5A5F", 2)
	addTextConstraint(closeButton, 16, 24)
	closeButton.Parent = header

	-- Tabs
	local tabBar = Instance.new("Frame")
	tabBar.Name = "TabBar"
	tabBar.Position = UDim2.fromOffset(0, 56)
	tabBar.Size = UDim2.new(1, 0, 0, 46)
	tabBar.BackgroundTransparency = 1
	tabBar.Parent = sheet

	tabMyTeam = Instance.new("TextButton")
	tabMyTeam.Name = "Tab_MyTeam"
	tabMyTeam.Size = UDim2.new(0.5, -4, 1, 0)
	tabMyTeam.BackgroundColor3 = Color3.fromHex("#1E2636")
	tabMyTeam.AutoButtonColor = false
	tabMyTeam.Font = Enum.Font.GothamBold
	tabMyTeam.TextColor3 = Color3.fromHex("#FFFFFF")
	tabMyTeam.TextScaled = true
	tabMyTeam.Text = "My Team (0)"
	addCorner(tabMyTeam, 10)
	tabMyTeamStroke = addStroke(tabMyTeam, "#FFD147", 3)
	addTextConstraint(tabMyTeam, 13, 19)
	tabMyTeam.Parent = tabBar

	tabHire = Instance.new("TextButton")
	tabHire.Name = "Tab_Hire"
	tabHire.Position = UDim2.new(0.5, 4, 0, 0)
	tabHire.Size = UDim2.new(0.5, -4, 1, 0)
	tabHire.BackgroundColor3 = Color3.fromHex("#1E2636")
	tabHire.AutoButtonColor = false
	tabHire.Font = Enum.Font.GothamBold
	tabHire.TextColor3 = Color3.fromHex("#A9B4C7")
	tabHire.TextScaled = true
	tabHire.Text = "Hire Staff"
	addCorner(tabHire, 10)
	tabHireStroke = addStroke(tabHire, "#2B364C", 2)
	addTextConstraint(tabHire, 13, 19)
	tabHire.Parent = tabBar

	subHeaderLabel = Instance.new("TextLabel")
	subHeaderLabel.Name = "SubHeader"
	subHeaderLabel.Position = UDim2.fromOffset(2, 108)
	subHeaderLabel.Size = UDim2.new(1, -4, 0, 22)
	subHeaderLabel.BackgroundTransparency = 1
	subHeaderLabel.Font = Enum.Font.GothamMedium
	subHeaderLabel.TextColor3 = Color3.fromHex("#94A3B8")
	subHeaderLabel.TextXAlignment = Enum.TextXAlignment.Left
	subHeaderLabel.TextScaled = true
	addTextConstraint(subHeaderLabel, 10, 14)
	subHeaderLabel.Parent = sheet

	justHiredBanner = Instance.new("TextButton")
	justHiredBanner.Name = "JustHiredBanner"
	justHiredBanner.Position = UDim2.fromOffset(0, 106)
	justHiredBanner.Size = UDim2.new(1, 0, 0, 28)
	justHiredBanner.BackgroundColor3 = Color3.fromHex("#22C55E")
	justHiredBanner.Font = Enum.Font.GothamBold
	justHiredBanner.TextColor3 = Color3.fromHex("#0F172A")
	justHiredBanner.TextScaled = true
	justHiredBanner.Visible = false
	addCorner(justHiredBanner, 8)
	addTextConstraint(justHiredBanner, 12, 15)
	justHiredBanner.Parent = sheet

	teamScroll = createScrollFrame("TeamScroll", "#38E8FF", true)
	emptyTeamLabel = Instance.new("TextLabel")
	emptyTeamLabel.Name = "EmptyTeamLabel"
	emptyTeamLabel.Size = UDim2.new(1, 0, 0, 120)
	emptyTeamLabel.BackgroundColor3 = Color3.fromHex("#1E2636")
	emptyTeamLabel.Font = Enum.Font.GothamMedium
	emptyTeamLabel.TextColor3 = Color3.fromHex("#A9B4C7")
	emptyTeamLabel.TextWrapped = true
	emptyTeamLabel.TextScaled = true
	emptyTeamLabel.Text = "No workers hired yet! Switch to 'Hire Staff' to hire your first AI worker."
	addCorner(emptyTeamLabel, 12)
	addStroke(emptyTeamLabel, "#2B364C", 1)
	addTextConstraint(emptyTeamLabel, 13, 18)
	emptyTeamLabel.Parent = teamScroll

	hireScroll = createScrollFrame("HireScroll", "#FFD147", false)
	buildHireCards()

	tabMyTeam.Activated:Connect(function()
		setTab("MyTeam", true)
	end)
	tabHire.Activated:Connect(function()
		setTab("Hire", true)
	end)
	justHiredBanner.Activated:Connect(function()
		if justHiredWorkerId then
			selectedWorkerId = justHiredWorkerId
			justHiredWorkerId = nil
			setTab("MyTeam", true)
		end
	end)
	scrim.Activated:Connect(WorkerManagerController.Close)
	closeButton.Activated:Connect(WorkerManagerController.Close)

	local cam = Workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			updateSplitLayout(false)
		end)
	end
	updateSplitLayout(false)
end

return WorkerManagerController
