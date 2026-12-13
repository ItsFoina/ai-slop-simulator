--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GridConfig = require(Shared:WaitForChild("GridConfig"))
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local TrendConfig = require(Shared:WaitForChild("TrendConfig"))
local OverclockConfig = require(Shared:WaitForChild("OverclockConfig"))
local LLMConfig = require(Shared:WaitForChild("LLMConfig"))
local SkillTreeConfig = require(Shared:WaitForChild("SkillTreeConfig"))

local WorldSignifierController = {}

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

type PopupSlot = {
	Gui: BillboardGui,
	Label: TextLabel,
	BusyUntil: number,
	Token: number,
}

local POOL_SIZE = 6

local starterPrompt: BillboardGui? = nil
local bobConn: RBXScriptConnection? = nil
local popupPool: { PopupSlot } = {}
local starterPlaceCallback: (() -> ())? = nil
local workstationCallback: ((plot: Model) -> ())? = nil
local isWorkstationActiveFn: (() -> boolean)? = nil
local operatorCallback: ((plot: Model) -> ())? = nil
local repairCallback: ((slotIndex: number) -> ())? = nil
local currentTrend: { [string]: any }? = nil
local currentState: { [string]: any }? = nil
local latestOnboardingStep = 1
local trendLoopStarted = false
local watchedPlotModels: { [Model]: boolean } = {}
local watchedPlotWorkstations: { [Model]: boolean } = {}
local boundWorkstationPrompts: { [ProximityPrompt]: boolean } = {}
local boundOperatorPrompts: { [ProximityPrompt]: boolean } = {}
local boundRepairPrompts: { [ProximityPrompt]: boolean } = {}
local starterHighlightActive = false
local watchedPlotsFolder: Instance? = nil
local watchedWorkspacePlots = false

local function getOwnedPlot(): Model?
	local plots = Workspace:FindFirstChild("Plots")
	if not plots then
		return nil
	end
	for _, plot in plots:GetChildren() do
		if plot:IsA("Model") and plot:GetAttribute("OwnerUserId") == localPlayer.UserId then
			return plot
		end
	end
	return nil
end

local function getSlotPart(slotIndex: number): BasePart?
	local plot = getOwnedPlot()
	if not plot then
		return nil
	end
	local gridSlots = plot:FindFirstChild("GridSlots")
	if not gridSlots then
		return nil
	end
	local slotPart = gridSlots:FindFirstChild("Slot_" .. tostring(slotIndex))
	if slotPart and slotPart:IsA("BasePart") then
		return slotPart
	end
	return nil
end

local function hideStarterPrompt()
	if bobConn then
		bobConn:Disconnect()
		bobConn = nil
	end
	if starterPrompt then
		starterPrompt:Destroy()
		starterPrompt = nil
	end
	local existing = playerGui:FindFirstChild("StarterSlotPrompt")
	if existing then
		existing:Destroy()
	end
	if starterHighlightActive then
		starterHighlightActive = false
		local slot1 = getSlotPart(1)
		if slot1 then
			slot1.Color = Color3.fromHex("#233044")
			local outline = slot1:FindFirstChild("TileOutline")
			if outline and outline:IsA("SelectionBox") then
				outline.Color3 = Color3.fromHex("#38E8FF")
				outline.Transparency = 0.45
				outline.LineThickness = 0.04
			end
		end
	end
end

local function showStarterPrompt()
	hideStarterPrompt()
end

local function ensurePopupPool()
	if #popupPool > 0 then
		return
	end
	local existing = playerGui:FindFirstChild("FloatingFeedbackPool")
	if existing then
		existing:Destroy()
	end
	local poolFolder = Instance.new("Folder")
	poolFolder.Name = "FloatingFeedbackPool"
	poolFolder.Parent = playerGui

	for i = 1, POOL_SIZE do
		local bb = Instance.new("BillboardGui")
		bb.Name = "PooledFeedback_" .. tostring(i)
		bb.AlwaysOnTop = true
		bb.MaxDistance = 60
		bb.Size = UDim2.fromOffset(140, 36)
		bb.Enabled = false
		bb.Parent = poolFolder

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBold
		lbl.Text = ""
		lbl.TextStrokeColor3 = Color3.fromHex("#0F172A")
		lbl.TextStrokeTransparency = 0.2
		lbl.TextScaled = true
		lbl.Parent = bb

		local tc = Instance.new("UITextSizeConstraint")
		tc.MinTextSize = 14
		tc.MaxTextSize = 26
		tc.Parent = lbl

		table.insert(popupPool, {
			Gui = bb,
			Label = lbl,
			BusyUntil = 0,
			Token = 0,
		})
	end
end

function WorldSignifierController.HasOwnedPlot(): boolean
	return getOwnedPlot() ~= nil
end

local function refreshOperatorDeskScreen()
	local plot = getOwnedPlot()
	if not plot then
		return
	end
	local building = plot:FindFirstChild("Building")
	local opDesk = if building then building:FindFirstChild("OperatorDesk") else nil
	local monitor = if opDesk then opDesk:FindFirstChild("CenterMonitor") else nil
	if not monitor then
		return
	end

	local mode = if currentState and OverclockConfig.IsValidMode(currentState.OverclockMode)
		then (currentState.OverclockMode :: OverclockConfig.OverclockMode)
		else "Off"
	local tier = OverclockConfig.GetTier(mode)
	local accentHex = if tier then tier.AccentHex else "#38E8FF"
	local brokenPCs = 0
	local brokenServers = 0
	if currentState and typeof(currentState.BrokenSlots) == "table" then
		for k, isBroken in currentState.BrokenSlots do
			if isBroken == true then
				local idx = tonumber(k)
				if idx and GridConfig.GetSlotType(idx) == "Server" then
					brokenServers += 1
				else
					brokenPCs += 1
				end
			end
		end
	end

	local llmTier = LLMConfig.GetTier(if currentState then currentState.LLMLevel else 1)
	local displayText = "OPERATOR CONSOLE\nOVERCLOCK: " .. string.upper(mode) .. "\nLLM: " .. llmTier.Name
	if brokenPCs > 0 and brokenServers > 0 then
		displayText ..= string.format("\nVGA: %d DOWN • SRV: %d DOWN", brokenPCs, brokenServers)
		accentHex = "#FF5A5F"
	elseif brokenPCs > 0 then
		displayText ..= "\nVGA BROKEN: " .. tostring(brokenPCs)
		accentHex = "#FF5A5F"
	elseif brokenServers > 0 then
		displayText ..= "\nSERVERS DOWN: " .. tostring(brokenServers)
		accentHex = "#FF5A5F"
	end

	for _, guiName in { "StatusScreenFront", "StatusScreenBack" } do
		local sg = monitor:FindFirstChild(guiName)
		local bg = if sg then sg:FindFirstChild("BG") else nil
		local lbl = if bg then bg:FindFirstChild("StatusText") else nil
		if lbl and lbl:IsA("TextLabel") then
			lbl.Text = displayText
			lbl.TextColor3 = Color3.fromHex(accentHex)
		end
		local stroke = if bg then bg:FindFirstChildOfClass("UIStroke") else nil
		if stroke then
			stroke.Color = Color3.fromHex(accentHex)
		end
	end
end

local function syncPlotPrompts(plot: Model)
	local isOwner = (plot:GetAttribute("OwnerUserId") == localPlayer.UserId)
	local placed = plot:FindFirstChild("PlacedModels")
	if placed then
		for _, desc in placed:GetDescendants() do
			if desc:IsA("ProximityPrompt") and desc.Name == "UsePCPrompt" then
				local workerAttr = tostring(desc:GetAttribute("WorkerId") or "")
				local isBroken = desc:GetAttribute("IsBroken") == true
				desc.Enabled = isOwner and (workerAttr == "") and (not isBroken)
			elseif desc:IsA("ProximityPrompt") and desc.Name == "RepairPrompt" then
				local isBroken = desc:GetAttribute("IsBroken") == true
				desc.Enabled = isOwner and isBroken
				if not boundRepairPrompts[desc] then
					boundRepairPrompts[desc] = true
					desc.Triggered:Connect(function()
						if plot:GetAttribute("OwnerUserId") == localPlayer.UserId and repairCallback then
							local slotIdx = tonumber(desc:GetAttribute("SlotIndex"))
							if slotIdx then
								repairCallback(slotIdx)
							end
						end
					end)
				end
			end
		end
	end

	local building = plot:FindFirstChild("Building")
	if building then
		local opDesk = building:FindFirstChild("OperatorDesk")
		local opPrompt = if opDesk then opDesk:FindFirstChild("OperatorPrompt", true) else nil
		if opPrompt and opPrompt:IsA("ProximityPrompt") then
			opPrompt.Enabled = isOwner
			if not boundOperatorPrompts[opPrompt] then
				boundOperatorPrompts[opPrompt] = true
				opPrompt.Triggered:Connect(function()
					if plot:GetAttribute("OwnerUserId") == localPlayer.UserId and operatorCallback then
						operatorCallback(plot)
					end
				end)
			end
		end
	end

	local ws = plot:FindFirstChild("Workstation")
	if ws then
		local wsPrompt = ws:FindFirstChild("WorkstationPrompt", true)
		if wsPrompt and wsPrompt:IsA("ProximityPrompt") then
			local wsActive = if isWorkstationActiveFn then isWorkstationActiveFn() else false
			wsPrompt.Enabled = isOwner and (not wsActive)
			if not boundWorkstationPrompts[wsPrompt] then
				boundWorkstationPrompts[wsPrompt] = true
				wsPrompt.Triggered:Connect(function()
					if plot:GetAttribute("OwnerUserId") == localPlayer.UserId and workstationCallback then
						workstationCallback(plot)
					end
				end)
			end
		end
	end
end

local function syncPlotSlotLocks(plot: Model)
	if plot:GetAttribute("OwnerUserId") ~= localPlayer.UserId then
		return
	end
	local gridSlots = plot:FindFirstChild("GridSlots")
	if not gridSlots then
		return
	end
	local skillLevels = if currentState and typeof(currentState.SkillLevels) == "table" then currentState.SkillLevels else nil
	for idx = 1, 10 do
		local slotPart = gridSlots:FindFirstChild("Slot_" .. tostring(idx))
		if slotPart and slotPart:IsA("BasePart") then
			local unlocked = SkillTreeConfig.IsSlotUnlocked(idx, skillLevels)
			slotPart.Color = Color3.fromHex(if unlocked then "#233044" else "#111622")
			local outline = slotPart:FindFirstChild("TileOutline")
			if outline and outline:IsA("SelectionBox") then
				outline.Color3 = Color3.fromHex(if unlocked then "#38E8FF" else "#475569")
				outline.Transparency = if unlocked then 0.45 else 0.55
				outline.LineThickness = 0.04
			end
			local tagGui = slotPart:FindFirstChild("SlotTag")
			local tagLbl = if tagGui then tagGui:FindFirstChildOfClass("TextLabel") else nil
			if tagLbl and tagLbl:IsA("TextLabel") then
				tagLbl.Text = if unlocked then "PC" else "LOCKED"
				tagLbl.TextColor3 = Color3.fromHex(if unlocked then "#38E8FF" else "#FF5A5F")
			end
		end
	end
end

function WorldSignifierController.SyncPlotInteractions()
	local plots = Workspace:FindFirstChild("Plots")
	if not plots then
		return
	end
	if watchedPlotsFolder ~= plots then
		watchedPlotsFolder = plots
		plots.ChildAdded:Connect(function()
			task.defer(WorldSignifierController.SyncPlotInteractions)
		end)
	end
	for _, plot in plots:GetChildren() do
		if plot:IsA("Model") then
			local gridSlots = plot:FindFirstChild("GridSlots")
			local slot1 = if gridSlots then gridSlots:FindFirstChild("Slot_1") else nil
			if slot1 then
				local detector = slot1:FindFirstChildOfClass("ClickDetector")
				if detector then
					detector.MaxActivationDistance = 0
				end
			end
			syncPlotPrompts(plot)
			syncPlotSlotLocks(plot)
			local placed = plot:FindFirstChild("PlacedModels")
			if placed and not watchedPlotModels[plot] then
				watchedPlotModels[plot] = true
				placed.DescendantAdded:Connect(function(desc)
					if desc:IsA("ProximityPrompt") and (desc.Name == "UsePCPrompt" or desc.Name == "RepairPrompt") then
						task.defer(syncPlotPrompts, plot)
					end
				end)
			end
			if not watchedPlotWorkstations[plot] then
				watchedPlotWorkstations[plot] = true
				plot:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
					task.defer(WorldSignifierController.SyncPlotInteractions)
				end)
				plot.DescendantAdded:Connect(function(desc)
					if
						desc.Name == "Workstation"
						or desc.Name == "Building"
						or desc.Name == "OperatorDesk"
						or (desc:IsA("ProximityPrompt") and (desc.Name == "WorkstationPrompt" or desc.Name == "OperatorPrompt"))
					then
						task.defer(syncPlotPrompts, plot)
						task.defer(refreshOperatorDeskScreen)
					end
				end)
			end
		end
	end
	if latestOnboardingStep == 1 and getOwnedPlot() then
		showStarterPrompt()
	else
		hideStarterPrompt()
	end
	refreshOperatorDeskScreen()
end

function WorldSignifierController.ApplyState(state: { [string]: any })
	if not state or state.Ready ~= true then
		return
	end
	currentState = state
	latestOnboardingStep = state.OnboardingStep or 1
	WorldSignifierController.SyncPlotInteractions()
end

function WorldSignifierController.SpawnFloatingTextAtPart(targetPart: BasePart, text: string, colorHex: string)
	if not targetPart then
		return
	end
	ensurePopupPool()
	if #popupPool == 0 then
		return
	end

	local now = os.clock()
	local chosen: PopupSlot? = nil
	local oldest: PopupSlot = popupPool[1]
	for _, entry in popupPool do
		if now >= entry.BusyUntil then
			chosen = entry
			break
		end
		if entry.BusyUntil < oldest.BusyUntil then
			oldest = entry
		end
	end
	local entry = chosen or oldest
	entry.Token += 1
	local myToken = entry.Token
	entry.BusyUntil = now + 0.8

	local bb = entry.Gui
	local lbl = entry.Label
	local startOffset = Vector3.new(math.random(-8, 8) * 0.1, 4.2, 0)
	bb.Adornee = targetPart
	bb.StudsOffset = startOffset
	lbl.Text = text
	lbl.TextColor3 = Color3.fromHex(colorHex)
	lbl.TextTransparency = 0
	lbl.TextStrokeTransparency = 0.2
	bb.Enabled = true

	TweenService:Create(bb, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		StudsOffset = startOffset + Vector3.new(0, 2.5, 0),
	}):Play()
	TweenService:Create(lbl, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()

	task.delay(0.8, function()
		if entry.Token == myToken then
			entry.BusyUntil = 0
			bb.Enabled = false
			bb.Adornee = nil
		end
	end)
end

function WorldSignifierController.SpawnFloatingText(slotIndex: number, text: string, colorHex: string)
	local slotPart = getSlotPart(slotIndex)
	if slotPart then
		WorldSignifierController.SpawnFloatingTextAtPart(slotPart, text, colorHex)
	end
end

function WorldSignifierController.FormatGainText(prefix: string, amount: number, suffix: string): string
	return prefix .. ItemCatalog.FormatNumber(amount) .. suffix
end

local function refreshStreetBillboard()
	if not currentTrend then
		return
	end
	local billboard = Workspace:FindFirstChild("StreetBillboard")
	if not billboard then
		return
	end
	local screenBoard = billboard:FindFirstChild("ScreenBoard")
	if not screenBoard then
		return
	end

	local remaining = math.max(0, (currentTrend.EndsAt or 0) - Workspace:GetServerTimeNow())
	local mult = if typeof(currentTrend.Multiplier) == "number" then currentTrend.Multiplier else 1.0
	local trendName = tostring(currentTrend.TrendName or "Loading Trend...")
	local multText = TrendConfig.FormatMultiplier(mult) .. " CASH"
	local multColor = if mult >= 2.5
		then Color3.fromHex("#FFD147")
		else Color3.fromHex("#FF4FD8")
	local timerText = "NEXT TREND IN " .. TrendConfig.FormatCountdown(remaining)

	for _, guiName in { "FrontDisplay", "BackDisplay" } do
		local sg = screenBoard:FindFirstChild(guiName)
		if sg and sg:IsA("SurfaceGui") then
			local root = sg:FindFirstChild("Root")
			if root then
				local nameLbl = root:FindFirstChild("TrendNameLabel")
				if nameLbl and nameLbl:IsA("TextLabel") then
					nameLbl.Text = trendName
				end
				local multLbl = root:FindFirstChild("MultiplierLabel")
				if multLbl and multLbl:IsA("TextLabel") then
					multLbl.Text = multText
					multLbl.BackgroundColor3 = multColor
				end
				local timerLbl = root:FindFirstChild("TimerLabel")
				if timerLbl and timerLbl:IsA("TextLabel") then
					timerLbl.Text = timerText
				end
			end
		end
	end
end

function WorldSignifierController.ApplyTrend(trend: { [string]: any })
	if typeof(trend) ~= "table" or not trend.TrendId then
		return
	end
	currentTrend = trend
	refreshStreetBillboard()
end

function WorldSignifierController.Init(
	onStarterPlaceRequested: () -> (),
	onWorkstationRequested: ((plot: Model) -> ())?,
	isWorkstationActive: (() -> boolean)?,
	onOperatorRequested: ((plot: Model) -> ())?,
	onRepairRequested: ((slotIndex: number) -> ())?
)
	starterPlaceCallback = onStarterPlaceRequested
	workstationCallback = onWorkstationRequested
	isWorkstationActiveFn = isWorkstationActive
	operatorCallback = onOperatorRequested
	repairCallback = onRepairRequested
	ensurePopupPool()
	if not watchedWorkspacePlots then
		watchedWorkspacePlots = true
		Workspace.ChildAdded:Connect(function(child)
			if child.Name == "Plots" then
				task.defer(WorldSignifierController.SyncPlotInteractions)
			end
		end)
	end
	WorldSignifierController.SyncPlotInteractions()
	if not trendLoopStarted then
		trendLoopStarted = true
		task.spawn(function()
			while true do
				task.wait(1)
				refreshStreetBillboard()
				local owned = getOwnedPlot()
				if not owned then
					WorldSignifierController.SyncPlotInteractions()
				else
					local building = owned:FindFirstChild("Building")
					local opDesk = if building then building:FindFirstChild("OperatorDesk") else nil
					local opPrompt = if opDesk then opDesk:FindFirstChild("OperatorPrompt", true) else nil
					if opPrompt and opPrompt:IsA("ProximityPrompt") and not boundOperatorPrompts[opPrompt] then
						WorldSignifierController.SyncPlotInteractions()
					end
				end
			end
		end)
	end
end

return WorldSignifierController