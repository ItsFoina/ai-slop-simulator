--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GridConfig = require(Shared:WaitForChild("GridConfig"))
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local WorkerConfig = require(Shared:WaitForChild("WorkerConfig"))
local SkillTreeConfig = require(Shared:WaitForChild("SkillTreeConfig"))

local WorkerProfilePanel = require(script.Parent:WaitForChild("WorkerProfilePanel"))

local WorkerManagerController = {}

export type WorkerCallbacks = {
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

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local modalGui: ScreenGui
local modalContainer: Frame
local profileFrame: Frame
local sheet: Frame
local headerTitle: TextLabel
local rosterBadgeLabel: TextLabel
local rosterBadgeFrame: Frame
local closeButton: TextButton
local teamScroll: ScrollingFrame
local emptyTeamLabel: TextLabel

local selectedWorkerId: string? = nil
local lastTeamFingerprint = ""
local splitTween: Tween? = nil
local busy = false
local currentState: { [string]: any }? = nil
local callbacks: WorkerCallbacks? = nil

local teamRefsById: { [string]: TeamRowRefs } = {}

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
	if selectedWorkerId and not workers[selectedWorkerId] then
		selectedWorkerId = nil
	end
	local hasSelection = (selectedWorkerId ~= nil) and (workers[selectedWorkerId] ~= nil)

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
	rosterBadgeFrame.Size = UDim2.fromOffset(if compactHeader then 78 else 98, 34)
	rosterBadgeFrame.Position = UDim2.new(1, -54, 0.5, 0)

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
			local isRoaming = WorkerConfig.IsRoamingRole(rec.RoleId)
			local isServerEng = WorkerConfig.IsServerEngineer(rec.RoleId)
			local roamAccent = if isServerEng then "#39FF88" else "#FF9F1C"
			local mult = WorkerConfig.GetEffectiveMultiplier(rec.RoleId, rec.Level)
			local multStr = string.format("x%.2f", mult)
			local assignedSlot = if isRoaming then nil else assignedLookup[wId]
			local isMax = rec.Level >= WorkerConfig.MaxLevel
			local isSelected = (selectedWorkerId == wId)

			refs.LevelBadge.Text = if isMax then "MAX" else ("Lv." .. tostring(rec.Level))
			refs.LevelBadge.TextColor3 = Color3.fromHex(if isMax then "#39FF88" else "#FFD147")

			if isRoaming then
				local fixSec = WorkerConfig.GetRepairDuration(rec.RoleId, rec.Level)
				local actionLabel = if isServerEng then "Auto-Fix Server" else "Auto-Fix VGA"
				refs.StatusLabel.Text = string.format("%s • %.1fs Fix • Patrol", actionLabel, fixSec)
				refs.StatusLabel.TextColor3 = Color3.fromHex(roamAccent)
			elseif assignedSlot then
				local customPCs = if currentState and typeof(currentState.CustomPCs) == "table" then currentState.CustomPCs else nil
				local overclockMode = if currentState then currentState.OverclockMode else nil
				local brokenSlots = if currentState and typeof(currentState.BrokenSlots) == "table" then currentState.BrokenSlots else nil
				local llmLevel = if currentState then currentState.LLMLevel else nil
				local skillLevels = if currentState and typeof(currentState.SkillLevels) == "table" then currentState.SkillLevels else nil
				local slotRate = GridConfig.PreviewWorkerAutoRate(gridSlots, assignedSlot, rec.RoleId, rec.Level, customPCs, overclockMode, brokenSlots, llmLevel, skillLevels)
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
			elseif isRoaming then
				refs.Stroke.Color = Color3.fromHex(roamAccent)
				refs.Stroke.Thickness = 2
				refs.Root.BackgroundColor3 = Color3.fromHex("#1E2636")
				refs.StatePill.Text = "PATROL"
				refs.StatePill.BackgroundColor3 = Color3.fromHex(if isServerEng then "#113D26" else "#3D2A0D")
				refs.StatePill.TextColor3 = Color3.fromHex(roamAccent)
				refs.StatePillStroke.Color = Color3.fromHex(roamAccent)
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
				refs.XpFill.BackgroundColor3 = Color3.fromHex(if isRoaming then roamAccent elseif assignedSlot then "#22C55E" else "#38E8FF")
				refs.XpText.Text = tostring(rec.XP) .. " / " .. tostring(reqXp) .. " XP"
			end
		end
	end

	if selectedWorkerId and workers[selectedWorkerId] then
		WorkerProfilePanel.Update(workers[selectedWorkerId], currentState)
	end
end

refreshAll = function()
	if not modalGui or not modalGui.Enabled then
		return
	end
	local workers = getWorkersMap()
	local rosterCount = 0
	for _ in workers do
		rosterCount += 1
	end
	local skillLevels = if currentState and typeof(currentState.SkillLevels) == "table" then currentState.SkillLevels else nil
	local maxWorkers = if currentState and typeof(currentState.MaxWorkers) == "number"
		then currentState.MaxWorkers
		else SkillTreeConfig.GetMaxWorkers(skillLevels)

	headerTitle.Text = "MY TEAM (" .. tostring(rosterCount) .. ")"
	rosterBadgeLabel.Text = tostring(rosterCount) .. " / " .. tostring(maxWorkers)
	refreshTeamList()
end

function WorkerManagerController.IsOpen(): boolean
	return modalGui ~= nil and modalGui.Enabled
end

function WorkerManagerController.Open(selectWorkerId: string?)
	if not modalGui then
		return
	end
	selectedWorkerId = selectWorkerId
	WorkerProfilePanel.ResetConfirm()
	modalGui.Enabled = true
	updateSplitLayout(false)
	refreshAll()
end

function WorkerManagerController.Close()
	if modalGui then
		selectedWorkerId = nil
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

function WorkerManagerController.Init(workerCallbacks: WorkerCallbacks)
	callbacks = workerCallbacks
	table.clear(teamRefsById)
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

	headerTitle = Instance.new("TextLabel")
	headerTitle.Name = "HeaderTitle"
	headerTitle.Size = UDim2.new(0.52, 0, 1, 0)
	headerTitle.BackgroundTransparency = 1
	headerTitle.Font = Enum.Font.GothamBold
	headerTitle.TextColor3 = Color3.fromHex("#FFFFFF")
	headerTitle.TextXAlignment = Enum.TextXAlignment.Left
	headerTitle.TextScaled = true
	headerTitle.Text = "MY TEAM (0)"
	addTextConstraint(headerTitle, 16, 26)
	headerTitle.Parent = header

	rosterBadgeFrame = Instance.new("Frame")
	rosterBadgeFrame.Name = "RosterBadge"
	rosterBadgeFrame.AnchorPoint = Vector2.new(1, 0.5)
	rosterBadgeFrame.Position = UDim2.new(1, -54, 0.5, 0)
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

	local subHeaderLabel = Instance.new("TextLabel")
	subHeaderLabel.Name = "SubHeader"
	subHeaderLabel.Position = UDim2.fromOffset(2, 54)
	subHeaderLabel.Size = UDim2.new(1, -4, 0, 22)
	subHeaderLabel.BackgroundTransparency = 1
	subHeaderLabel.Font = Enum.Font.GothamMedium
	subHeaderLabel.TextColor3 = Color3.fromHex("#94A3B8")
	subHeaderLabel.TextXAlignment = Enum.TextXAlignment.Left
	subHeaderLabel.TextScaled = true
	subHeaderLabel.Text = "Select a worker to view profile • Hire more at Town Shop Hub"
	addTextConstraint(subHeaderLabel, 10, 14)
	subHeaderLabel.Parent = sheet

	teamScroll = Instance.new("ScrollingFrame")
	teamScroll.Name = "TeamScroll"
	teamScroll.Position = UDim2.fromOffset(0, 82)
	teamScroll.Size = UDim2.new(1, 0, 1, -82)
	teamScroll.BackgroundTransparency = 1
	teamScroll.BorderSizePixel = 0
	teamScroll.ScrollBarThickness = 6
	teamScroll.ScrollBarImageColor3 = Color3.fromHex("#38E8FF")
	teamScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	teamScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	teamScroll.Parent = sheet

	local scrollPad = Instance.new("UIPadding")
	scrollPad.PaddingTop = UDim.new(0, 3)
	scrollPad.PaddingBottom = UDim.new(0, 4)
	scrollPad.PaddingLeft = UDim.new(0, 3)
	scrollPad.PaddingRight = UDim.new(0, 3)
	scrollPad.Parent = teamScroll

	local teamLayout = Instance.new("UIListLayout")
	teamLayout.Padding = UDim.new(0, 10)
	teamLayout.SortOrder = Enum.SortOrder.LayoutOrder
	teamLayout.Parent = teamScroll

	emptyTeamLabel = Instance.new("TextLabel")
	emptyTeamLabel.Name = "EmptyTeamLabel"
	emptyTeamLabel.Size = UDim2.new(1, 0, 0, 120)
	emptyTeamLabel.BackgroundColor3 = Color3.fromHex("#1E2636")
	emptyTeamLabel.Font = Enum.Font.GothamMedium
	emptyTeamLabel.TextColor3 = Color3.fromHex("#A9B4C7")
	emptyTeamLabel.TextWrapped = true
	emptyTeamLabel.TextScaled = true
	emptyTeamLabel.Text = "No workers yet! Visit HIRE STAFF at the Town Shop Hub to recruit."
	addCorner(emptyTeamLabel, 12)
	addStroke(emptyTeamLabel, "#2B364C", 1)
	addTextConstraint(emptyTeamLabel, 13, 18)
	emptyTeamLabel.Parent = teamScroll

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
