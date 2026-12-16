--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local RebirthConfig = require(Shared:WaitForChild("RebirthConfig"))
local TrendConfig = require(Shared:WaitForChild("TrendConfig"))
local WorkerConfig = require(Shared:WaitForChild("WorkerConfig"))
local SkillTreeConfig = require(Shared:WaitForChild("SkillTreeConfig"))
local PCPartCatalog = require(Shared:WaitForChild("PCPartCatalog"))
local PotionConfig = require(Shared:WaitForChild("PotionConfig"))

local HUDController = {}

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

type BoostPillRef = {
	Frame: Frame,
	Stroke: UIStroke,
	Label: TextLabel,
}

local screenGui: ScreenGui
local topStrip: Frame
local activeBoostsBar: Frame
local boostPillRefs: { [PotionConfig.BoostType]: BoostPillRef } = {}
local currentActivePotions: { [string]: { [string]: any } } = {}
local stripConstraint: UISizeConstraint
local cashPill: Frame
local slopPill: Frame
local trendPill: TextButton
local trendScale: UIScale
local trendNameLabel: TextLabel
local trendMultBadge: TextLabel
local trendTimerLabel: TextLabel
local trendTooltip: Frame
local trendTooltipLabel: TextLabel
local loadingPill: Frame
local cashLabel: TextLabel
local slopLabel: TextLabel
local rateLabel: TextLabel
local slopFillBar: Frame
local fullBadge: TextLabel
local objectivePill: Frame
local objectiveStroke: UIStroke
local objectiveLabel: TextLabel
local workersButton: TextButton
local workersKeyHint: TextLabel
local idleWorkersBadge: TextLabel
local rebirthButton: TextButton
local rebirthKeyHint: TextLabel
local rebirthReadyBadge: TextLabel
local skillsButton: TextButton
local skillsKeyHint: TextLabel
local skillsReadyBadge: TextLabel
local inventoryButton: TextButton
local inventoryKeyHint: TextLabel
local bagCountBadge: TextLabel
local missionsButton: TextButton
local missionsKeyHint: TextLabel
local missionsReadyBadge: TextLabel
local buildButton: TextButton
local buildKeyHint: TextLabel
local inventoryBadge: TextLabel
local teleportBar: Frame
local baseTeleportButton: TextButton
local lobbyTeleportButton: TextButton
local toastContainer: Frame

local currentState: { [string]: any }? = nil
local currentTrend: { [string]: any }? = nil
local lastTrendId: string? = nil
local tooltipToken = 0
local objectiveFadeToken = 0
local fullPulseTween: Tween? = nil
local viewportConn: RBXScriptConnection? = nil
local activeToasts: { Frame } = {}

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

local function updateKeyHintVisibility()
	local isKeyboard = (UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse)
	if workersKeyHint then
		workersKeyHint.Visible = isKeyboard
	end
	if rebirthKeyHint then
		rebirthKeyHint.Visible = isKeyboard
	end
	if skillsKeyHint then
		skillsKeyHint.Visible = isKeyboard
	end
	if inventoryKeyHint then
		inventoryKeyHint.Visible = isKeyboard
	end
	if missionsKeyHint then
		missionsKeyHint.Visible = isKeyboard
	end
	if buildKeyHint then
		buildKeyHint.Visible = isKeyboard
	end
end

local function showObjective(text: string)
	objectiveFadeToken += 1
	objectivePill.BackgroundTransparency = 0.08
	if objectiveStroke then
		objectiveStroke.Transparency = 0
	end
	objectiveLabel.TextTransparency = 0
	objectiveLabel.Text = text
	objectivePill.Visible = true
end

local function hideObjectiveSmooth()
	if not objectivePill.Visible then
		return
	end
	objectiveFadeToken += 1
	local myToken = objectiveFadeToken
	TweenService:Create(objectivePill, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	}):Play()
	TweenService:Create(objectiveLabel, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		TextTransparency = 1,
	}):Play()
	if objectiveStroke then
		TweenService:Create(objectiveStroke, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Transparency = 1,
		}):Play()
	end
	task.delay(0.38, function()
		if objectiveFadeToken == myToken and objectivePill then
			objectivePill.Visible = false
			objectivePill.BackgroundTransparency = 0.08
			objectiveLabel.TextTransparency = 0
			if objectiveStroke then
				objectiveStroke.Transparency = 0
			end
		end
	end)
end

function HUDController.ShowToast(message: string, isError: boolean?)
	if not toastContainer then
		return
	end

	while #activeToasts >= 2 do
		local oldest = table.remove(activeToasts, 1)
		if oldest then
			oldest:Destroy()
		end
	end

	local pill = Instance.new("Frame")
	pill.Name = "ToastPill"
	pill.Size = UDim2.new(1, 0, 0, 34)
	pill.BackgroundColor3 = Color3.fromHex("#141923")
	pill.BackgroundTransparency = 0.05
	pill.BorderSizePixel = 0
	addCorner(pill, 10)
	addStroke(pill, if isError then "#FF5A5F" else "#39FF88", 2)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -16, 1, -6)
	lbl.Position = UDim2.fromOffset(8, 3)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamMedium
	lbl.TextScaled = true
	lbl.Text = message
	lbl.TextColor3 = if isError then Color3.fromHex("#FF5A5F") else Color3.fromHex("#FFFFFF")
	addTextConstraint(lbl, 12, 20)
	lbl.Parent = pill

	pill.Parent = toastContainer
	table.insert(activeToasts, pill)

	task.delay(2.5, function()
		local idx = table.find(activeToasts, pill)
		if idx then
			table.remove(activeToasts, idx)
		end
		if pill.Parent then
			pill:Destroy()
		end
	end)
end

function HUDController.SetVisible(visible: boolean)
	if screenGui then
		screenGui.Enabled = visible
	end
end

function HUDController.SetWorkMode(active: boolean)
	if buildButton then
		buildButton.Visible = not active
	end
	if workersButton then
		workersButton.Visible = not active
	end
	if rebirthButton then
		rebirthButton.Visible = not active
	end
	if skillsButton then
		skillsButton.Visible = not active
	end
	if inventoryButton then
		inventoryButton.Visible = not active
	end
	if missionsButton then
		missionsButton.Visible = not active
	end
	if teleportBar then
		teleportBar.Visible = not active
	end
end

local function formatMultText(mult: number): string
	if math.abs(mult - math.floor(mult + 0.5)) < 0.01 then
		return tostring(math.floor(mult + 0.5)) .. "x"
	end
	return string.format("%.1fx", mult)
end

local function refreshActiveBoostTimers()
	if not activeBoostsBar then
		return
	end
	local serverNow = Workspace:GetServerTimeNow()
	local visibleCount = 0
	for _, boostType in PotionConfig.BoostOrder do
		local pill = boostPillRefs[boostType]
		if pill then
			local entry = currentActivePotions[boostType]
			local remaining = 0
			if typeof(entry) == "table" then
				if typeof(entry.EndsAt) == "number" then
					remaining = entry.EndsAt - serverNow
				elseif typeof(entry.RemainingSeconds) == "number" then
					remaining = entry.RemainingSeconds
				end
			end
			if remaining > 0.05 then
				visibleCount += 1
				local mult = if typeof(entry.Multiplier) == "number" then entry.Multiplier else 1
				local shortLabel = PotionConfig.GetShortBoostLabel(boostType)
				local accentHex = if typeof(entry.AccentHex) == "string"
					then entry.AccentHex
					else PotionConfig.GetAccentHex(boostType)
				pill.Stroke.Color = Color3.fromHex(accentHex)
				pill.Label.TextColor3 = Color3.fromHex(accentHex)
				pill.Label.Text = string.format("%s %s %s", formatMultText(mult), shortLabel, PotionConfig.FormatDuration(remaining))
				pill.Frame.Visible = true
			else
				pill.Frame.Visible = false
			end
		end
	end
	activeBoostsBar.Visible = (visibleCount > 0)
end

local function refreshTrendTimer()
	if not trendTimerLabel or not currentTrend then
		return
	end
	local remaining = math.max(0, (currentTrend.EndsAt or 0) - Workspace:GetServerTimeNow())
	trendTimerLabel.Text = TrendConfig.FormatCountdown(remaining)
end

function HUDController.ApplyTrend(trend: { [string]: any })
	if typeof(trend) ~= "table" or not trend.TrendId then
		return
	end
	local changed = lastTrendId ~= nil and lastTrendId ~= trend.TrendId
	lastTrendId = tostring(trend.TrendId)
	currentTrend = trend

	local mult = if typeof(trend.Multiplier) == "number" then trend.Multiplier else 1.0
	if trendNameLabel then
		trendNameLabel.Text = tostring(trend.TrendName or "Low Effort Posts")
	end
	if trendMultBadge then
		trendMultBadge.Text = TrendConfig.FormatMultiplier(mult)
		trendMultBadge.BackgroundColor3 = if mult >= 2.5
			then Color3.fromHex("#FFD147")
			else Color3.fromHex("#FF4FD8")
	end
	refreshTrendTimer()

	if trendTooltip and trendTooltip.Visible and trendTooltipLabel then
		trendTooltipLabel.Text = "Step on Upload Pad for " .. TrendConfig.FormatMultiplier(mult) .. " Cash!"
	end

	if changed and trendScale then
		trendScale.Scale = 1.06
		TweenService:Create(trendScale, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Scale = 1,
		}):Play()
	end
end

function HUDController.RecalculateLayoutForViewport(viewportWidth: number, _viewportHeight: number)
	if not topStrip or not cashPill or not slopPill or not trendPill then
		return
	end

	if viewportWidth < 600 then
		-- Mobile Portrait: 2 compact top-right rows (total bottom edge ~85px, <= 14% height)
		topStrip.Position = UDim2.new(1, -10, 0, 6)
		topStrip.Size = UDim2.new(0.86, 0, 0, 79)
		stripConstraint.MinSize = Vector2.new(220, 76)
		stripConstraint.MaxSize = Vector2.new(360, 82)

		cashPill.Size = UDim2.new(0.39, -4, 0, 42)
		cashPill.Position = UDim2.new(0, 0, 0, 0)

		slopPill.Size = UDim2.new(0.61, -4, 0, 42)
		slopPill.Position = UDim2.new(0.39, 4, 0, 0)

		trendPill.Size = UDim2.new(1, 0, 0, 32)
		trendPill.Position = UDim2.new(0, 0, 0, 47)
		if trendMultBadge then
			trendMultBadge.Size = UDim2.new(0.21, -4, 0, 22)
		end

		if trendTooltip then
			trendTooltip.Position = UDim2.new(1, -10, 0, 90)
		end
		if activeBoostsBar then
			activeBoostsBar.Position = UDim2.new(1, -10, 0, 90)
		end
		if loadingPill then
			loadingPill.Position = UDim2.new(0.5, 0, 0, 92)
		end
		if objectivePill then
			objectivePill.Position = UDim2.new(0.5, 0, 0, 92)
		end
		if toastContainer then
			toastContainer.Position = UDim2.new(0.5, 0, 0, 134)
		end
		if teleportBar and baseTeleportButton and lobbyTeleportButton then
			teleportBar.Position = UDim2.new(0, 10, 0, 122)
			teleportBar.Size = UDim2.fromOffset(164, 32)
			baseTeleportButton.Size = UDim2.fromOffset(78, 32)
			lobbyTeleportButton.Size = UDim2.fromOffset(78, 32)
		end
	else
		-- Mobile Landscape / Tablet / Desktop: single horizontal row clear of top-left CoreUI
		local barH = if viewportWidth < 900 then 44 else 50
		topStrip.Position = UDim2.new(1, -12, 0, 10)
		topStrip.Size = UDim2.new(0.74, 0, 0, barH)
		stripConstraint.MinSize = Vector2.new(320, barH)
		stripConstraint.MaxSize = Vector2.new(720, 52)

		cashPill.Size = UDim2.new(0.25, -5, 1, 0)
		cashPill.Position = UDim2.new(0, 0, 0, 0)

		slopPill.Size = UDim2.new(0.38, -5, 1, 0)
		slopPill.Position = UDim2.new(0.25, 5, 0, 0)

		trendPill.Size = UDim2.new(0.37, -5, 1, 0)
		trendPill.Position = UDim2.new(0.63, 5, 0, 0)
		if trendMultBadge then
			trendMultBadge.Size = UDim2.new(0.22, -4, 0, 26)
		end

		if trendTooltip then
			trendTooltip.Position = UDim2.new(1, -12, 0, barH + 16)
		end
		if activeBoostsBar then
			activeBoostsBar.Position = UDim2.new(1, -12, 0, 66)
		end
		if loadingPill then
			loadingPill.Position = UDim2.new(0.5, 0, 0, barH + 18)
		end
		if objectivePill then
			objectivePill.Position = UDim2.new(0.5, 0, 0, barH + 18)
		end
		if toastContainer then
			toastContainer.Position = UDim2.new(0.5, 0, 0, barH + 60)
		end
		if teleportBar and baseTeleportButton and lobbyTeleportButton then
			if viewportWidth < 900 then
				teleportBar.Position = UDim2.new(0, 12, 0, 62)
				teleportBar.Size = UDim2.fromOffset(180, 34)
				baseTeleportButton.Size = UDim2.fromOffset(86, 34)
				lobbyTeleportButton.Size = UDim2.fromOffset(86, 34)
			else
				teleportBar.Position = UDim2.new(0, 14, 0, 12)
				teleportBar.Size = UDim2.fromOffset(192, 38)
				baseTeleportButton.Size = UDim2.fromOffset(92, 38)
				lobbyTeleportButton.Size = UDim2.fromOffset(92, 38)
			end
		end
	end
end

function HUDController.ApplyState(state: { [string]: any })
	if not state or state.Ready ~= true then
		return
	end
	currentState = state

	if loadingPill then
		loadingPill.Visible = false
	end

	local cash = state.Cash or 0
	local slop = state.Slop or 0
	local maxSlop = math.max(1, state.MaxSlop or 100)
	local rate = state.SlopPerSecond or 0
	local step = state.OnboardingStep or 1

	cashLabel.Text = ItemCatalog.FormatNumber(cash) .. " Cash"
	slopLabel.Text = ItemCatalog.FormatNumber(slop) .. " / " .. ItemCatalog.FormatNumber(maxSlop) .. " Slop"
	rateLabel.Text = "+" .. ItemCatalog.FormatNumber(rate) .. "/s"
	rateLabel.TextColor3 = if rate > 0 then Color3.fromHex("#39FF88") else Color3.fromHex("#94A3B8")

	local ratio = math.clamp(slop / maxSlop, 0, 1)
	TweenService:Create(slopFillBar, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.new(ratio, 0, 1, 0),
	}):Play()

	local isFull = ratio >= 1
	slopFillBar.BackgroundColor3 = if isFull then Color3.fromHex("#FF5A5F") else Color3.fromHex("#39FF88")
	if fullBadge.Visible ~= isFull then
		fullBadge.Visible = isFull
		if fullPulseTween then
			fullPulseTween:Cancel()
			fullPulseTween = nil
		end
		if isFull then
			fullBadge.BackgroundTransparency = 0
			fullPulseTween = TweenService:Create(
				fullBadge,
				TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{ BackgroundTransparency = 0.45 }
			)
			fullPulseTween:Play()
		else
			fullBadge.BackgroundTransparency = 0
		end
	end

	local hasPlacedCustomPC = false
	local placedPCSet: { [string]: boolean } = {}
	if typeof(state.GridSlots) == "table" and typeof(state.CustomPCs) == "table" then
		for _, itemId in state.GridSlots do
			if typeof(itemId) == "string" and state.CustomPCs[itemId] ~= nil then
				hasPlacedCustomPC = true
				placedPCSet[itemId] = true
			end
		end
	end

	local unplacedCustomPCs = 0
	if typeof(state.CustomPCs) == "table" then
		for pcId in state.CustomPCs do
			if not placedPCSet[pcId] then
				unplacedCustomPCs += 1
			end
		end
	end

	if step == 1 then
		showObjective("Enter your WORKSTATION next door to build & name your first PC!")
	elseif step == 2 then
		if not hasPlacedCustomPC then
			showObjective("Press BUILD [B] to place your Custom PC in your office!")
		elseif slop < 1 then
			showObjective("Walk to your PC and press [E] to make Slop!")
		else
			showObjective("Step on your office UPLOAD PAD to get Cash!")
		end
	elseif step == 3 then
		showObjective("Visit TOWN SHOP HUB in the center for PC Parts, Servers & Staff!")
	else
		hideObjectiveSmooth()
	end

	if inventoryBadge then
		local invCount = ItemCatalog.CountInventory(state.Inventory) + unplacedCustomPCs
		inventoryBadge.Text = ItemCatalog.FormatNumber(invCount)
		inventoryBadge.Visible = invCount > 0
	end

	if bagCountBadge then
		local partCount = 0
		if typeof(state.PartInventory) == "table" then
			for partId, qty in state.PartInventory do
				if PCPartCatalog.GetPart(partId) and typeof(qty) == "number" and qty > 0 then
					partCount += math.floor(qty)
				end
			end
		end
		local potionCount = 0
		if typeof(state.PotionInventory) == "table" then
			for _, qty in state.PotionInventory do
				if typeof(qty) == "number" and qty > 0 then
					potionCount += math.floor(qty)
				end
			end
		end
		local bagTotal = ItemCatalog.CountInventory(state.Inventory) + partCount + unplacedCustomPCs + potionCount
		bagCountBadge.Text = ItemCatalog.FormatNumber(bagTotal)
		bagCountBadge.Visible = bagTotal > 0
	end

	if idleWorkersBadge then
		local assignedIds: { [string]: boolean } = {}
		if typeof(state.SlotWorkers) == "table" then
			for _, wId in state.SlotWorkers do
				if typeof(wId) == "string" then
					assignedIds[wId] = true
				end
			end
		end
		local idleCount = 0
		if typeof(state.Workers) == "table" then
			for wId, rec in state.Workers do
				local isRoaming = typeof(rec) == "table" and WorkerConfig.IsRoamingRole(rec.RoleId)
				if not isRoaming and not assignedIds[wId] then
					idleCount += 1
				end
			end
		end
		idleWorkersBadge.Text = ItemCatalog.FormatNumber(idleCount)
		idleWorkersBadge.Visible = idleCount > 0
	end

	if rebirthReadyBadge then
		local rebirths = state.Rebirths or 0
		local nextCost = state.NextRebirthCost or RebirthConfig.GetRebirthCost(rebirths)
		rebirthReadyBadge.Visible = (state.Cash or 0) >= nextCost
	end

	if skillsReadyBadge then
		local skillLevels = if typeof(state.SkillLevels) == "table" then state.SkillLevels else nil
		skillsReadyBadge.Visible = SkillTreeConfig.CanAffordAny(skillLevels, state.Cash or 0)
	end

	if missionsReadyBadge then
		missionsReadyBadge.Visible = typeof(state.Missions) == "table" and state.Missions.HasAnyClaimable == true
	end

	table.clear(currentActivePotions)
	if typeof(state.ActivePotions) == "table" then
		for key, entry in state.ActivePotions do
			if typeof(key) == "string" and typeof(entry) == "table" then
				currentActivePotions[key] = entry
			end
		end
	end
	refreshActiveBoostTimers()
end

function HUDController.Init(
	onBuildRequested: (() -> ())?,
	onWorkersRequested: (() -> ())?,
	onRebirthRequested: (() -> ())?,
	onSkillsRequested: (() -> ())?,
	onInventoryRequested: (() -> ())?,
	onTeleportRequested: ((target: "Base" | "Lobby") -> ())?,
	onMissionsRequested: (() -> ())?
)
	local existing = playerGui:FindFirstChild("AISlopHUD")
	if existing then
		existing:Destroy()
	end

	screenGui = Instance.new("ScreenGui")
	screenGui.Name = "AISlopHUD"
	screenGui.IgnoreGuiInset = false
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = playerGui

	-- Top-Left Quick Teleport Strip (BASE & LOBBY)
	teleportBar = Instance.new("Frame")
	teleportBar.Name = "TeleportBar"
	teleportBar.AnchorPoint = Vector2.new(0, 0)
	teleportBar.Position = UDim2.new(0, 14, 0, 12)
	teleportBar.Size = UDim2.fromOffset(192, 38)
	teleportBar.BackgroundTransparency = 1
	teleportBar.Parent = screenGui

	local tpLayout = Instance.new("UIListLayout")
	tpLayout.FillDirection = Enum.FillDirection.Horizontal
	tpLayout.Padding = UDim.new(0, 8)
	tpLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tpLayout.Parent = teleportBar

	local function createTeleportButton(name: string, order: number, labelText: string, strokeHex: string, target: "Base" | "Lobby"): TextButton
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.LayoutOrder = order
		btn.Size = UDim2.fromOffset(92, 38)
		btn.BackgroundColor3 = Color3.fromHex("#1E2636")
		btn.AutoButtonColor = false
		btn.Font = Enum.Font.GothamBlack
		btn.Text = labelText
		btn.TextColor3 = Color3.fromHex("#FFFFFF")
		btn.TextScaled = true
		addCorner(btn, 10)
		addStroke(btn, strokeHex, 2)
		addTextConstraint(btn, 11, 16)
		btn.Parent = teleportBar

		local btnScale = Instance.new("UIScale")
		btnScale.Scale = 1
		btnScale.Parent = btn

		btn.MouseButton1Down:Connect(function()
			TweenService:Create(btnScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Scale = 0.94,
			}):Play()
		end)
		btn.MouseButton1Up:Connect(function()
			TweenService:Create(btnScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Scale = 1,
			}):Play()
		end)
		btn.Activated:Connect(function()
			if onTeleportRequested then
				onTeleportRequested(target)
			end
		end)

		return btn
	end

	baseTeleportButton = createTeleportButton("BaseButton", 1, "BASE", "#38E8FF", "Base")
	lobbyTeleportButton = createTeleportButton("LobbyButton", 2, "LOBBY", "#FFD147", "Lobby")

	-- Top Center-Right Status Strip (leaves top-left clear for CoreUI)
	topStrip = Instance.new("Frame")
	topStrip.Name = "TopStatusStrip"
	topStrip.AnchorPoint = Vector2.new(1, 0)
	topStrip.Position = UDim2.new(1, -12, 0, 10)
	topStrip.Size = UDim2.new(0.74, 0, 0, 50)
	topStrip.BackgroundTransparency = 1
	topStrip.Parent = screenGui

	stripConstraint = Instance.new("UISizeConstraint")
	stripConstraint.MinSize = Vector2.new(320, 44)
	stripConstraint.MaxSize = Vector2.new(720, 52)
	stripConstraint.Parent = topStrip

	-- Cash Pill
	cashPill = Instance.new("Frame")
	cashPill.Name = "CashPill"
	cashPill.Size = UDim2.new(0.25, -5, 1, 0)
	cashPill.BackgroundColor3 = Color3.fromHex("#141923")
	cashPill.BackgroundTransparency = 0.06
	addCorner(cashPill, 10)
	addStroke(cashPill, "#2B364C", 2)
	cashPill.Parent = topStrip

	local coinIcon = Instance.new("TextLabel")
	coinIcon.Size = UDim2.fromOffset(28, 28)
	coinIcon.Position = UDim2.new(0, 8, 0.5, -14)
	coinIcon.BackgroundColor3 = Color3.fromHex("#FFD147")
	coinIcon.Text = "$"
	coinIcon.Font = Enum.Font.GothamBold
	coinIcon.TextColor3 = Color3.fromHex("#0F172A")
	coinIcon.TextScaled = true
	addCorner(coinIcon, 14)
	addTextConstraint(coinIcon, 14, 22)
	coinIcon.Parent = cashPill

	cashLabel = Instance.new("TextLabel")
	cashLabel.Name = "CashLabel"
	cashLabel.Size = UDim2.new(1, -44, 1, -8)
	cashLabel.Position = UDim2.new(0, 40, 0, 4)
	cashLabel.BackgroundTransparency = 1
	cashLabel.Font = Enum.Font.GothamBold
	cashLabel.TextColor3 = Color3.fromHex("#FFD147")
	cashLabel.TextXAlignment = Enum.TextXAlignment.Left
	cashLabel.TextScaled = true
	cashLabel.Text = "..."
	addTextConstraint(cashLabel, 14, 28)
	cashLabel.Parent = cashPill

	-- Slop Storage Pill
	slopPill = Instance.new("Frame")
	slopPill.Name = "SlopPill"
	slopPill.Size = UDim2.new(0.38, -5, 1, 0)
	slopPill.Position = UDim2.new(0.25, 5, 0, 0)
	slopPill.BackgroundColor3 = Color3.fromHex("#141923")
	slopPill.BackgroundTransparency = 0.06
	addCorner(slopPill, 10)
	addStroke(slopPill, "#2B364C", 2)
	slopPill.Parent = topStrip

	local barTrack = Instance.new("Frame")
	barTrack.Size = UDim2.new(1, -16, 0, 12)
	barTrack.Position = UDim2.new(0, 8, 1, -18)
	barTrack.BackgroundColor3 = Color3.fromHex("#1E2636")
	barTrack.ClipsDescendants = true
	addCorner(barTrack, 6)
	barTrack.Parent = slopPill

	slopFillBar = Instance.new("Frame")
	slopFillBar.Name = "SlopFillBar"
	slopFillBar.Size = UDim2.new(0, 0, 1, 0)
	slopFillBar.BackgroundColor3 = Color3.fromHex("#39FF88")
	slopFillBar.BorderSizePixel = 0
	addCorner(slopFillBar, 6)
	slopFillBar.Parent = barTrack

	slopLabel = Instance.new("TextLabel")
	slopLabel.Name = "SlopLabel"
	slopLabel.Size = UDim2.new(0.66, -8, 0, 22)
	slopLabel.Position = UDim2.new(0, 8, 0, 4)
	slopLabel.BackgroundTransparency = 1
	slopLabel.Font = Enum.Font.GothamBold
	slopLabel.TextColor3 = Color3.fromHex("#FFFFFF")
	slopLabel.TextXAlignment = Enum.TextXAlignment.Left
	slopLabel.TextScaled = true
	slopLabel.Text = "0 / 100 Slop"
	addTextConstraint(slopLabel, 12, 22)
	slopLabel.Parent = slopPill

	rateLabel = Instance.new("TextLabel")
	rateLabel.Name = "RateLabel"
	rateLabel.Size = UDim2.new(0.34, -8, 0, 22)
	rateLabel.Position = UDim2.new(0.66, 0, 0, 4)
	rateLabel.BackgroundTransparency = 1
	rateLabel.Font = Enum.Font.GothamBold
	rateLabel.TextColor3 = Color3.fromHex("#39FF88")
	rateLabel.TextXAlignment = Enum.TextXAlignment.Right
	rateLabel.TextScaled = true
	rateLabel.Text = "+0/s"
	addTextConstraint(rateLabel, 11, 18)
	rateLabel.Parent = slopPill

	fullBadge = Instance.new("TextLabel")
	fullBadge.Name = "FullBadge"
	fullBadge.Size = UDim2.fromOffset(48, 16)
	fullBadge.Position = UDim2.new(1, -56, 1, -20)
	fullBadge.BackgroundColor3 = Color3.fromHex("#FF5A5F")
	fullBadge.Text = "FULL"
	fullBadge.Font = Enum.Font.GothamBold
	fullBadge.TextColor3 = Color3.fromHex("#FFFFFF")
	fullBadge.TextScaled = true
	fullBadge.Visible = false
	addCorner(fullBadge, 6)
	addTextConstraint(fullBadge, 10, 14)
	fullBadge.Parent = slopPill

	-- Global Trend Pill (Hype Pink #FF4FD8)
	trendPill = Instance.new("TextButton")
	trendPill.Name = "TrendPill"
	trendPill.Size = UDim2.new(0.37, -5, 1, 0)
	trendPill.Position = UDim2.new(0.63, 5, 0, 0)
	trendPill.BackgroundColor3 = Color3.fromHex("#141923")
	trendPill.BackgroundTransparency = 0.06
	trendPill.AutoButtonColor = false
	trendPill.Text = ""
	addCorner(trendPill, 10)
	addStroke(trendPill, "#FF4FD8", 2)
	trendPill.Parent = topStrip

	trendScale = Instance.new("UIScale")
	trendScale.Scale = 1
	trendScale.Parent = trendPill

	trendNameLabel = Instance.new("TextLabel")
	trendNameLabel.Name = "TrendNameLabel"
	trendNameLabel.Size = UDim2.new(0.54, -8, 1, -6)
	trendNameLabel.Position = UDim2.fromOffset(8, 3)
	trendNameLabel.BackgroundTransparency = 1
	trendNameLabel.Font = Enum.Font.GothamBold
	trendNameLabel.TextColor3 = Color3.fromHex("#FFFFFF")
	trendNameLabel.TextXAlignment = Enum.TextXAlignment.Left
	trendNameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	trendNameLabel.TextScaled = true
	trendNameLabel.Text = "Trend..."
	addTextConstraint(trendNameLabel, 11, 17)
	trendNameLabel.Parent = trendPill

	trendMultBadge = Instance.new("TextLabel")
	trendMultBadge.Name = "TrendMultBadge"
	trendMultBadge.AnchorPoint = Vector2.new(0, 0.5)
	trendMultBadge.Position = UDim2.new(0.55, 2, 0.5, 0)
	trendMultBadge.Size = UDim2.new(0.22, -4, 0, 26)
	trendMultBadge.BackgroundColor3 = Color3.fromHex("#FF4FD8")
	trendMultBadge.Font = Enum.Font.GothamBold
	trendMultBadge.TextColor3 = Color3.fromHex("#0F172A")
	trendMultBadge.TextScaled = true
	trendMultBadge.Text = "x1.0"
	addCorner(trendMultBadge, 7)
	addTextConstraint(trendMultBadge, 11, 16)
	trendMultBadge.Parent = trendPill

	trendTimerLabel = Instance.new("TextLabel")
	trendTimerLabel.Name = "TrendTimerLabel"
	trendTimerLabel.Size = UDim2.new(0.23, -8, 1, -6)
	trendTimerLabel.Position = UDim2.new(0.77, 0, 0, 3)
	trendTimerLabel.BackgroundTransparency = 1
	trendTimerLabel.Font = Enum.Font.GothamBold
	trendTimerLabel.TextColor3 = Color3.fromHex("#A9B4C7")
	trendTimerLabel.TextXAlignment = Enum.TextXAlignment.Right
	trendTimerLabel.TextScaled = true
	trendTimerLabel.Text = "02:00"
	addTextConstraint(trendTimerLabel, 11, 16)
	trendTimerLabel.Parent = trendPill

	-- Non-blocking 3s Tooltip for Trend Pill
	trendTooltip = Instance.new("Frame")
	trendTooltip.Name = "TrendTooltip"
	trendTooltip.AnchorPoint = Vector2.new(1, 0)
	trendTooltip.Position = UDim2.new(1, -12, 0, 66)
	trendTooltip.Size = UDim2.fromOffset(236, 34)
	trendTooltip.BackgroundColor3 = Color3.fromHex("#141923")
	trendTooltip.BackgroundTransparency = 0.04
	trendTooltip.Visible = false
	trendTooltip.ZIndex = 10
	addCorner(trendTooltip, 10)
	addStroke(trendTooltip, "#FF4FD8", 2)
	trendTooltip.Parent = screenGui

	trendTooltipLabel = Instance.new("TextLabel")
	trendTooltipLabel.Name = "TooltipLabel"
	trendTooltipLabel.Size = UDim2.new(1, -16, 1, -6)
	trendTooltipLabel.Position = UDim2.fromOffset(8, 3)
	trendTooltipLabel.BackgroundTransparency = 1
	trendTooltipLabel.Font = Enum.Font.GothamBold
	trendTooltipLabel.TextColor3 = Color3.fromHex("#FFFFFF")
	trendTooltipLabel.TextScaled = true
	trendTooltipLabel.Text = "Upload now for x1.0 Cash!"
	trendTooltipLabel.ZIndex = 11
	addTextConstraint(trendTooltipLabel, 12, 18)
	trendTooltipLabel.Parent = trendTooltip

	trendPill.MouseButton1Down:Connect(function()
		TweenService:Create(trendScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Scale = 0.95,
		}):Play()
	end)
	trendPill.MouseButton1Up:Connect(function()
		TweenService:Create(trendScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Scale = 1,
		}):Play()
	end)
	trendPill.Activated:Connect(function()
		local mult = if currentTrend and typeof(currentTrend.Multiplier) == "number" then currentTrend.Multiplier else 1.0
		trendTooltipLabel.Text = "Upload now for " .. TrendConfig.FormatMultiplier(mult) .. " Cash!"
		trendTooltip.Visible = true
		tooltipToken += 1
		local myToken = tooltipToken
		task.delay(3, function()
			if tooltipToken == myToken and trendTooltip and trendTooltip.Parent then
				trendTooltip.Visible = false
			end
		end)
	end)

	-- Loading Pill
	loadingPill = Instance.new("Frame")
	loadingPill.Name = "LoadingPill"
	loadingPill.AnchorPoint = Vector2.new(0.5, 0)
	loadingPill.Position = UDim2.new(0.5, 0, 0, 70)
	loadingPill.Size = UDim2.fromOffset(180, 34)
	loadingPill.BackgroundColor3 = Color3.fromHex("#141923")
	addCorner(loadingPill, 10)
	addStroke(loadingPill, "#38E8FF", 2)
	loadingPill.Parent = screenGui

	local loadTxt = Instance.new("TextLabel")
	loadTxt.Size = UDim2.fromScale(1, 1)
	loadTxt.BackgroundTransparency = 1
	loadTxt.Font = Enum.Font.GothamMedium
	loadTxt.TextColor3 = Color3.fromHex("#A9B4C7")
	loadTxt.TextScaled = true
	loadTxt.Text = "Loading..."
	addTextConstraint(loadTxt, 12, 20)
	loadTxt.Parent = loadingPill

	-- Single-line Objective Pill (First Session 0-60s only)
	objectivePill = Instance.new("Frame")
	objectivePill.Name = "ObjectivePill"
	objectivePill.AnchorPoint = Vector2.new(0.5, 0)
	objectivePill.Position = UDim2.new(0.5, 0, 0, 68)
	objectivePill.Size = UDim2.new(0.84, 0, 0, 36)
	objectivePill.BackgroundColor3 = Color3.fromHex("#141923")
	objectivePill.BackgroundTransparency = 0.08
	objectivePill.Visible = false
	addCorner(objectivePill, 10)
	objectiveStroke = addStroke(objectivePill, "#38E8FF", 2)
	objectivePill.Parent = screenGui

	local objConstraint = Instance.new("UISizeConstraint")
	objConstraint.MaxSize = Vector2.new(360, 38)
	objConstraint.Parent = objectivePill

	objectiveLabel = Instance.new("TextLabel")
	objectiveLabel.Name = "ObjectiveLabel"
	objectiveLabel.Size = UDim2.new(1, -16, 1, -6)
	objectiveLabel.Position = UDim2.fromOffset(8, 3)
	objectiveLabel.BackgroundTransparency = 1
	objectiveLabel.Font = Enum.Font.GothamBold
	objectiveLabel.TextColor3 = Color3.fromHex("#FFFFFF")
	objectiveLabel.TextScaled = true
	objectiveLabel.Text = ""
	addTextConstraint(objectiveLabel, 12, 20)
	objectiveLabel.Parent = objectivePill

	-- Active Potion Boosts Timer Strip (below top strip, auto-hidden when empty)
	activeBoostsBar = Instance.new("Frame")
	activeBoostsBar.Name = "ActiveBoostsBar"
	activeBoostsBar.AnchorPoint = Vector2.new(1, 0)
	activeBoostsBar.Position = UDim2.new(1, -12, 0, 66)
	activeBoostsBar.Size = UDim2.new(0.9, 0, 0, 24)
	activeBoostsBar.BackgroundTransparency = 1
	activeBoostsBar.Visible = false
	activeBoostsBar.Parent = screenGui

	local boostsConstraint = Instance.new("UISizeConstraint")
	boostsConstraint.MaxSize = Vector2.new(540, 26)
	boostsConstraint.Parent = activeBoostsBar

	local boostsLayout = Instance.new("UIListLayout")
	boostsLayout.FillDirection = Enum.FillDirection.Horizontal
	boostsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	boostsLayout.Padding = UDim.new(0, 6)
	boostsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	boostsLayout.Parent = activeBoostsBar

	table.clear(boostPillRefs)
	for idx, boostType in PotionConfig.BoostOrder do
		local pill = Instance.new("Frame")
		pill.Name = "BoostPill_" .. boostType
		pill.LayoutOrder = idx
		pill.Size = UDim2.fromOffset(104, 24)
		pill.BackgroundColor3 = Color3.fromHex("#141923")
		pill.BackgroundTransparency = 0.06
		pill.Visible = false
		addCorner(pill, 7)
		local accentHex = PotionConfig.GetAccentHex(boostType)
		local stroke = addStroke(pill, accentHex, 1.5)
		pill.Parent = activeBoostsBar

		local lbl = Instance.new("TextLabel")
		lbl.Name = "Label"
		lbl.Size = UDim2.new(1, -8, 1, -2)
		lbl.Position = UDim2.fromOffset(4, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBold
		lbl.Text = ""
		lbl.TextColor3 = Color3.fromHex(accentHex)
		lbl.TextScaled = true
		addTextConstraint(lbl, 9, 13)
		lbl.Parent = pill

		boostPillRefs[boostType] = {
			Frame = pill,
			Stroke = stroke,
			Label = lbl,
		}
	end

	-- Top-Center Non-Blocking Toast Stack
	toastContainer = Instance.new("Frame")
	toastContainer.Name = "ToastContainer"
	toastContainer.AnchorPoint = Vector2.new(0.5, 0)
	toastContainer.Position = UDim2.new(0.5, 0, 0, 112)
	toastContainer.Size = UDim2.new(0.8, 0, 0, 80)
	toastContainer.BackgroundTransparency = 1
	toastContainer.Parent = screenGui

	local toastConstraint = Instance.new("UISizeConstraint")
	toastConstraint.MaxSize = Vector2.new(320, 90)
	toastConstraint.Parent = toastContainer

	local toastLayout = Instance.new("UIListLayout")
	toastLayout.Padding = UDim.new(0, 6)
	toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	toastLayout.Parent = toastContainer

	-- Right-Edge Thumb Cluster (BUILD + WORKERS stacked cleanly, bottom-left thumbstick remains clear)
	local function createThumbButton(
		parentInst: Instance,
		name: string,
		titleText: string,
		strokeHex: string,
		keyText: string,
		anchor: Vector2,
		pos: UDim2,
		size: UDim2
	): (TextButton, TextLabel, UIStroke)
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.AnchorPoint = anchor
		btn.Position = pos
		btn.Size = size
		btn.BackgroundColor3 = Color3.fromHex("#1E2636")
		btn.AutoButtonColor = false
		btn.Text = ""
		addCorner(btn, 10)
		local stroke = addStroke(btn, strokeHex, 2)
		btn.Parent = parentInst

		local btnScale = Instance.new("UIScale")
		btnScale.Scale = 1
		btnScale.Parent = btn

		local lbl = Instance.new("TextLabel")
		lbl.Name = "Title"
		lbl.Size = UDim2.new(1, -10, 1, -8)
		lbl.Position = UDim2.fromOffset(5, 4)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBold
		lbl.TextColor3 = Color3.fromHex("#FFFFFF")
		lbl.TextScaled = true
		lbl.Text = titleText
		addTextConstraint(lbl, 13, 20)
		lbl.Parent = btn

		local hint = Instance.new("TextLabel")
		hint.Name = "KeyHint"
		hint.AnchorPoint = Vector2.new(1, 0)
		hint.Position = UDim2.new(1, -4, 0, 4)
		hint.Size = UDim2.fromOffset(20, 16)
		hint.BackgroundColor3 = Color3.fromHex("#141923")
		hint.BackgroundTransparency = 0.2
		hint.Font = Enum.Font.GothamBold
		hint.TextColor3 = Color3.fromHex("#A9B4C7")
		hint.TextScaled = true
		hint.Text = keyText
		addCorner(hint, 5)
		addTextConstraint(hint, 10, 13)
		hint.Parent = btn

		btn.MouseButton1Down:Connect(function()
			TweenService:Create(btnScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Scale = 0.94,
			}):Play()
		end)
		btn.MouseButton1Up:Connect(function()
			TweenService:Create(btnScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Scale = 1,
			}):Play()
		end)

		return btn, hint, stroke
	end

	buildButton, buildKeyHint = createThumbButton(
		screenGui,
		"BuildButton",
		"BUILD",
		"#38E8FF",
		"B",
		Vector2.new(1, 1),
		UDim2.new(1, -16, 1, -14),
		UDim2.fromOffset(152, 46)
	)
	workersButton, workersKeyHint = createThumbButton(
		screenGui,
		"WorkersButton",
		"WORKERS",
		"#FFD147",
		"R",
		Vector2.new(1, 1),
		UDim2.new(1, -16, 1, -68),
		UDim2.fromOffset(152, 46)
	)
	rebirthButton, rebirthKeyHint = createThumbButton(
		screenGui,
		"RebirthButton",
		"REBIRTH",
		"#A855F7",
		"T",
		Vector2.new(1, 1),
		UDim2.new(1, -16, 1, -122),
		UDim2.fromOffset(152, 46)
	)
	skillsButton, skillsKeyHint = createThumbButton(
		screenGui,
		"SkillsButton",
		"SKILLS",
		"#39FF88",
		"K",
		Vector2.new(1, 1),
		UDim2.new(1, -16, 1, -176),
		UDim2.fromOffset(152, 46)
	)
	inventoryButton, inventoryKeyHint = createThumbButton(
		screenGui,
		"InventoryButton",
		"BAG",
		"#FF4FD8",
		"I",
		Vector2.new(1, 1),
		UDim2.new(1, -16, 1, -230),
		UDim2.fromOffset(152, 46)
	)
	missionsButton, missionsKeyHint = createThumbButton(
		screenGui,
		"MissionsButton",
		"MISSIONS",
		"#FF9F1C",
		"M",
		Vector2.new(1, 1),
		UDim2.new(1, -16, 1, -284),
		UDim2.fromOffset(152, 46)
	)

	missionsReadyBadge = Instance.new("TextLabel")
	missionsReadyBadge.Name = "MissionsReadyBadge"
	missionsReadyBadge.AnchorPoint = Vector2.new(0.5, 0.5)
	missionsReadyBadge.Position = UDim2.new(0, 6, 0, 4)
	missionsReadyBadge.Size = UDim2.fromOffset(24, 24)
	missionsReadyBadge.BackgroundColor3 = Color3.fromHex("#39FF88")
	missionsReadyBadge.Font = Enum.Font.GothamBold
	missionsReadyBadge.TextColor3 = Color3.fromHex("#0F172A")
	missionsReadyBadge.TextScaled = true
	missionsReadyBadge.Text = "!"
	missionsReadyBadge.Visible = false
	addCorner(missionsReadyBadge, 12)
	addStroke(missionsReadyBadge, "#141923", 2)
	addTextConstraint(missionsReadyBadge, 11, 16)
	missionsReadyBadge.Parent = missionsButton

	bagCountBadge = Instance.new("TextLabel")
	bagCountBadge.Name = "BagBadge"
	bagCountBadge.AnchorPoint = Vector2.new(0.5, 0.5)
	bagCountBadge.Position = UDim2.new(0, 6, 0, 4)
	bagCountBadge.Size = UDim2.fromOffset(24, 24)
	bagCountBadge.BackgroundColor3 = Color3.fromHex("#FF4FD8")
	bagCountBadge.Font = Enum.Font.GothamBold
	bagCountBadge.TextColor3 = Color3.fromHex("#0F172A")
	bagCountBadge.TextScaled = true
	bagCountBadge.Text = "0"
	bagCountBadge.Visible = false
	addCorner(bagCountBadge, 12)
	addStroke(bagCountBadge, "#141923", 2)
	addTextConstraint(bagCountBadge, 11, 16)
	bagCountBadge.Parent = inventoryButton

	skillsReadyBadge = Instance.new("TextLabel")
	skillsReadyBadge.Name = "SkillsReadyBadge"
	skillsReadyBadge.AnchorPoint = Vector2.new(0.5, 0.5)
	skillsReadyBadge.Position = UDim2.new(0, 6, 0, 4)
	skillsReadyBadge.Size = UDim2.fromOffset(24, 24)
	skillsReadyBadge.BackgroundColor3 = Color3.fromHex("#39FF88")
	skillsReadyBadge.Font = Enum.Font.GothamBold
	skillsReadyBadge.TextColor3 = Color3.fromHex("#0F172A")
	skillsReadyBadge.TextScaled = true
	skillsReadyBadge.Text = "!"
	skillsReadyBadge.Visible = false
	addCorner(skillsReadyBadge, 12)
	addStroke(skillsReadyBadge, "#141923", 2)
	addTextConstraint(skillsReadyBadge, 11, 16)
	skillsReadyBadge.Parent = skillsButton

	rebirthReadyBadge = Instance.new("TextLabel")
	rebirthReadyBadge.Name = "RebirthReadyBadge"
	rebirthReadyBadge.AnchorPoint = Vector2.new(0.5, 0.5)
	rebirthReadyBadge.Position = UDim2.new(0, 6, 0, 4)
	rebirthReadyBadge.Size = UDim2.fromOffset(24, 24)
	rebirthReadyBadge.BackgroundColor3 = Color3.fromHex("#39FF88")
	rebirthReadyBadge.Font = Enum.Font.GothamBold
	rebirthReadyBadge.TextColor3 = Color3.fromHex("#0F172A")
	rebirthReadyBadge.TextScaled = true
	rebirthReadyBadge.Text = "!"
	rebirthReadyBadge.Visible = false
	addCorner(rebirthReadyBadge, 12)
	addStroke(rebirthReadyBadge, "#141923", 2)
	addTextConstraint(rebirthReadyBadge, 11, 16)
	rebirthReadyBadge.Parent = rebirthButton

	idleWorkersBadge = Instance.new("TextLabel")
	idleWorkersBadge.Name = "IdleWorkersBadge"
	idleWorkersBadge.AnchorPoint = Vector2.new(0.5, 0.5)
	idleWorkersBadge.Position = UDim2.new(0, 6, 0, 4)
	idleWorkersBadge.Size = UDim2.fromOffset(24, 24)
	idleWorkersBadge.BackgroundColor3 = Color3.fromHex("#FFD147")
	idleWorkersBadge.Font = Enum.Font.GothamBold
	idleWorkersBadge.TextColor3 = Color3.fromHex("#0F172A")
	idleWorkersBadge.TextScaled = true
	idleWorkersBadge.Text = "0"
	idleWorkersBadge.Visible = false
	addCorner(idleWorkersBadge, 12)
	addStroke(idleWorkersBadge, "#141923", 2)
	addTextConstraint(idleWorkersBadge, 11, 16)
	idleWorkersBadge.Parent = workersButton

	inventoryBadge = Instance.new("TextLabel")
	inventoryBadge.Name = "InventoryBadge"
	inventoryBadge.AnchorPoint = Vector2.new(0.5, 0.5)
	inventoryBadge.Position = UDim2.new(0, 6, 0, 4)
	inventoryBadge.Size = UDim2.fromOffset(24, 24)
	inventoryBadge.BackgroundColor3 = Color3.fromHex("#39FF88")
	inventoryBadge.Font = Enum.Font.GothamBold
	inventoryBadge.TextColor3 = Color3.fromHex("#0F172A")
	inventoryBadge.TextScaled = true
	inventoryBadge.Text = "0"
	inventoryBadge.Visible = false
	addCorner(inventoryBadge, 12)
	addStroke(inventoryBadge, "#141923", 2)
	addTextConstraint(inventoryBadge, 11, 16)
	inventoryBadge.Parent = buildButton

	buildButton.Activated:Connect(function()
		if onBuildRequested then
			onBuildRequested()
		end
	end)
	workersButton.Activated:Connect(function()
		if onWorkersRequested then
			onWorkersRequested()
		end
	end)
	rebirthButton.Activated:Connect(function()
		if onRebirthRequested then
			onRebirthRequested()
		end
	end)
	skillsButton.Activated:Connect(function()
		if onSkillsRequested then
			onSkillsRequested()
		end
	end)
	inventoryButton.Activated:Connect(function()
		if onInventoryRequested then
			onInventoryRequested()
		end
	end)
	missionsButton.Activated:Connect(function()
		if onMissionsRequested then
			onMissionsRequested()
		end
	end)

	updateKeyHintVisibility()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateKeyHintVisibility)

	local function updateTopLayout()
		local override = if RunService:IsStudio() and screenGui then screenGui:GetAttribute("TestViewportSize") else nil
		if typeof(override) == "Vector2" then
			HUDController.RecalculateLayoutForViewport(override.X, override.Y)
			return
		end
		local cam = Workspace.CurrentCamera
		if cam then
			HUDController.RecalculateLayoutForViewport(cam.ViewportSize.X, cam.ViewportSize.Y)
		end
	end

	local function bindCameraViewport()
		if viewportConn then
			viewportConn:Disconnect()
			viewportConn = nil
		end
		local cam = Workspace.CurrentCamera
		if cam then
			viewportConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateTopLayout)
		end
		updateTopLayout()
	end

	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCameraViewport)
	if RunService:IsStudio() then
		screenGui:GetAttributeChangedSignal("TestViewportSize"):Connect(updateTopLayout)
	end
	bindCameraViewport()

	local myScreenGui = screenGui
	task.spawn(function()
		while myScreenGui and myScreenGui.Parent do
			task.wait(1)
			refreshTrendTimer()
			refreshActiveBoostTimers()
		end
	end)
end

return HUDController