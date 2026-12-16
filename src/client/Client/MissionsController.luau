--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local QuestConfig = require(Shared:WaitForChild("QuestConfig"))
local MissionsDailyView = require(script.Parent:WaitForChild("MissionsDailyView"))

local MissionsController = {}

export type MissionsTab = "Login" | "Daily" | "Achievements"

export type MissionsCallbacks = {
	OnClaimDailyLogin: () -> { [string]: any },
	OnClaimDailyQuest: (questId: string) -> { [string]: any },
}

type TabRef = {
	Id: MissionsTab,
	Button: TextButton,
	Stroke: UIStroke,
	AccentHex: string,
}

local TABS: { { Id: MissionsTab, Label: string, AccentHex: string } } = {
	{ Id = "Login", Label = "LOGIN", AccentHex = "#FF9F1C" },
	{ Id = "Daily", Label = "DAILY", AccentHex = "#38E8FF" },
	{ Id = "Achievements", Label = "ACHIEVEMENTS", AccentHex = "#39FF88" },
}

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local modalGui: ScreenGui
local sheet: Frame
local resetPillLabel: TextLabel
local tabButtons: { [MissionsTab]: TabRef } = {}
local loginScroll: ScrollingFrame
local gridLayout: UIGridLayout
local dailyScroll: ScrollingFrame
local previewFrame: Frame
local previewTitle: TextLabel
local previewBody: TextLabel

local callbacks: MissionsCallbacks? = nil
local currentState: { [string]: any }? = nil
local activeTab: MissionsTab = "Login"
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

local function updateResponsiveLayout()
	if not sheet or not gridLayout then
		return
	end
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local isNarrow = vp.X < 620
	local cols = if isNarrow then 2 else 4

	if isNarrow or vp.Y < 500 then
		sheet.Size = UDim2.fromScale(0.94, 0.84)
	else
		sheet.Size = UDim2.fromOffset(680, 456)
	end

	local paddingAdjust = math.ceil((10 * (cols - 1)) / cols)
	gridLayout.CellSize = UDim2.new(1 / cols, -paddingAdjust, 0, 166)
end

local function refreshResetTimer()
	if not resetPillLabel then
		return
	end
	local missions = if currentState and typeof(currentState.Missions) == "table" then currentState.Missions else nil
	local nextResetAt = if missions and typeof(missions.NextResetAt) == "number" then missions.NextResetAt else 0
	if nextResetAt > 0 then
		local remaining = math.max(0, nextResetAt - Workspace:GetServerTimeNow())
		resetPillLabel.Text = "Reset: " .. QuestConfig.FormatResetCountdown(remaining)
	else
		resetPillLabel.Text = "Reset: --:--:--"
	end
end

local function refreshTabStyles()
	local missions = if currentState and typeof(currentState.Missions) == "table" then currentState.Missions else nil
	local loginClaimable = missions ~= nil and missions.LoginClaimable == true
	local dailyClaimable = missions ~= nil and missions.DailyClaimable == true

	for _, info in TABS do
		local ref = tabButtons[info.Id]
		if ref then
			local selected = (activeTab == info.Id)
			local hasBadge = (info.Id == "Login" and loginClaimable) or (info.Id == "Daily" and dailyClaimable)
			ref.Button.Text = if hasBadge then (info.Label .. " • !") else info.Label
			ref.Button.BackgroundColor3 = if selected then Color3.fromHex("#1F2A3E") else Color3.fromHex("#171F2E")
			ref.Button.TextColor3 = if selected then Color3.fromHex(ref.AccentHex) else Color3.fromHex("#CBD5E1")
			ref.Stroke.Color = if selected then Color3.fromHex(ref.AccentHex) else Color3.fromHex("#2B364C")
			ref.Stroke.Thickness = if selected then 2 else 1.4
		end
	end
end

local function renderContent(resetScroll: boolean?)
	if not modalGui or not modalGui.Enabled then
		return
	end
	refreshResetTimer()
	refreshTabStyles()

	local isLogin = (activeTab == "Login")
	local isDaily = (activeTab == "Daily")
	loginScroll.Visible = isLogin
	dailyScroll.Visible = isDaily
	previewFrame.Visible = (not isLogin and not isDaily)

	if isDaily then
		if resetScroll then
			dailyScroll.CanvasPosition = Vector2.zero
		end
		local missions = if currentState and typeof(currentState.Missions) == "table" then currentState.Missions else nil
		local dq = if missions and typeof(missions.DailyQuests) == "table" then missions.DailyQuests else nil
		MissionsDailyView.Render(dailyScroll, dq, function(questId: string)
			if busy or not callbacks then
				return
			end
			busy = true
			callbacks.OnClaimDailyQuest(questId)
			busy = false
		end)
		return
	end

	if not isLogin then
		previewTitle.Text = "ACHIEVEMENTS"
		previewTitle.TextColor3 = Color3.fromHex("#39FF88")
		previewBody.Text = "Achievements coming in Slice Q3!\nUnlock Bronze, Silver & Gold tiers for permanent Cash multipliers."
		return
	end

	if resetScroll then
		loginScroll.CanvasPosition = Vector2.zero
	end

	for _, ch in loginScroll:GetChildren() do
		if ch:IsA("Frame") then
			ch:Destroy()
		end
	end

	local missions = if currentState and typeof(currentState.Missions) == "table" then currentState.Missions else nil
	local dl = if missions and typeof(missions.DailyLogin) == "table" then missions.DailyLogin else nil
	local days = if dl and typeof(dl.Days) == "table" then dl.Days else {}
	local canClaimToday = dl ~= nil and dl.CanClaim == true
	local nextDayNum = if dl and typeof(dl.NextDay) == "number" then dl.NextDay else 1

	for idx, dayInfo in days do
		local dayNum = dayInfo.Day or idx
		local status = tostring(dayInfo.Status or "Locked")
		local accentHex = tostring(dayInfo.AccentHex or "#FF9F1C")
		local isAvail = (status == "Available")
		local isClaimed = (status == "Claimed")

		local card = Instance.new("Frame")
		card.Name = "DayCard_" .. tostring(dayNum)
		card.LayoutOrder = dayNum
		card.BackgroundColor3 = if isAvail then Color3.fromHex("#1F2A3E") else Color3.fromHex("#1A2232")
		addCorner(card, 12)
		addStroke(card, if isAvail then "#39FF88" elseif isClaimed then "#22C55E" else accentHex, if isAvail then 2 else 1.2)
		card.Parent = loginScroll

		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, 8)
		pad.PaddingBottom = UDim.new(0, 8)
		pad.PaddingLeft = UDim.new(0, 8)
		pad.PaddingRight = UDim.new(0, 8)
		pad.Parent = card

		local dayBadge = Instance.new("TextLabel")
		dayBadge.Name = "DayBadge"
		dayBadge.Size = UDim2.new(1, 0, 0, 22)
		dayBadge.BackgroundColor3 = Color3.fromHex("#141923")
		dayBadge.Font = Enum.Font.GothamBlack
		dayBadge.Text = string.format("DAY %d", dayNum)
		dayBadge.TextColor3 = Color3.fromHex(accentHex)
		dayBadge.TextScaled = true
		addCorner(dayBadge, 7)
		addTextConstraint(dayBadge, 10, 14)
		dayBadge.Parent = card

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Name = "TitleLabel"
		titleLbl.Position = UDim2.fromOffset(0, 26)
		titleLbl.Size = UDim2.new(1, 0, 0, 18)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = Enum.Font.GothamBold
		titleLbl.Text = tostring(dayInfo.Title or "Reward")
		titleLbl.TextColor3 = Color3.fromHex("#FFFFFF")
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
		titleLbl.TextScaled = true
		addTextConstraint(titleLbl, 10, 14)
		titleLbl.Parent = card

		local cashLbl = Instance.new("TextLabel")
		cashLbl.Name = "CashRewardLabel"
		cashLbl.Position = UDim2.fromOffset(0, 47)
		cashLbl.Size = UDim2.new(1, 0, 0, 20)
		cashLbl.BackgroundColor3 = Color3.fromHex("#141923")
		cashLbl.Font = Enum.Font.GothamBold
		cashLbl.Text = tostring(dayInfo.ScaledCashText or "+2.5K Cash")
		cashLbl.TextColor3 = Color3.fromHex("#FFD147")
		cashLbl.TextTruncate = Enum.TextTruncate.AtEnd
		cashLbl.TextScaled = true
		addCorner(cashLbl, 6)
		addTextConstraint(cashLbl, 9, 12)
		cashLbl.Parent = card

		local potionTextLines: { string } = {}
		if typeof(dayInfo.Potions) == "table" then
			for _, p in dayInfo.Potions do
				if typeof(p) == "table" and p.Text then
					table.insert(potionTextLines, tostring(p.Text))
				end
			end
		end

		local potLbl = Instance.new("TextLabel")
		potLbl.Name = "PotionRewardLabel"
		potLbl.Position = UDim2.fromOffset(0, 70)
		potLbl.Size = UDim2.new(1, 0, 0, 38)
		potLbl.BackgroundTransparency = 1
		potLbl.Font = Enum.Font.GothamMedium
		potLbl.Text = table.concat(potionTextLines, "\n")
		potLbl.TextColor3 = Color3.fromHex("#38E8FF")
		potLbl.TextYAlignment = Enum.TextYAlignment.Top
		potLbl.TextWrapped = true
		potLbl.TextScaled = true
		addTextConstraint(potLbl, 8, 11)
		potLbl.Parent = card

		if isAvail then
			local claimBtn = Instance.new("TextButton")
			claimBtn.Name = "ClaimButton"
			claimBtn.AnchorPoint = Vector2.new(0, 1)
			claimBtn.Position = UDim2.new(0, 0, 1, 0)
			claimBtn.Size = UDim2.new(1, 0, 0, 34)
			claimBtn.BackgroundColor3 = Color3.fromHex("#39FF88")
			claimBtn.AutoButtonColor = false
			claimBtn.Font = Enum.Font.GothamBlack
			claimBtn.Text = "CLAIM"
			claimBtn.TextColor3 = Color3.fromHex("#0F172A")
			claimBtn.TextScaled = true
			addCorner(claimBtn, 8)
			addStroke(claimBtn, "#FFFFFF", 1.2)
			addTextConstraint(claimBtn, 11, 15)
			claimBtn.Parent = card
			claimBtn.Activated:Connect(function()
				if busy or not callbacks then
					return
				end
				busy = true
				callbacks.OnClaimDailyLogin()
				busy = false
			end)
		else
			local pill = Instance.new("TextLabel")
			pill.Name = "FooterPill"
			pill.AnchorPoint = Vector2.new(0, 1)
			pill.Position = UDim2.new(0, 0, 1, 0)
			pill.Size = UDim2.new(1, 0, 0, 34)
			pill.BackgroundColor3 = if isClaimed then Color3.fromHex("#17472A") else Color3.fromHex("#141923")
			pill.Font = Enum.Font.GothamBold
			if isClaimed then
				pill.Text = "CLAIMED"
				pill.TextColor3 = Color3.fromHex("#39FF88")
			elseif not canClaimToday and dayNum == nextDayNum then
				pill.Text = "TOMORROW"
				pill.TextColor3 = Color3.fromHex("#FFD147")
			else
				pill.Text = "LOCKED"
				pill.TextColor3 = Color3.fromHex("#64748B")
			end
			pill.TextScaled = true
			addCorner(pill, 8)
			addStroke(pill, if isClaimed then "#22C55E" else "#2B364C", 1.2)
			addTextConstraint(pill, 10, 13)
			pill.Parent = card
		end
	end
end

local function buildUI()
	local old = playerGui:FindFirstChild("AISlopMissionsModal")
	if old then
		old:Destroy()
	end

	modalGui = Instance.new("ScreenGui")
	modalGui.Name = "AISlopMissionsModal"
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
		MissionsController.Close()
	end)

	sheet = Instance.new("Frame")
	sheet.Name = "Sheet"
	sheet.AnchorPoint = Vector2.new(0.5, 0.5)
	sheet.Position = UDim2.fromScale(0.5, 0.5)
	sheet.Size = UDim2.fromOffset(680, 456)
	sheet.BackgroundColor3 = Color3.fromHex("#111722")
	addCorner(sheet, 16)
	addStroke(sheet, "#FF9F1C", 2)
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
	title.Size = UDim2.new(0.5, 0, 1, 0)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.Text = "MISSIONS & REWARDS"
	title.TextColor3 = Color3.fromHex("#FFFFFF")
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextScaled = true
	addTextConstraint(title, 15, 22)
	title.Parent = header

	local resetPill = Instance.new("Frame")
	resetPill.Name = "ResetPill"
	resetPill.AnchorPoint = Vector2.new(1, 0.5)
	resetPill.Position = UDim2.new(1, -48, 0.5, 0)
	resetPill.Size = UDim2.fromOffset(162, 32)
	resetPill.BackgroundColor3 = Color3.fromHex("#1A2232")
	addCorner(resetPill, 9)
	addStroke(resetPill, "#FF9F1C", 1.5)
	resetPill.Parent = header

	resetPillLabel = Instance.new("TextLabel")
	resetPillLabel.Name = "ResetLabel"
	resetPillLabel.Size = UDim2.new(1, -12, 1, -4)
	resetPillLabel.Position = UDim2.fromOffset(6, 2)
	resetPillLabel.BackgroundTransparency = 1
	resetPillLabel.Font = Enum.Font.GothamBold
	resetPillLabel.Text = "Reset: --:--:--"
	resetPillLabel.TextColor3 = Color3.fromHex("#FFD147")
	resetPillLabel.TextScaled = true
	addTextConstraint(resetPillLabel, 10, 14)
	resetPillLabel.Parent = resetPill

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
		MissionsController.Close()
	end)

	local tabBar = Instance.new("Frame")
	tabBar.Name = "TabBar"
	tabBar.Position = UDim2.fromOffset(0, 48)
	tabBar.Size = UDim2.new(1, 0, 0, 36)
	tabBar.BackgroundTransparency = 1
	tabBar.Parent = sheet

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 8)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabBar

	table.clear(tabButtons)
	for i, info in TABS do
		local btn = Instance.new("TextButton")
		btn.Name = "Tab_" .. info.Id
		btn.LayoutOrder = i
		btn.Size = UDim2.new(1 / 3, -6, 1, 0)
		btn.BackgroundColor3 = Color3.fromHex("#171F2E")
		btn.AutoButtonColor = false
		btn.Font = Enum.Font.GothamBold
		btn.Text = info.Label
		btn.TextColor3 = Color3.fromHex("#CBD5E1")
		btn.TextScaled = true
		addCorner(btn, 8)
		local stroke = addStroke(btn, "#2B364C", 1.5)
		addTextConstraint(btn, 10, 14)
		btn.Parent = tabBar

		tabButtons[info.Id] = {
			Id = info.Id,
			Button = btn,
			Stroke = stroke,
			AccentHex = info.AccentHex,
		}

		btn.Activated:Connect(function()
			activeTab = info.Id
			renderContent(true)
		end)
	end

	loginScroll = Instance.new("ScrollingFrame")
	loginScroll.Name = "LoginScroll"
	loginScroll.Position = UDim2.fromOffset(0, 94)
	loginScroll.Size = UDim2.new(1, 0, 1, -94)
	loginScroll.BackgroundTransparency = 1
	loginScroll.BorderSizePixel = 0
	loginScroll.ScrollBarThickness = 6
	loginScroll.ScrollBarImageColor3 = Color3.fromHex("#FF9F1C")
	loginScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	loginScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	loginScroll.Parent = sheet

	gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.new(0.25, -8, 0, 166)
	gridLayout.CellPadding = UDim2.fromOffset(10, 10)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = loginScroll

	dailyScroll = Instance.new("ScrollingFrame")
	dailyScroll.Name = "DailyScroll"
	dailyScroll.Position = UDim2.fromOffset(0, 94)
	dailyScroll.Size = UDim2.new(1, 0, 1, -94)
	dailyScroll.BackgroundTransparency = 1
	dailyScroll.BorderSizePixel = 0
	dailyScroll.ScrollBarThickness = 6
	dailyScroll.ScrollBarImageColor3 = Color3.fromHex("#38E8FF")
	dailyScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	dailyScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	dailyScroll.Visible = false
	dailyScroll.Parent = sheet

	local dailyLayout = Instance.new("UIListLayout")
	dailyLayout.FillDirection = Enum.FillDirection.Vertical
	dailyLayout.Padding = UDim.new(0, 10)
	dailyLayout.SortOrder = Enum.SortOrder.LayoutOrder
	dailyLayout.Parent = dailyScroll

	local dailyPad = Instance.new("UIPadding")
	dailyPad.PaddingRight = UDim.new(0, 4)
	dailyPad.Parent = dailyScroll

	previewFrame = Instance.new("Frame")
	previewFrame.Name = "PreviewPanel"
	previewFrame.Position = UDim2.fromOffset(0, 94)
	previewFrame.Size = UDim2.new(1, 0, 1, -94)
	previewFrame.BackgroundColor3 = Color3.fromHex("#171F2E")
	previewFrame.Visible = false
	addCorner(previewFrame, 12)
	addStroke(previewFrame, "#2B364C", 1.5)
	previewFrame.Parent = sheet

	previewTitle = Instance.new("TextLabel")
	previewTitle.Name = "PreviewTitle"
	previewTitle.AnchorPoint = Vector2.new(0.5, 0)
	previewTitle.Position = UDim2.new(0.5, 0, 0.28, 0)
	previewTitle.Size = UDim2.new(0.84, 0, 0, 32)
	previewTitle.BackgroundTransparency = 1
	previewTitle.Font = Enum.Font.GothamBlack
	previewTitle.Text = "COMING SOON"
	previewTitle.TextColor3 = Color3.fromHex("#38E8FF")
	previewTitle.TextScaled = true
	addTextConstraint(previewTitle, 16, 26)
	previewTitle.Parent = previewFrame

	previewBody = Instance.new("TextLabel")
	previewBody.Name = "PreviewBody"
	previewBody.AnchorPoint = Vector2.new(0.5, 0)
	previewBody.Position = UDim2.new(0.5, 0, 0.44, 0)
	previewBody.Size = UDim2.new(0.82, 0, 0, 72)
	previewBody.BackgroundTransparency = 1
	previewBody.Font = Enum.Font.GothamMedium
	previewBody.Text = ""
	previewBody.TextColor3 = Color3.fromHex("#CBD5E1")
	previewBody.TextWrapped = true
	previewBody.TextScaled = true
	addTextConstraint(previewBody, 12, 17)
	previewBody.Parent = previewFrame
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

function MissionsController.Init(missionsCallbacks: MissionsCallbacks)
	callbacks = missionsCallbacks
	buildUI()
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindViewport)
	bindViewport()

	local myGui = modalGui
	task.spawn(function()
		while myGui and myGui.Parent do
			task.wait(1)
			if myGui.Enabled then
				refreshResetTimer()
			end
		end
	end)
end

function MissionsController.ApplyState(state: { [string]: any })
	if typeof(state) ~= "table" or state.Ready ~= true then
		return
	end
	currentState = state
	renderContent(false)
end

function MissionsController.Open(tabOpt: MissionsTab?)
	if not modalGui then
		return
	end
	if tabOpt then
		activeTab = tabOpt
	else
		local missions = if currentState and typeof(currentState.Missions) == "table" then currentState.Missions else nil
		if not missions or missions.LoginClaimable == true then
			activeTab = "Login"
		else
			activeTab = "Daily"
		end
	end
	updateResponsiveLayout()
	modalGui.Enabled = true
	renderContent(true)
end

function MissionsController.Close()
	if modalGui then
		modalGui.Enabled = false
	end
end

function MissionsController.Toggle()
	if MissionsController.IsOpen() then
		MissionsController.Close()
	else
		MissionsController.Open()
	end
end

function MissionsController.IsOpen(): boolean
	return modalGui ~= nil and modalGui.Enabled
end

return MissionsController
