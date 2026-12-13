--!strict
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local RebirthConfig = require(Shared:WaitForChild("RebirthConfig"))
local LLMConfig = require(Shared:WaitForChild("LLMConfig"))
local SkillTreeConfig = require(Shared:WaitForChild("SkillTreeConfig"))

local TownHubController = {}

export type StationKind = "PCParts" | "Servers" | "Workers" | "Potions"

export type TownHubCallbacks = {
	OnOpenStation: (station: StationKind) -> (),
	OnCloseStation: () -> (),
	IsStationOpen: () -> boolean,
	OnUploadPadTriggered: () -> (),
}

local STATION_CLOSE_DISTANCE = 24
local PAD_TRIGGER_RADIUS = 4.4
local PAD_MAX_HEIGHT_DIFF = 6
local TRIGGER_ATTEMPT_DEBOUNCE = 0.6

local localPlayer = Players.LocalPlayer

local callbacks: TownHubCallbacks? = nil
local currentState: { [string]: any }? = nil
local currentTrend: { [string]: any }? = nil
local stateCooldownEndsAt = 0
local localCooldownEndsAt = 0
local lastTriggerAttempt = 0
local activeStationPart: BasePart? = nil
local connectedPrompts: { [ProximityPrompt]: boolean } = {}
local started = false

local function normalizeStation(value: any): StationKind?
	if value == "PCParts" or value == "PCs" then
		return "PCParts"
	elseif value == "Servers" or value == "Workers" or value == "Potions" then
		return value
	end
	return nil
end

local function bindPrompt(prompt: ProximityPrompt)
	if connectedPrompts[prompt] then
		return
	end
	connectedPrompts[prompt] = true

	prompt.Triggered:Connect(function(triggerPlayer: Player)
		if triggerPlayer ~= localPlayer or not callbacks then
			return
		end
		local station = normalizeStation(prompt:GetAttribute("ShopStation"))
		if not station then
			return
		end
		activeStationPart = if prompt.Parent and prompt.Parent:IsA("BasePart") then prompt.Parent else nil
		callbacks.OnOpenStation(station)
	end)
end

local function scanCentralHub()
	local wb = Workspace:FindFirstChild("WorldBlockout")
	local hub = if wb then wb:FindFirstChild("CentralHub") else nil
	if not hub then
		return
	end
	for _, desc in hub:GetDescendants() do
		if desc:IsA("ProximityPrompt") and desc.Name == "ShopPrompt" then
			bindPrompt(desc)
		end
	end
	hub.DescendantAdded:Connect(function(desc)
		if desc:IsA("ProximityPrompt") and desc.Name == "ShopPrompt" then
			bindPrompt(desc)
		end
	end)
end

function TownHubController.GetOwnedUploadPad(): BasePart?
	local plots = Workspace:FindFirstChild("Plots")
	if not plots then
		return nil
	end
	for _, plot in plots:GetChildren() do
		if plot:IsA("Model") and plot:GetAttribute("OwnerUserId") == localPlayer.UserId then
			local building = plot:FindFirstChild("Building")
			local pad = if building then building:FindFirstChild("UploadPad") else nil
			if pad and pad:IsA("BasePart") then
				return pad
			end
		end
	end
	return nil
end

local function updateUploadPad(hrp: BasePart?)
	local pad = TownHubController.GetOwnedUploadPad()
	if not pad then
		return
	end

	local slop = if currentState then (currentState.Slop or 0) else 0
	local trendMult = if currentTrend and typeof(currentTrend.Multiplier) == "number"
		then currentTrend.Multiplier
		elseif currentState and typeof(currentState.TrendMultiplier) == "number" then currentState.TrendMultiplier
		else 1.0
	local rebirths = if currentState and typeof(currentState.Rebirths) == "number" then currentState.Rebirths else 0
	local llmLevel = if currentState and typeof(currentState.LLMLevel) == "number" then currentState.LLMLevel else 1
	local skillLevels = if currentState and typeof(currentState.SkillLevels) == "table" then currentState.SkillLevels else nil
	local potionCashMult = if currentState and typeof(currentState.PotionCashMultiplier) == "number"
		then currentState.PotionCashMultiplier
		else 1.0
	local totalMult = trendMult
		* RebirthConfig.GetMoneyMultiplier(rebirths)
		* LLMConfig.GetValueMultiplier(llmLevel)
		* SkillTreeConfig.GetMoneyMultiplier(skillLevels)
		* potionCashMult

	local serverNow = Workspace:GetServerTimeNow()
	local cooldownEnds = math.max(stateCooldownEndsAt, localCooldownEndsAt)
	local remaining = math.max(0, cooldownEnds - serverNow)

	local outline = pad:FindFirstChild("PadOutline")
	local surfaceGui = pad:FindFirstChild("PadSurface")
	local surfaceLabel = if surfaceGui then surfaceGui:FindFirstChild("Label") else nil
	local statusGui = pad:FindFirstChild("UploadStatusGui")
	local statusFrame = if statusGui then statusGui:FindFirstChild("Frame") else nil
	local statusLabel = if statusFrame then statusFrame:FindFirstChild("StatusLabel") else nil

	local accentColor: Color3
	local surfaceText: string
	local statusText: string
	local statusColor: Color3

	if remaining > 0.05 then
		accentColor = Color3.fromHex("#FFD147")
		surfaceText = string.format("%.1fs", remaining)
		statusText = string.format("Cooldown: %.1fs", remaining)
		statusColor = Color3.fromHex("#FFD147")
	elseif slop >= 1 then
		local payout = math.floor(slop * totalMult)
		accentColor = Color3.fromHex("#39FF88")
		surfaceText = "UPLOAD"
		statusText = "Step to Upload (+" .. ItemCatalog.FormatNumber(payout) .. " Cash)"
		statusColor = Color3.fromHex("#39FF88")
	else
		accentColor = Color3.fromHex("#64748B")
		surfaceText = "0 SLOP"
		statusText = "0 Slop — Work at a PC"
		statusColor = Color3.fromHex("#A9B4C7")
	end

	if outline and outline:IsA("SelectionBox") then
		outline.Color3 = accentColor
	end
	if surfaceLabel and surfaceLabel:IsA("TextLabel") then
		surfaceLabel.Text = surfaceText
		surfaceLabel.TextColor3 = accentColor
	end
	if statusLabel and statusLabel:IsA("TextLabel") then
		statusLabel.Text = statusText
		statusLabel.TextColor3 = statusColor
	end
	if statusFrame then
		local stroke = statusFrame:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = accentColor
		end
	end

	if not hrp or not callbacks or slop < 1 or remaining > 0 then
		return
	end

	local dx = hrp.Position.X - pad.Position.X
	local dz = hrp.Position.Z - pad.Position.Z
	local dy = math.abs(hrp.Position.Y - pad.Position.Y)
	if math.sqrt(dx * dx + dz * dz) <= PAD_TRIGGER_RADIUS and dy <= PAD_MAX_HEIGHT_DIFF then
		local nowClock = os.clock()
		if (nowClock - lastTriggerAttempt) >= TRIGGER_ATTEMPT_DEBOUNCE then
			lastTriggerAttempt = nowClock
			callbacks.OnUploadPadTriggered()
		end
	end
end

function TownHubController.ApplyState(state: { [string]: any })
	if typeof(state) ~= "table" or state.Ready ~= true then
		return
	end
	currentState = state
	if typeof(state.UploadCooldownEndsAt) == "number" then
		stateCooldownEndsAt = state.UploadCooldownEndsAt
	end
end

function TownHubController.ApplyTrend(trend: { [string]: any })
	if typeof(trend) ~= "table" or not trend.TrendId then
		return
	end
	currentTrend = trend
end

function TownHubController.SetLocalCooldownEndsAt(endsAt: number)
	if typeof(endsAt) == "number" and endsAt > localCooldownEndsAt then
		localCooldownEndsAt = endsAt
	end
end

function TownHubController.Init(townCallbacks: TownHubCallbacks)
	callbacks = townCallbacks
	scanCentralHub()

	if started then
		return
	end
	started = true

	task.spawn(function()
		while true do
			local char = localPlayer.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
			local hrpPart = if hrp and hrp:IsA("BasePart") then hrp else nil

			if callbacks and callbacks.IsStationOpen() and activeStationPart and hrpPart then
				if (hrpPart.Position - activeStationPart.Position).Magnitude > STATION_CLOSE_DISTANCE then
					activeStationPart = nil
					callbacks.OnCloseStation()
				end
			end

			updateUploadPad(hrpPart)
			task.wait(0.15)
		end
	end)
end

return TownHubController
