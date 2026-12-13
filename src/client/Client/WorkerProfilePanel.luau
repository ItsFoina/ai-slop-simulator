--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GridConfig = require(Shared:WaitForChild("GridConfig"))
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local WorkerConfig = require(Shared:WaitForChild("WorkerConfig"))

local WorkerProfilePanel = {}

export type ProfileCallbacks = {
	OnStartAssignMode: (workerId: string) -> (),
	OnFireWorker: (workerId: string) -> { [string]: any },
	OnClose: () -> (),
}

local CONFIRM_WINDOW_SECONDS = 3

local panelFrame: Frame
local closeButton: TextButton
local portraitFrame: Frame
local portraitStroke: UIStroke
local portraitHalo: Frame
local portraitTorso: Frame
local visorStrip: Frame
local portraitLevelBadge: TextLabel
local portraitLevelStroke: UIStroke
local portraitRoleTag: TextLabel
local nameLabel: TextLabel
local roleMultLabel: TextLabel
local xpFill: Frame
local xpText: TextLabel
local statusLabel: TextLabel
local statusStroke: UIStroke
local assignButton: TextButton
local assignStroke: UIStroke
local fireButton: TextButton
local fireStroke: UIStroke

local callbacks: ProfileCallbacks? = nil
local activeWorkerId: string? = nil
local activeIsRoaming = false
local confirmWorkerId: string? = nil
local confirmToken = 0
local fireArmed = false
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

local function applyFireButtonVisual(armed: boolean)
	if not fireButton or not fireStroke then
		return
	end
	if armed then
		fireButton.BackgroundColor3 = Color3.fromHex("#FF5A5F")
		fireButton.TextColor3 = Color3.fromHex("#FFFFFF")
		fireButton.Text = "Confirm Fire?"
		fireStroke.Color = Color3.fromHex("#FFD5D6")
	else
		fireButton.BackgroundColor3 = Color3.fromHex("#1E2636")
		fireButton.TextColor3 = Color3.fromHex("#FF5A5F")
		fireButton.Text = "Fire"
		fireStroke.Color = Color3.fromHex("#FF5A5F")
	end
end

function WorkerProfilePanel.ResetConfirm()
	confirmToken += 1
	fireArmed = false
	confirmWorkerId = nil
	applyFireButtonVisual(false)
end

local function findAssignedSlot(state: { [string]: any }?, workerId: string): number?
	if not state or typeof(state.SlotWorkers) ~= "table" then
		return nil
	end
	for slotKey, wId in state.SlotWorkers do
		local slotIdx = tonumber(slotKey)
		if slotIdx and wId == workerId then
			return slotIdx
		end
	end
	return nil
end

function WorkerProfilePanel.Update(worker: WorkerConfig.WorkerRecord?, state: { [string]: any }?)
	if not panelFrame then
		return
	end
	if not worker then
		activeWorkerId = nil
		activeIsRoaming = false
		WorkerProfilePanel.ResetConfirm()
		return
	end

	if activeWorkerId ~= worker.Id then
		activeWorkerId = worker.Id
		WorkerProfilePanel.ResetConfirm()
	end

	local isRoaming = WorkerConfig.IsRoamingRole(worker.RoleId)
	activeIsRoaming = isRoaming
	local roleDef = WorkerConfig.GetRole(worker.RoleId)
	local accentHex = if roleDef then roleDef.AccentHex else "#38E8FF"
	local roleName = if roleDef then roleDef.Name else worker.RoleId
	local iconText = if roleDef then roleDef.IconText else "WRK"
	local accentColor = Color3.fromHex(accentHex)

	portraitStroke.Color = accentColor
	portraitHalo.BackgroundColor3 = accentColor
	portraitTorso.BackgroundColor3 = accentColor
	visorStrip.BackgroundColor3 = accentColor
	portraitRoleTag.BackgroundColor3 = accentColor
	portraitRoleTag.Text = iconText

	local isMax = worker.Level >= WorkerConfig.MaxLevel
	portraitLevelBadge.Text = if isMax then "MAX" else ("Lv." .. tostring(worker.Level))
	local lvColor = Color3.fromHex(if isMax then "#39FF88" else "#FFD147")
	portraitLevelBadge.TextColor3 = lvColor
	portraitLevelStroke.Color = lvColor

	local mult = WorkerConfig.GetEffectiveMultiplier(worker.RoleId, worker.Level)
	local multStr = string.format("x%.2f", mult)
	nameLabel.Text = worker.Name
	if isRoaming then
		local fixSec = WorkerConfig.GetRepairDuration(worker.RoleId, worker.Level)
		roleMultLabel.Text = roleName .. string.format(" • %.1fs Fix", fixSec)
	else
		roleMultLabel.Text = roleName .. " • " .. multStr .. " Slop"
	end
	roleMultLabel.TextColor3 = accentColor

	local assignedSlot = if isRoaming then nil else findAssignedSlot(state, worker.Id)
	if isMax then
		xpFill.Size = UDim2.fromScale(1, 1)
		xpFill.BackgroundColor3 = Color3.fromHex("#FFD147")
		xpText.Text = "MAX LEVEL"
	else
		local reqXp = WorkerConfig.GetXpForNextLevel(worker.Level)
		local ratio = math.clamp(worker.XP / math.max(1, reqXp), 0, 1)
		xpFill.Size = UDim2.new(ratio, 0, 1, 0)
		xpFill.BackgroundColor3 = Color3.fromHex(if isRoaming then "#FF9F1C" elseif assignedSlot then "#22C55E" else "#38E8FF")
		xpText.Text = tostring(worker.XP) .. " / " .. tostring(reqXp) .. " XP"
	end

	if isRoaming then
		local isServerEng = WorkerConfig.IsServerEngineer(worker.RoleId)
		local roamAccent = if isServerEng then "#39FF88" else "#FF9F1C"
		statusLabel.Text = if isServerEng
			then "Patrolling Office • Auto-Maintains Servers"
			else "Patrolling Office • Auto-Repairs Broken PCs"
		statusLabel.TextColor3 = Color3.fromHex(roamAccent)
		statusStroke.Color = Color3.fromHex(roamAccent)

		assignButton.BackgroundColor3 = Color3.fromHex("#273145")
		assignButton.TextColor3 = Color3.fromHex(roamAccent)
		assignButton.Text = "Auto-Patrol Active"
		assignStroke.Color = Color3.fromHex(roamAccent)
	elseif assignedSlot then
		local gridSlots = if state and typeof(state.GridSlots) == "table" then state.GridSlots else nil
		local customPCs = if state and typeof(state.CustomPCs) == "table" then state.CustomPCs else nil
		local pcId = if gridSlots then (gridSlots[tostring(assignedSlot)] or gridSlots[assignedSlot]) else nil
		local pcRec = if customPCs and pcId then customPCs[pcId] else nil
		local pcName = if pcRec and typeof(pcRec.Name) == "string" then pcRec.Name else "Custom PC"
		local overclockMode = if state then state.OverclockMode else nil
		local brokenSlots = if state and typeof(state.BrokenSlots) == "table" then state.BrokenSlots else nil
		local llmLevel = if state then state.LLMLevel else nil
		local skillLevels = if state and typeof(state.SkillLevels) == "table" then state.SkillLevels else nil
		local rate = GridConfig.PreviewWorkerAutoRate(gridSlots, assignedSlot, worker.RoleId, worker.Level, customPCs, overclockMode, brokenSlots, llmLevel, skillLevels)
		statusLabel.Text = "Slot " .. tostring(assignedSlot) .. " • " .. pcName .. " (+" .. ItemCatalog.FormatNumber(rate) .. "/s)"
		statusLabel.TextColor3 = Color3.fromHex("#39FF88")
		statusStroke.Color = Color3.fromHex("#22C55E")

		assignButton.BackgroundColor3 = Color3.fromHex("#38E8FF")
		assignButton.TextColor3 = Color3.fromHex("#0F172A")
		assignButton.Text = "Change"
		assignStroke.Color = Color3.fromHex("#C4F7FF")
	else
		statusLabel.Text = "Status: Idle"
		statusLabel.TextColor3 = Color3.fromHex("#A9B4C7")
		statusStroke.Color = Color3.fromHex("#2B364C")

		assignButton.BackgroundColor3 = Color3.fromHex("#22C55E")
		assignButton.TextColor3 = Color3.fromHex("#0F172A")
		assignButton.Text = "Assign PC"
		assignStroke.Color = Color3.fromHex("#39FF88")
	end
end

function WorkerProfilePanel.GetFrame(): Frame
	return panelFrame
end

function WorkerProfilePanel.Create(parent: Instance, profileCallbacks: ProfileCallbacks): Frame
	callbacks = profileCallbacks

	panelFrame = Instance.new("Frame")
	panelFrame.Name = "ProfilePanel"
	panelFrame.AnchorPoint = Vector2.new(0, 0.5)
	panelFrame.Position = UDim2.new(0, 0, 0.5, 0)
	panelFrame.Size = UDim2.new(0.35, -6, 1, 0)
	panelFrame.BackgroundColor3 = Color3.fromHex("#141923")
	panelFrame.Active = true
	panelFrame.Visible = false
	addCorner(panelFrame, 12)
	addStroke(panelFrame, "#38E8FF", 2)
	panelFrame.Parent = parent

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 12)
	pad.PaddingBottom = UDim.new(0, 12)
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = panelFrame

	-- Header
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 32)
	header.BackgroundTransparency = 1
	header.Parent = panelFrame

	local headerTitle = Instance.new("TextLabel")
	headerTitle.Size = UDim2.new(1, -36, 1, 0)
	headerTitle.BackgroundTransparency = 1
	headerTitle.Font = Enum.Font.GothamBold
	headerTitle.TextColor3 = Color3.fromHex("#38E8FF")
	headerTitle.TextXAlignment = Enum.TextXAlignment.Left
	headerTitle.TextScaled = true
	headerTitle.Text = "PROFILE"
	addTextConstraint(headerTitle, 13, 18)
	headerTitle.Parent = header

	closeButton = Instance.new("TextButton")
	closeButton.Name = "CloseProfileButton"
	closeButton.AnchorPoint = Vector2.new(1, 0.5)
	closeButton.Position = UDim2.new(1, 0, 0.5, 0)
	closeButton.Size = UDim2.fromOffset(30, 30)
	closeButton.BackgroundColor3 = Color3.fromHex("#1E2636")
	closeButton.Font = Enum.Font.GothamBold
	closeButton.TextColor3 = Color3.fromHex("#A9B4C7")
	closeButton.TextScaled = true
	closeButton.Text = "X"
	addCorner(closeButton, 8)
	addStroke(closeButton, "#2B364C", 1.5)
	addTextConstraint(closeButton, 12, 16)
	closeButton.Parent = header

	-- Body (safe overflow scrolling on tiny screens)
	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.Position = UDim2.fromOffset(0, 38)
	body.Size = UDim2.new(1, 0, 1, -138)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ScrollBarThickness = 3
	body.ScrollBarImageColor3 = Color3.fromHex("#38E8FF")
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new(0, 0, 0, 0)
	body.Parent = panelFrame

	local bodyLayout = Instance.new("UIListLayout")
	bodyLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	bodyLayout.Padding = UDim.new(0, 6)
	bodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bodyLayout.Parent = body

	-- Dummy Worker Portrait
	portraitFrame = Instance.new("Frame")
	portraitFrame.Name = "PortraitFrame"
	portraitFrame.LayoutOrder = 1
	portraitFrame.Size = UDim2.new(0.62, 0, 0, 102)
	portraitFrame.BackgroundColor3 = Color3.fromHex("#0F172A")
	portraitFrame.ClipsDescendants = true
	addCorner(portraitFrame, 14)
	portraitStroke = addStroke(portraitFrame, "#38E8FF", 2)
	portraitFrame.Parent = body

	local pConstraint = Instance.new("UISizeConstraint")
	pConstraint.MinSize = Vector2.new(76, 76)
	pConstraint.MaxSize = Vector2.new(108, 108)
	pConstraint.Parent = portraitFrame

	local pAspect = Instance.new("UIAspectRatioConstraint")
	pAspect.AspectRatio = 1
	pAspect.Parent = portraitFrame

	portraitHalo = Instance.new("Frame")
	portraitHalo.Name = "Halo"
	portraitHalo.AnchorPoint = Vector2.new(0.5, 0.5)
	portraitHalo.Position = UDim2.fromScale(0.5, 0.52)
	portraitHalo.Size = UDim2.fromScale(0.76, 0.76)
	portraitHalo.BackgroundColor3 = Color3.fromHex("#38E8FF")
	portraitHalo.BackgroundTransparency = 0.84
	portraitHalo.BorderSizePixel = 0
	addCorner(portraitHalo, 999)
	portraitHalo.Parent = portraitFrame

	portraitTorso = Instance.new("Frame")
	portraitTorso.Name = "Torso"
	portraitTorso.AnchorPoint = Vector2.new(0.5, 0)
	portraitTorso.Position = UDim2.fromScale(0.5, 0.62)
	portraitTorso.Size = UDim2.fromScale(0.58, 0.42)
	portraitTorso.BackgroundColor3 = Color3.fromHex("#38E8FF")
	portraitTorso.BorderSizePixel = 0
	addCorner(portraitTorso, 18)
	portraitTorso.Parent = portraitFrame

	local avatarHead = Instance.new("Frame")
	avatarHead.Name = "Head"
	avatarHead.AnchorPoint = Vector2.new(0.5, 0.5)
	avatarHead.Position = UDim2.fromScale(0.5, 0.39)
	avatarHead.Size = UDim2.fromScale(0.36, 0.36)
	avatarHead.BackgroundColor3 = Color3.fromHex("#FCD7B8")
	avatarHead.BorderSizePixel = 0
	addCorner(avatarHead, 999)
	avatarHead.Parent = portraitFrame

	local visor = Instance.new("Frame")
	visor.Name = "Visor"
	visor.AnchorPoint = Vector2.new(0.5, 0.5)
	visor.Position = UDim2.fromScale(0.5, 0.48)
	visor.Size = UDim2.fromScale(0.76, 0.28)
	visor.BackgroundColor3 = Color3.fromHex("#0F172A")
	visor.BorderSizePixel = 0
	addCorner(visor, 4)
	visor.Parent = avatarHead

	visorStrip = Instance.new("Frame")
	visorStrip.Name = "VisorGlow"
	visorStrip.AnchorPoint = Vector2.new(0.5, 0.5)
	visorStrip.Position = UDim2.fromScale(0.5, 0.5)
	visorStrip.Size = UDim2.fromScale(0.76, 0.42)
	visorStrip.BackgroundColor3 = Color3.fromHex("#38E8FF")
	visorStrip.BorderSizePixel = 0
	addCorner(visorStrip, 3)
	visorStrip.Parent = visor

	portraitLevelBadge = Instance.new("TextLabel")
	portraitLevelBadge.Name = "LevelBadge"
	portraitLevelBadge.Position = UDim2.fromOffset(5, 5)
	portraitLevelBadge.Size = UDim2.fromOffset(40, 19)
	portraitLevelBadge.BackgroundColor3 = Color3.fromHex("#141923")
	portraitLevelBadge.ZIndex = 3
	portraitLevelBadge.Font = Enum.Font.GothamBold
	portraitLevelBadge.TextColor3 = Color3.fromHex("#FFD147")
	portraitLevelBadge.TextScaled = true
	portraitLevelBadge.Text = "Lv.1"
	addCorner(portraitLevelBadge, 6)
	portraitLevelStroke = addStroke(portraitLevelBadge, "#FFD147", 1)
	addTextConstraint(portraitLevelBadge, 9, 12)
	portraitLevelBadge.Parent = portraitFrame

	portraitRoleTag = Instance.new("TextLabel")
	portraitRoleTag.Name = "RoleTag"
	portraitRoleTag.AnchorPoint = Vector2.new(1, 1)
	portraitRoleTag.Position = UDim2.new(1, -5, 1, -5)
	portraitRoleTag.Size = UDim2.fromOffset(36, 18)
	portraitRoleTag.BackgroundColor3 = Color3.fromHex("#38E8FF")
	portraitRoleTag.ZIndex = 3
	portraitRoleTag.Font = Enum.Font.GothamBold
	portraitRoleTag.TextColor3 = Color3.fromHex("#0F172A")
	portraitRoleTag.TextScaled = true
	portraitRoleTag.Text = "INT"
	addCorner(portraitRoleTag, 5)
	addTextConstraint(portraitRoleTag, 9, 12)
	portraitRoleTag.Parent = portraitFrame

	nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "NameLabel"
	nameLabel.LayoutOrder = 2
	nameLabel.Size = UDim2.new(1, 0, 0, 24)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextColor3 = Color3.fromHex("#FFFFFF")
	nameLabel.TextScaled = true
	nameLabel.Text = "Worker"
	addTextConstraint(nameLabel, 13, 20)
	nameLabel.Parent = body

	roleMultLabel = Instance.new("TextLabel")
	roleMultLabel.Name = "RoleMultLabel"
	roleMultLabel.LayoutOrder = 3
	roleMultLabel.Size = UDim2.new(1, 0, 0, 18)
	roleMultLabel.BackgroundTransparency = 1
	roleMultLabel.Font = Enum.Font.GothamMedium
	roleMultLabel.TextColor3 = Color3.fromHex("#38E8FF")
	roleMultLabel.TextScaled = true
	roleMultLabel.Text = "Intern • x1.00 Slop"
	addTextConstraint(roleMultLabel, 11, 14)
	roleMultLabel.Parent = body

	local xpTrack = Instance.new("Frame")
	xpTrack.Name = "XpTrack"
	xpTrack.LayoutOrder = 4
	xpTrack.Size = UDim2.new(1, -2, 0, 18)
	xpTrack.BackgroundColor3 = Color3.fromHex("#0F172A")
	addCorner(xpTrack, 6)
	addStroke(xpTrack, "#2B364C", 1)
	xpTrack.Parent = body

	xpFill = Instance.new("Frame")
	xpFill.Name = "XpFill"
	xpFill.Size = UDim2.fromScale(0, 1)
	xpFill.BackgroundColor3 = Color3.fromHex("#38E8FF")
	xpFill.BorderSizePixel = 0
	addCorner(xpFill, 6)
	xpFill.Parent = xpTrack

	xpText = Instance.new("TextLabel")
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

	local statusBox = Instance.new("Frame")
	statusBox.Name = "StatusBox"
	statusBox.LayoutOrder = 5
	statusBox.Size = UDim2.new(1, -2, 0, 34)
	statusBox.BackgroundColor3 = Color3.fromHex("#1E2636")
	addCorner(statusBox, 8)
	statusStroke = addStroke(statusBox, "#2B364C", 1)
	statusBox.Parent = body

	statusLabel = Instance.new("TextLabel")
	statusLabel.Name = "StatusLabel"
	statusLabel.Position = UDim2.fromOffset(6, 3)
	statusLabel.Size = UDim2.new(1, -12, 1, -6)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = Enum.Font.GothamMedium
	statusLabel.TextColor3 = Color3.fromHex("#A9B4C7")
	statusLabel.TextWrapped = true
	statusLabel.TextScaled = true
	statusLabel.Text = "Status: Idle"
	addTextConstraint(statusLabel, 10, 13)
	statusLabel.Parent = statusBox

	-- Bottom Actions
	local actions = Instance.new("Frame")
	actions.Name = "Actions"
	actions.AnchorPoint = Vector2.new(0, 1)
	actions.Position = UDim2.fromScale(0, 1)
	actions.Size = UDim2.new(1, 0, 0, 92)
	actions.BackgroundTransparency = 1
	actions.Parent = panelFrame

	assignButton = Instance.new("TextButton")
	assignButton.Name = "AssignActionButton"
	assignButton.Size = UDim2.new(1, 0, 0, 44)
	assignButton.BackgroundColor3 = Color3.fromHex("#22C55E")
	assignButton.AutoButtonColor = false
	assignButton.Font = Enum.Font.GothamBold
	assignButton.TextColor3 = Color3.fromHex("#0F172A")
	assignButton.TextScaled = true
	assignButton.Text = "Assign PC"
	addCorner(assignButton, 9)
	assignStroke = addStroke(assignButton, "#39FF88", 1.5)
	addTextConstraint(assignButton, 13, 17)
	assignButton.Parent = actions

	fireButton = Instance.new("TextButton")
	fireButton.Name = "FireButton"
	fireButton.Position = UDim2.fromOffset(0, 52)
	fireButton.Size = UDim2.new(1, 0, 0, 40)
	fireButton.BackgroundColor3 = Color3.fromHex("#1E2636")
	fireButton.AutoButtonColor = false
	fireButton.Font = Enum.Font.GothamBold
	fireButton.TextColor3 = Color3.fromHex("#FF5A5F")
	fireButton.TextScaled = true
	fireButton.Text = "Fire"
	addCorner(fireButton, 9)
	fireStroke = addStroke(fireButton, "#FF5A5F", 1.5)
	addTextConstraint(fireButton, 12, 16)
	fireButton.Parent = actions

	closeButton.Activated:Connect(function()
		WorkerProfilePanel.ResetConfirm()
		if callbacks then
			callbacks.OnClose()
		end
	end)

	assignButton.Activated:Connect(function()
		if busy or not activeWorkerId or activeIsRoaming or not callbacks then
			return
		end
		WorkerProfilePanel.ResetConfirm()
		callbacks.OnStartAssignMode(activeWorkerId)
	end)

	fireButton.Activated:Connect(function()
		if busy or not activeWorkerId or not callbacks then
			return
		end
		local targetId = activeWorkerId
		if fireArmed and confirmWorkerId == targetId then
			WorkerProfilePanel.ResetConfirm()
			busy = true
			callbacks.OnFireWorker(targetId)
			busy = false
		else
			confirmToken += 1
			local myToken = confirmToken
			fireArmed = true
			confirmWorkerId = targetId
			applyFireButtonVisual(true)
			task.delay(CONFIRM_WINDOW_SECONDS, function()
				if confirmToken == myToken then
					WorkerProfilePanel.ResetConfirm()
				end
			end)
		end
	end)

	return panelFrame
end

return WorkerProfilePanel
