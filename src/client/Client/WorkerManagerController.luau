--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GridConfig = require(Shared:WaitForChild("GridConfig"))
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local WorkerConfig = require(Shared:WaitForChild("WorkerConfig"))

local WorkerManagerController = {}

export type WorkerCallbacks = {
	OnHireWorker: (roleId: string) -> { [string]: any },
	OnAssignWorker: (workerId: string, slotIndex: number) -> { [string]: any },
	OnUnassignWorker: (slotIndex: number) -> { [string]: any },
	OnOpenBuild: (() -> ())?,
}

type TeamRowRefs = {
	Root: Frame,
	Stroke: UIStroke,
	NameLabel: TextLabel,
	LevelBadge: TextLabel,
	StatusLabel: TextLabel,
	XpFill: Frame,
	XpText: TextLabel,
	AssignButton: TextButton,
	ChangeButton: TextButton,
	UnassignButton: TextButton,
	WorkerId: string,
}

type HireCardRefs = {
	Root: Frame,
	OwnedLabel: TextLabel,
	HireButton: TextButton,
	HireStroke: UIStroke,
	RoleDef: WorkerConfig.WorkerRoleDef,
}

type PickerRowRefs = {
	Root: Frame,
	SlotIndex: number,
	TitleLabel: TextLabel,
	DetailLabel: TextLabel,
	ActionButton: TextButton,
}

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local modalGui: ScreenGui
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
local pickerView: Frame
local pickerTitleLabel: TextLabel
local pickerBackButton: TextButton
local pickerScroll: ScrollingFrame
local pickerEmptyFrame: Frame
local pickerBuildButton: TextButton
local pickerTipLabel: TextLabel

local activeTab: "MyTeam" | "Hire" = "MyTeam"
local pickerWorkerId: string? = nil
local justHiredWorkerId: string? = nil
local lastTeamFingerprint = ""
local lastPickerFingerprint = ""
local busy = false
local currentState: { [string]: any }? = nil
local callbacks: WorkerCallbacks? = nil

local teamRefsById: { [string]: TeamRowRefs } = {}
local hireRefsByRole: { [string]: HireCardRefs } = {}
local pickerRefsBySlot: { [number]: PickerRowRefs } = {}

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

local function updateResponsiveLayout()
	if not sheet or not cashBadgeFrame or not rosterBadgeFrame then
		return
	end
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1024, 768)
	local isNarrow = vp.X < 540
	cashBadgeFrame.Size = UDim2.fromOffset(if isNarrow then 98 else 124, 34)
	cashBadgeFrame.Position = UDim2.new(1, -54, 0.5, 0)
	rosterBadgeFrame.Size = UDim2.fromOffset(if isNarrow then 82 else 98, 34)
	rosterBadgeFrame.Position = UDim2.new(1, if isNarrow then -158 else -186, 0.5, 0)
end

local refreshAll: () -> ()

local function setTab(tab: "MyTeam" | "Hire")
	activeTab = tab
	if pickerWorkerId == nil then
		teamScroll.Visible = (tab == "MyTeam")
		hireScroll.Visible = (tab == "Hire")
	end

	local teamActive = (tab == "MyTeam")
	tabMyTeam.TextColor3 = Color3.fromHex(if teamActive then "#FFFFFF" else "#A9B4C7")
	tabMyTeamStroke.Color = Color3.fromHex(if teamActive then "#FFD147" else "#2B364C")
	tabMyTeamStroke.Thickness = if teamActive then 3 else 2

	tabHire.TextColor3 = Color3.fromHex(if not teamActive then "#FFFFFF" else "#A9B4C7")
	tabHireStroke.Color = Color3.fromHex(if not teamActive then "#FFD147" else "#2B364C")
	tabHireStroke.Thickness = if not teamActive then 3 else 2

	if teamActive then
		subHeaderLabel.Text = "Assigned staff earn +1 XP/s while working (Max Lv." .. tostring(WorkerConfig.MaxLevel) .. ")"
	else
		subHeaderLabel.Text = "One-time hire fee • Permanent staff • Max " .. tostring(WorkerConfig.MaxRosterSize) .. " workers"
	end
	refreshAll()
end

local function openSlotPicker(workerId: string)
	local workers = getWorkersMap()
	if not workers[workerId] then
		return
	end
	pickerWorkerId = workerId
	justHiredWorkerId = nil
	lastPickerFingerprint = ""
	refreshAll()
end

local function closeSlotPicker()
	pickerWorkerId = nil
	lastPickerFingerprint = ""
	refreshAll()
end

local function createTeamRow(worker: WorkerConfig.WorkerRecord, layoutOrder: number): TeamRowRefs
	local roleDef = WorkerConfig.GetRole(worker.RoleId)
	local accentHex = if roleDef then roleDef.AccentHex else "#38E8FF"
	local iconText = if roleDef then roleDef.IconText else "WRK"
	local roleName = if roleDef then roleDef.Name else worker.RoleId

	local row = Instance.new("Frame")
	row.Name = "Worker_" .. worker.Id
	row.LayoutOrder = layoutOrder
	row.Size = UDim2.new(1, -6, 0, 98)
	row.BackgroundColor3 = Color3.fromHex("#1E2636")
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
	icon.Size = UDim2.fromOffset(42, 42)
	icon.Position = UDim2.fromOffset(0, 2)
	icon.BackgroundColor3 = Color3.fromHex(accentHex)
	icon.Font = Enum.Font.GothamBold
	icon.Text = iconText
	icon.TextColor3 = Color3.fromHex("#0F172A")
	icon.TextScaled = true
	addCorner(icon, 10)
	addTextConstraint(icon, 11, 16)
	icon.Parent = row

	local levelBadge = Instance.new("TextLabel")
	levelBadge.Name = "LevelBadge"
	levelBadge.Position = UDim2.fromOffset(0, 48)
	levelBadge.Size = UDim2.fromOffset(42, 22)
	levelBadge.BackgroundColor3 = Color3.fromHex("#141923")
	levelBadge.Font = Enum.Font.GothamBold
	levelBadge.TextColor3 = Color3.fromHex("#FFD147")
	levelBadge.TextScaled = true
	levelBadge.Text = "Lv.1"
	addCorner(levelBadge, 6)
	addStroke(levelBadge, "#FFD147", 1)
	addTextConstraint(levelBadge, 10, 13)
	levelBadge.Parent = row

	local infoCol = Instance.new("Frame")
	infoCol.Name = "InfoCol"
	infoCol.Position = UDim2.fromOffset(52, 0)
	infoCol.Size = UDim2.new(1, -168, 1, 0)
	infoCol.BackgroundTransparency = 1
	infoCol.Parent = row

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Name = "NameLabel"
	nameLbl.Size = UDim2.new(1, 0, 0, 24)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.TextColor3 = Color3.fromHex("#FFFFFF")
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextScaled = true
	nameLbl.Text = worker.Name .. " • " .. roleName
	addTextConstraint(nameLbl, 12, 18)
	nameLbl.Parent = infoCol

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Name = "StatusLabel"
	statusLbl.Position = UDim2.fromOffset(0, 26)
	statusLbl.Size = UDim2.new(1, 0, 0, 22)
	statusLbl.BackgroundTransparency = 1
	statusLbl.Font = Enum.Font.GothamMedium
	statusLbl.TextColor3 = Color3.fromHex("#A9B4C7")
	statusLbl.TextXAlignment = Enum.TextXAlignment.Left
	statusLbl.TextScaled = true
	statusLbl.Text = "Idle"
	addTextConstraint(statusLbl, 11, 15)
	statusLbl.Parent = infoCol

	local xpTrack = Instance.new("Frame")
	xpTrack.Name = "XpTrack"
	xpTrack.Position = UDim2.fromOffset(0, 54)
	xpTrack.Size = UDim2.new(1, 0, 0, 20)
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
	addTextConstraint(xpText, 10, 12)
	xpText.Parent = xpTrack

	local btnCol = Instance.new("Frame")
	btnCol.Name = "BtnCol"
	btnCol.AnchorPoint = Vector2.new(1, 0.5)
	btnCol.Position = UDim2.new(1, 0, 0.5, 0)
	btnCol.Size = UDim2.fromOffset(108, 78)
	btnCol.BackgroundTransparency = 1
	btnCol.Parent = row

	local assignBtn = Instance.new("TextButton")
	assignBtn.Name = "AssignButton"
	assignBtn.Position = UDim2.fromOffset(0, 14)
	assignBtn.Size = UDim2.fromOffset(108, 48)
	assignBtn.BackgroundColor3 = Color3.fromHex("#22C55E")
	assignBtn.AutoButtonColor = false
	assignBtn.Font = Enum.Font.GothamBold
	assignBtn.TextColor3 = Color3.fromHex("#0F172A")
	assignBtn.TextScaled = true
	assignBtn.Text = "Assign PC"
	addCorner(assignBtn, 9)
	addStroke(assignBtn, "#39FF88", 1.5)
	addTextConstraint(assignBtn, 12, 16)
	assignBtn.Parent = btnCol

	local changeBtn = Instance.new("TextButton")
	changeBtn.Name = "ChangeButton"
	changeBtn.Position = UDim2.fromOffset(0, 0)
	changeBtn.Size = UDim2.fromOffset(108, 36)
	changeBtn.BackgroundColor3 = Color3.fromHex("#141923")
	changeBtn.AutoButtonColor = false
	changeBtn.Font = Enum.Font.GothamBold
	changeBtn.TextColor3 = Color3.fromHex("#38E8FF")
	changeBtn.TextScaled = true
	changeBtn.Text = "Change PC"
	changeBtn.Visible = false
	addCorner(changeBtn, 8)
	addStroke(changeBtn, "#38E8FF", 1.5)
	addTextConstraint(changeBtn, 11, 14)
	changeBtn.Parent = btnCol

	local unassignBtn = Instance.new("TextButton")
	unassignBtn.Name = "UnassignButton"
	unassignBtn.Position = UDim2.fromOffset(0, 42)
	unassignBtn.Size = UDim2.fromOffset(108, 36)
	unassignBtn.BackgroundColor3 = Color3.fromHex("#141923")
	unassignBtn.AutoButtonColor = false
	unassignBtn.Font = Enum.Font.GothamBold
	unassignBtn.TextColor3 = Color3.fromHex("#FF5A5F")
	unassignBtn.TextScaled = true
	unassignBtn.Text = "Unassign"
	unassignBtn.Visible = false
	addCorner(unassignBtn, 8)
	addStroke(unassignBtn, "#FF5A5F", 1.5)
	addTextConstraint(unassignBtn, 11, 14)
	unassignBtn.Parent = btnCol

	local wId = worker.Id
	assignBtn.Activated:Connect(function()
		if not busy then
			openSlotPicker(wId)
		end
	end)
	changeBtn.Activated:Connect(function()
		if not busy then
			openSlotPicker(wId)
		end
	end)
	unassignBtn.Activated:Connect(function()
		if busy or not callbacks then
			return
		end
		local assignedLookup = buildAssignedSlotLookup()
		local slotIdx = assignedLookup[wId]
		if not slotIdx then
			return
		end
		busy = true
		callbacks.OnUnassignWorker(slotIdx)
		busy = false
	end)

	return {
		Root = row,
		Stroke = stroke,
		NameLabel = nameLbl,
		LevelBadge = levelBadge,
		StatusLabel = statusLbl,
		XpFill = xpFill,
		XpText = xpText,
		AssignButton = assignBtn,
		ChangeButton = changeBtn,
		UnassignButton = unassignBtn,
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
			if child:IsA("Frame") then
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
			local roleDef = WorkerConfig.GetRole(rec.RoleId)
			local roleName = if roleDef then roleDef.Name else rec.RoleId
			local mult = WorkerConfig.GetEffectiveMultiplier(rec.RoleId, rec.Level)
			local multStr = string.format("x%.2f", mult)
			local assignedSlot = assignedLookup[wId]
			local isMax = rec.Level >= WorkerConfig.MaxLevel

			refs.NameLabel.Text = rec.Name .. " • " .. roleName
			refs.LevelBadge.Text = if isMax then "MAX" else ("Lv." .. tostring(rec.Level))
			refs.LevelBadge.TextColor3 = Color3.fromHex(if isMax then "#39FF88" else "#FFD147")

			if assignedSlot then
				local slotRate = GridConfig.PreviewWorkerAutoRate(gridSlots, assignedSlot, rec.RoleId, rec.Level)
				refs.StatusLabel.Text = multStr .. " Slop • Slot " .. tostring(assignedSlot) .. " (+" .. ItemCatalog.FormatNumber(slotRate) .. "/s)"
				refs.StatusLabel.TextColor3 = Color3.fromHex("#39FF88")
				refs.Stroke.Color = Color3.fromHex("#22C55E")
				refs.AssignButton.Visible = false
				refs.ChangeButton.Visible = true
				refs.UnassignButton.Visible = true
			else
				refs.StatusLabel.Text = multStr .. " Slop • Idle (Tap Assign PC)"
				refs.StatusLabel.TextColor3 = Color3.fromHex("#A9B4C7")
				refs.Stroke.Color = Color3.fromHex("#2B364C")
				refs.AssignButton.Visible = true
				refs.ChangeButton.Visible = false
				refs.UnassignButton.Visible = false
			end

			if isMax then
				refs.XpFill.Size = UDim2.fromScale(1, 1)
				refs.XpFill.BackgroundColor3 = Color3.fromHex("#FFD147")
				refs.XpText.Text = "MAX LEVEL (" .. multStr .. ")"
			else
				local reqXp = WorkerConfig.GetXpForNextLevel(rec.Level)
				local ratio = math.clamp(rec.XP / math.max(1, reqXp), 0, 1)
				refs.XpFill.Size = UDim2.new(ratio, 0, 1, 0)
				refs.XpFill.BackgroundColor3 = Color3.fromHex(if assignedSlot then "#22C55E" else "#38E8FF")
				refs.XpText.Text = tostring(rec.XP) .. " / " .. tostring(reqXp) .. " XP"
			end
		end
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
	if bannerWorker and activeTab == "Hire" and pickerWorkerId == nil then
		justHiredBanner.Visible = true
		justHiredBanner.Text = "Hired " .. bannerWorker.Name .. "! Tap here to assign PC ->"
	else
		justHiredBanner.Visible = false
	end
end

local function createPickerRow(slotIndex: number, layoutOrder: number): PickerRowRefs
	local row = Instance.new("Frame")
	row.Name = "PickSlot_" .. tostring(slotIndex)
	row.LayoutOrder = layoutOrder
	row.Size = UDim2.new(1, -6, 0, 72)
	row.BackgroundColor3 = Color3.fromHex("#1E2636")
	addCorner(row, 10)
	addStroke(row, "#2B364C", 2)
	row.Parent = pickerScroll

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = row

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "TitleLabel"
	titleLbl.Size = UDim2.new(1, -124, 0, 26)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextColor3 = Color3.fromHex("#FFFFFF")
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextScaled = true
	addTextConstraint(titleLbl, 12, 18)
	titleLbl.Parent = row

	local detailLbl = Instance.new("TextLabel")
	detailLbl.Name = "DetailLabel"
	detailLbl.Position = UDim2.fromOffset(0, 28)
	detailLbl.Size = UDim2.new(1, -124, 0, 24)
	detailLbl.BackgroundTransparency = 1
	detailLbl.Font = Enum.Font.GothamMedium
	detailLbl.TextColor3 = Color3.fromHex("#39FF88")
	detailLbl.TextXAlignment = Enum.TextXAlignment.Left
	detailLbl.TextScaled = true
	addTextConstraint(detailLbl, 11, 15)
	detailLbl.Parent = row

	local actionBtn = Instance.new("TextButton")
	actionBtn.Name = "ActionButton"
	actionBtn.AnchorPoint = Vector2.new(1, 0.5)
	actionBtn.Position = UDim2.new(1, 0, 0.5, 0)
	actionBtn.Size = UDim2.fromOffset(112, 46)
	actionBtn.BackgroundColor3 = Color3.fromHex("#22C55E")
	actionBtn.AutoButtonColor = false
	actionBtn.Font = Enum.Font.GothamBold
	actionBtn.TextColor3 = Color3.fromHex("#0F172A")
	actionBtn.TextScaled = true
	actionBtn.Text = "ASSIGN"
	addCorner(actionBtn, 9)
	addStroke(actionBtn, "#39FF88", 1.5)
	addTextConstraint(actionBtn, 12, 16)
	actionBtn.Parent = row

	actionBtn.Activated:Connect(function()
		if busy or not callbacks or not pickerWorkerId then
			return
		end
		local assignedLookup = buildAssignedSlotLookup()
		if assignedLookup[pickerWorkerId] == slotIndex then
			return
		end
		busy = true
		local res = callbacks.OnAssignWorker(pickerWorkerId, slotIndex)
		busy = false
		if res and res.Success then
			closeSlotPicker()
		end
	end)

	return {
		Root = row,
		SlotIndex = slotIndex,
		TitleLabel = titleLbl,
		DetailLabel = detailLbl,
		ActionButton = actionBtn,
	}
end

local function refreshPickerView()
	local workers = getWorkersMap()
	local targetWorker = if pickerWorkerId then workers[pickerWorkerId] else nil
	if not targetWorker then
		pickerWorkerId = nil
		pickerView.Visible = false
		teamScroll.Visible = (activeTab == "MyTeam")
		hireScroll.Visible = (activeTab == "Hire")
		return
	end

	pickerView.Visible = true
	teamScroll.Visible = false
	hireScroll.Visible = false
	justHiredBanner.Visible = false

	pickerTitleLabel.Text = "Assign " .. targetWorker.Name .. " (Lv." .. tostring(targetWorker.Level) .. ") to PC"

	local gridSlots = if currentState and typeof(currentState.GridSlots) == "table" then currentState.GridSlots else {}
	local slotWorkers = getSlotWorkersMap()
	local placedPCSlots: { number } = {}
	local fpParts: { string } = {}

	for _, slotIdx in GridConfig.GetSlotsByType("PC") do
		local itemId = gridSlots[tostring(slotIdx)] or gridSlots[slotIdx]
		if ItemCatalog.IsPC(itemId) then
			table.insert(placedPCSlots, slotIdx)
			table.insert(fpParts, tostring(slotIdx) .. ":" .. tostring(itemId))
		end
	end

	local fp = table.concat(fpParts, ",")
	if fp ~= lastPickerFingerprint then
		for _, child in pickerScroll:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		table.clear(pickerRefsBySlot)
		for idx, slotIdx in placedPCSlots do
			pickerRefsBySlot[slotIdx] = createPickerRow(slotIdx, idx)
		end
		lastPickerFingerprint = fp
	end

	local hasPCs = (#placedPCSlots > 0)
	pickerScroll.Visible = hasPCs
	pickerTipLabel.Visible = hasPCs
	pickerEmptyFrame.Visible = not hasPCs

	for _, slotIdx in placedPCSlots do
		local refs = pickerRefsBySlot[slotIdx]
		local pcId = gridSlots[tostring(slotIdx)] or gridSlots[slotIdx]
		local pcDef = if pcId then ItemCatalog.GetItem(pcId) else nil
		local pcName = if pcDef then pcDef.Name else "PC"
		local currentWId = slotWorkers[tostring(slotIdx)] or slotWorkers[slotIdx]
		local previewRate = GridConfig.PreviewWorkerAutoRate(gridSlots, slotIdx, targetWorker.RoleId, targetWorker.Level)

		refs.TitleLabel.Text = "Slot " .. tostring(slotIdx) .. " • " .. pcName
		if currentWId == targetWorker.Id then
			refs.DetailLabel.Text = "Currently assigned here (+" .. ItemCatalog.FormatNumber(previewRate) .. "/s)"
			refs.DetailLabel.TextColor3 = Color3.fromHex("#38E8FF")
			refs.ActionButton.BackgroundColor3 = Color3.fromHex("#2A3346")
			refs.ActionButton.TextColor3 = Color3.fromHex("#38E8FF")
			refs.ActionButton.Text = "CURRENT"
		elseif currentWId and workers[currentWId] then
			local occupant = workers[currentWId]
			refs.DetailLabel.Text = "Occupied: " .. occupant.Name .. " (Lv." .. tostring(occupant.Level) .. ") -> +" .. ItemCatalog.FormatNumber(previewRate) .. "/s"
			refs.DetailLabel.TextColor3 = Color3.fromHex("#FFD147")
			refs.ActionButton.BackgroundColor3 = Color3.fromHex("#FFD147")
			refs.ActionButton.TextColor3 = Color3.fromHex("#0F172A")
			refs.ActionButton.Text = "REPLACE"
		else
			refs.DetailLabel.Text = "Empty PC • New output: +" .. ItemCatalog.FormatNumber(previewRate) .. "/s"
			refs.DetailLabel.TextColor3 = Color3.fromHex("#39FF88")
			refs.ActionButton.BackgroundColor3 = Color3.fromHex("#22C55E")
			refs.ActionButton.TextColor3 = Color3.fromHex("#0F172A")
			refs.ActionButton.Text = "ASSIGN"
		end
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

	if pickerWorkerId then
		refreshPickerView()
	else
		pickerView.Visible = false
		teamScroll.Visible = (activeTab == "MyTeam")
		hireScroll.Visible = (activeTab == "Hire")
		refreshTeamList()
		refreshHireList()
	end
end

function WorkerManagerController.IsOpen(): boolean
	return modalGui ~= nil and modalGui.Enabled
end

function WorkerManagerController.Open(initialTab: ("MyTeam" | "Hire")?)
	if not modalGui then
		return
	end
	pickerWorkerId = nil
	lastPickerFingerprint = ""
	modalGui.Enabled = true
	if initialTab then
		setTab(initialTab)
	else
		setTab(activeTab)
	end
end

function WorkerManagerController.Close()
	if modalGui then
		pickerWorkerId = nil
		justHiredWorkerId = nil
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
		refreshAll()
	end
end

local function buildHireCards()
	for idx, def in WorkerConfig.GetSortedRoles() do
		local card = Instance.new("Frame")
		card.Name = "Hire_" .. def.Id
		card.LayoutOrder = idx
		card.Size = UDim2.new(1, -6, 0, 102)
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

function WorkerManagerController.Init(workerCallbacks: WorkerCallbacks)
	callbacks = workerCallbacks
	table.clear(teamRefsById)
	table.clear(hireRefsByRole)
	table.clear(pickerRefsBySlot)
	lastTeamFingerprint = ""
	lastPickerFingerprint = ""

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

	sheet = Instance.new("Frame")
	sheet.Name = "Sheet"
	sheet.AnchorPoint = Vector2.new(0.5, 0.5)
	sheet.Position = UDim2.fromScale(0.5, 0.5)
	sheet.Size = UDim2.fromScale(0.86, 0.80)
	sheet.BackgroundColor3 = Color3.fromHex("#141923")
	sheet.Active = true
	addCorner(sheet, 12)
	addStroke(sheet, "#2B364C", 2)
	sheet.Parent = modalGui

	local sizeCap = Instance.new("UISizeConstraint")
	sizeCap.MinSize = Vector2.new(280, 340)
	sizeCap.MaxSize = Vector2.new(780, 580)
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
	title.Size = UDim2.new(0.36, 0, 1, 0)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextColor3 = Color3.fromHex("#FFFFFF")
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextScaled = true
	title.Text = "WORKERS"
	addTextConstraint(title, 18, 28)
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
	rosterBadgeLabel.Size = UDim2.new(1, -10, 1, -6)
	rosterBadgeLabel.Position = UDim2.fromOffset(5, 3)
	rosterBadgeLabel.BackgroundTransparency = 1
	rosterBadgeLabel.Font = Enum.Font.GothamBold
	rosterBadgeLabel.TextColor3 = Color3.fromHex("#38E8FF")
	rosterBadgeLabel.TextScaled = true
	rosterBadgeLabel.Text = "0 / 15"
	addTextConstraint(rosterBadgeLabel, 11, 17)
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
	addTextConstraint(tabMyTeam, 13, 20)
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
	addTextConstraint(tabHire, 13, 20)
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
	addTextConstraint(subHeaderLabel, 11, 14)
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

	-- My Team Scroll
	teamScroll = Instance.new("ScrollingFrame")
	teamScroll.Name = "TeamScroll"
	teamScroll.Position = UDim2.fromOffset(0, 138)
	teamScroll.Size = UDim2.new(1, 0, 1, -138)
	teamScroll.BackgroundTransparency = 1
	teamScroll.BorderSizePixel = 0
	teamScroll.ScrollBarThickness = 6
	teamScroll.ScrollBarImageColor3 = Color3.fromHex("#38E8FF")
	teamScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	teamScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	teamScroll.Parent = sheet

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
	emptyTeamLabel.Text = "No workers hired yet! Switch to 'Hire Staff' to hire your first AI worker."
	addCorner(emptyTeamLabel, 12)
	addStroke(emptyTeamLabel, "#2B364C", 1)
	addTextConstraint(emptyTeamLabel, 13, 18)
	emptyTeamLabel.Parent = teamScroll

	-- Hire Scroll
	hireScroll = Instance.new("ScrollingFrame")
	hireScroll.Name = "HireScroll"
	hireScroll.Position = UDim2.fromOffset(0, 138)
	hireScroll.Size = UDim2.new(1, 0, 1, -138)
	hireScroll.BackgroundTransparency = 1
	hireScroll.BorderSizePixel = 0
	hireScroll.ScrollBarThickness = 6
	hireScroll.ScrollBarImageColor3 = Color3.fromHex("#FFD147")
	hireScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	hireScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	hireScroll.Visible = false
	hireScroll.Parent = sheet

	local hireLayout = Instance.new("UIListLayout")
	hireLayout.Padding = UDim.new(0, 10)
	hireLayout.SortOrder = Enum.SortOrder.LayoutOrder
	hireLayout.Parent = hireScroll

	buildHireCards()

	-- Slot Picker Sub-view
	pickerView = Instance.new("Frame")
	pickerView.Name = "PickerView"
	pickerView.Position = UDim2.fromOffset(0, 106)
	pickerView.Size = UDim2.new(1, 0, 1, -106)
	pickerView.BackgroundColor3 = Color3.fromHex("#111620")
	pickerView.Visible = false
	addCorner(pickerView, 12)
	addStroke(pickerView, "#38E8FF", 2)
	pickerView.Parent = sheet

	local pickerPad = Instance.new("UIPadding")
	pickerPad.PaddingTop = UDim.new(0, 10)
	pickerPad.PaddingBottom = UDim.new(0, 10)
	pickerPad.PaddingLeft = UDim.new(0, 10)
	pickerPad.PaddingRight = UDim.new(0, 10)
	pickerPad.Parent = pickerView

	pickerBackButton = Instance.new("TextButton")
	pickerBackButton.Name = "BackButton"
	pickerBackButton.Size = UDim2.fromOffset(88, 36)
	pickerBackButton.BackgroundColor3 = Color3.fromHex("#1E2636")
	pickerBackButton.Font = Enum.Font.GothamBold
	pickerBackButton.TextColor3 = Color3.fromHex("#FFFFFF")
	pickerBackButton.TextScaled = true
	pickerBackButton.Text = "< Back"
	addCorner(pickerBackButton, 8)
	addStroke(pickerBackButton, "#2B364C", 1.5)
	addTextConstraint(pickerBackButton, 12, 16)
	pickerBackButton.Parent = pickerView

	pickerTitleLabel = Instance.new("TextLabel")
	pickerTitleLabel.Name = "PickerTitle"
	pickerTitleLabel.Position = UDim2.fromOffset(98, 0)
	pickerTitleLabel.Size = UDim2.new(1, -100, 0, 36)
	pickerTitleLabel.BackgroundTransparency = 1
	pickerTitleLabel.Font = Enum.Font.GothamBold
	pickerTitleLabel.TextColor3 = Color3.fromHex("#38E8FF")
	pickerTitleLabel.TextXAlignment = Enum.TextXAlignment.Left
	pickerTitleLabel.TextScaled = true
	addTextConstraint(pickerTitleLabel, 13, 19)
	pickerTitleLabel.Parent = pickerView

	pickerScroll = Instance.new("ScrollingFrame")
	pickerScroll.Name = "PickerScroll"
	pickerScroll.Position = UDim2.fromOffset(0, 44)
	pickerScroll.Size = UDim2.new(1, 0, 1, -72)
	pickerScroll.BackgroundTransparency = 1
	pickerScroll.BorderSizePixel = 0
	pickerScroll.ScrollBarThickness = 6
	pickerScroll.ScrollBarImageColor3 = Color3.fromHex("#38E8FF")
	pickerScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	pickerScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	pickerScroll.Parent = pickerView

	local pickerLayout = Instance.new("UIListLayout")
	pickerLayout.Padding = UDim.new(0, 8)
	pickerLayout.SortOrder = Enum.SortOrder.LayoutOrder
	pickerLayout.Parent = pickerScroll

	pickerTipLabel = Instance.new("TextLabel")
	pickerTipLabel.Name = "PickerTip"
	pickerTipLabel.AnchorPoint = Vector2.new(0, 1)
	pickerTipLabel.Position = UDim2.fromScale(0, 1)
	pickerTipLabel.Size = UDim2.new(1, 0, 0, 22)
	pickerTipLabel.BackgroundTransparency = 1
	pickerTipLabel.Font = Enum.Font.GothamMedium
	pickerTipLabel.TextColor3 = Color3.fromHex("#94A3B8")
	pickerTipLabel.TextScaled = true
	pickerTipLabel.Text = "Place more PCs in BUILD mode to expand available slots."
	addTextConstraint(pickerTipLabel, 10, 13)
	pickerTipLabel.Parent = pickerView

	pickerEmptyFrame = Instance.new("Frame")
	pickerEmptyFrame.Name = "PickerEmpty"
	pickerEmptyFrame.Position = UDim2.fromOffset(0, 48)
	pickerEmptyFrame.Size = UDim2.new(1, 0, 1, -56)
	pickerEmptyFrame.BackgroundColor3 = Color3.fromHex("#1E2636")
	pickerEmptyFrame.Visible = false
	addCorner(pickerEmptyFrame, 10)
	addStroke(pickerEmptyFrame, "#2B364C", 1)
	pickerEmptyFrame.Parent = pickerView

	local emptyMsg = Instance.new("TextLabel")
	emptyMsg.Position = UDim2.fromOffset(16, 16)
	emptyMsg.Size = UDim2.new(1, -32, 0, 56)
	emptyMsg.BackgroundTransparency = 1
	emptyMsg.Font = Enum.Font.GothamMedium
	emptyMsg.TextColor3 = Color3.fromHex("#A9B4C7")
	emptyMsg.TextWrapped = true
	emptyMsg.TextScaled = true
	emptyMsg.Text = "No PCs placed in your office yet! Place a PC first to assign workers."
	addTextConstraint(emptyMsg, 13, 18)
	emptyMsg.Parent = pickerEmptyFrame

	pickerBuildButton = Instance.new("TextButton")
	pickerBuildButton.Name = "OpenBuildButton"
	pickerBuildButton.AnchorPoint = Vector2.new(0.5, 0)
	pickerBuildButton.Position = UDim2.new(0.5, 0, 0, 84)
	pickerBuildButton.Size = UDim2.fromOffset(180, 48)
	pickerBuildButton.BackgroundColor3 = Color3.fromHex("#38E8FF")
	pickerBuildButton.Font = Enum.Font.GothamBold
	pickerBuildButton.TextColor3 = Color3.fromHex("#0F172A")
	pickerBuildButton.TextScaled = true
	pickerBuildButton.Text = "Open BUILD Mode"
	addCorner(pickerBuildButton, 10)
	addTextConstraint(pickerBuildButton, 13, 18)
	pickerBuildButton.Parent = pickerEmptyFrame

	-- Events
	tabMyTeam.Activated:Connect(function()
		pickerWorkerId = nil
		setTab("MyTeam")
	end)
	tabHire.Activated:Connect(function()
		pickerWorkerId = nil
		setTab("Hire")
	end)
	justHiredBanner.Activated:Connect(function()
		if justHiredWorkerId then
			local targetId = justHiredWorkerId
			setTab("MyTeam")
			openSlotPicker(targetId)
		end
	end)
	pickerBackButton.Activated:Connect(closeSlotPicker)
	pickerBuildButton.Activated:Connect(function()
		WorkerManagerController.Close()
		if callbacks and callbacks.OnOpenBuild then
			callbacks.OnOpenBuild()
		end
	end)
	scrim.Activated:Connect(WorkerManagerController.Close)
	closeButton.Activated:Connect(WorkerManagerController.Close)

	local cam = Workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveLayout)
	end
	updateResponsiveLayout()
end

return WorkerManagerController
