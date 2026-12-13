--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local TrendConfig = require(Shared:WaitForChild("TrendConfig"))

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
local currentTrend: { [string]: any }? = nil
local latestOnboardingStep = 1
local trendLoopStarted = false
local watchedPlotModels: { [Model]: boolean } = {}
local watchedPlotWorkstations: { [Model]: boolean } = {}
local boundWorkstationPrompts: { [ProximityPrompt]: boolean } = {}
local starterHighlightActive = false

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
	local slot1 = getSlotPart(1)
	if not slot1 then
		return
	end

	starterHighlightActive = true
	slot1.Color = Color3.fromHex("#1B3B4B")
	local outline = slot1:FindFirstChild("TileOutline")
	if outline and outline:IsA("SelectionBox") then
		outline.Color3 = Color3.fromHex("#38E8FF")
		outline.Transparency = 0
		outline.LineThickness = 0.08
	end

	if starterPrompt and starterPrompt.Parent then
		return
	end

	local existing = playerGui:FindFirstChild("StarterSlotPrompt")
	if existing then
		existing:Destroy()
	end

	local bb = Instance.new("BillboardGui")
	bb.Name = "StarterSlotPrompt"
	bb.Adornee = slot1
	bb.AlwaysOnTop = true
	bb.MaxDistance = 45
	bb.Active = true
	bb.Size = UDim2.fromOffset(224, 64)
	bb.StudsOffset = Vector3.new(0, 3.2, 0)
	bb.Parent = playerGui

	local btn = Instance.new("TextButton")
	btn.Name = "PlaceButton"
	btn.Size = UDim2.fromScale(1, 1)
	btn.BackgroundColor3 = Color3.fromHex("#FFD147")
	btn.AutoButtonColor = true
	btn.Font = Enum.Font.GothamBold
	btn.Text = "Tap: Potato PC (100 Cash)"
	btn.TextColor3 = Color3.fromHex("#0F172A")
	btn.TextScaled = true
	btn.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = btn

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromHex("#FFFFFF")
	stroke.Thickness = 3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = btn

	local tc = Instance.new("UITextSizeConstraint")
	tc.MinTextSize = 13
	tc.MaxTextSize = 22
	tc.Parent = btn

	btn.Activated:Connect(function()
		if starterPlaceCallback then
			starterPlaceCallback()
		end
	end)

	starterPrompt = bb
	local startClock = os.clock()
	bobConn = RunService.Heartbeat:Connect(function()
		if not bb.Parent then
			return
		end
		local offset = math.sin((os.clock() - startClock) * 3.5) * 0.35
		bb.StudsOffset = Vector3.new(0, 3.3 + offset, 0)
	end)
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

local function syncPlotPrompts(plot: Model)
	local isOwner = (plot:GetAttribute("OwnerUserId") == localPlayer.UserId)
	local placed = plot:FindFirstChild("PlacedModels")
	if placed then
		for _, desc in placed:GetDescendants() do
			if desc:IsA("ProximityPrompt") and desc.Name == "UsePCPrompt" then
				local workerAttr = tostring(desc:GetAttribute("WorkerId") or "")
				desc.Enabled = isOwner and (workerAttr == "")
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

function WorldSignifierController.SyncPlotInteractions()
	local plots = Workspace:FindFirstChild("Plots")
	if not plots then
		return
	end
	for _, plot in plots:GetChildren() do
		if plot:IsA("Model") then
			local gridSlots = plot:FindFirstChild("GridSlots")
			local slot1 = if gridSlots then gridSlots:FindFirstChild("Slot_1") else nil
			if slot1 then
				local detector = slot1:FindFirstChildOfClass("ClickDetector")
				if detector then
					local isOwner = (plot:GetAttribute("OwnerUserId") == localPlayer.UserId)
					detector.MaxActivationDistance = if (isOwner and latestOnboardingStep == 1) then 32 else 0
				end
			end
			syncPlotPrompts(plot)
			local placed = plot:FindFirstChild("PlacedModels")
			if placed and not watchedPlotModels[plot] then
				watchedPlotModels[plot] = true
				placed.DescendantAdded:Connect(function(desc)
					if desc:IsA("ProximityPrompt") and desc.Name == "UsePCPrompt" then
						task.defer(syncPlotPrompts, plot)
					end
				end)
			end
			if not watchedPlotWorkstations[plot] then
				watchedPlotWorkstations[plot] = true
				plot.DescendantAdded:Connect(function(desc)
					if desc.Name == "Workstation" or (desc:IsA("ProximityPrompt") and desc.Name == "WorkstationPrompt") then
						task.defer(syncPlotPrompts, plot)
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
end

function WorldSignifierController.ApplyState(state: { [string]: any })
	if not state or state.Ready ~= true then
		return
	end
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
	isWorkstationActive: (() -> boolean)?
)
	starterPlaceCallback = onStarterPlaceRequested
	workstationCallback = onWorkstationRequested
	isWorkstationActiveFn = isWorkstationActive
	ensurePopupPool()
	WorldSignifierController.SyncPlotInteractions()
	if not trendLoopStarted then
		trendLoopStarted = true
		task.spawn(function()
			while true do
				task.wait(1)
				refreshStreetBillboard()
			end
		end)
	end
end

return WorldSignifierController