--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local TrendConfig = require(ReplicatedStorage.Shared.TrendConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

export type TrendSnapshot = {
	TrendId: string,
	TrendName: string,
	Multiplier: number,
	Tagline: string,
	EndsAt: number,
	Duration: number,
}

local TrendService = {}

local rng = Random.new()
local currentTrend: TrendConfig.TrendDef = TrendConfig.Trends[1]
local endsAt: number = 0
local started = false
local initialized = false
local onChangedCallbacks: { (TrendSnapshot) -> () } = {}

local function buildSnapshot(): TrendSnapshot
	return {
		TrendId = currentTrend.Id,
		TrendName = currentTrend.Name,
		Multiplier = currentTrend.Multiplier,
		Tagline = currentTrend.Tagline,
		EndsAt = endsAt,
		Duration = TrendConfig.RotationSeconds,
	}
end

local function pickNextTrend(excludeId: string?): TrendConfig.TrendDef
	local candidates: { TrendConfig.TrendDef } = {}
	for _, trend in TrendConfig.Trends do
		if trend.Id ~= excludeId then
			table.insert(candidates, trend)
		end
	end
	if #candidates == 0 then
		return TrendConfig.Trends[1]
	end
	return candidates[rng:NextInteger(1, #candidates)]
end

local function syncBillboardServer(snapshot: TrendSnapshot)
	local billboard = Workspace:FindFirstChild("StreetBillboard")
	if not billboard then
		return
	end

	billboard:SetAttribute("CurrentTrendId", snapshot.TrendId)
	billboard:SetAttribute("CurrentTrendName", snapshot.TrendName)
	billboard:SetAttribute("CurrentMultiplier", snapshot.Multiplier)
	billboard:SetAttribute("TrendEndsAt", snapshot.EndsAt)

	local screenBoard = billboard:FindFirstChild("ScreenBoard")
	if not screenBoard then
		return
	end

	local remaining = math.max(0, snapshot.EndsAt - Workspace:GetServerTimeNow())
	local timerText = "NEXT TREND IN " .. TrendConfig.FormatCountdown(remaining)
	local multText = TrendConfig.FormatMultiplier(snapshot.Multiplier) .. " CASH"
	local multColor = if snapshot.Multiplier >= 2.5
		then Color3.fromHex("#FFD147")
		else Color3.fromHex("#FF4FD8")

	for _, guiName in { "FrontDisplay", "BackDisplay" } do
		local sg = screenBoard:FindFirstChild(guiName)
		if sg and sg:IsA("SurfaceGui") then
			local root = sg:FindFirstChild("Root")
			if root then
				local nameLbl = root:FindFirstChild("TrendNameLabel")
				if nameLbl and nameLbl:IsA("TextLabel") then
					nameLbl.Text = snapshot.TrendName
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

local function applyNewTrend(nextTrend: TrendConfig.TrendDef, shouldBroadcast: boolean): TrendSnapshot
	currentTrend = nextTrend
	endsAt = Workspace:GetServerTimeNow() + TrendConfig.RotationSeconds

	local snapshot = buildSnapshot()
	syncBillboardServer(snapshot)

	for _, cb in onChangedCallbacks do
		task.spawn(cb, snapshot)
	end

	if shouldBroadcast then
		Remotes.TrendUpdated:FireAllClients(snapshot)
	end

	return snapshot
end

function TrendService.GetSnapshot(): TrendSnapshot
	return buildSnapshot()
end

function TrendService.GetMultiplier(): number
	return currentTrend.Multiplier
end

function TrendService.OnTrendChanged(callback: (TrendSnapshot) -> ())
	table.insert(onChangedCallbacks, callback)
end

function TrendService.ForceNextTrend(optionalTrendId: string?): TrendSnapshot
	local target: TrendConfig.TrendDef? = nil
	if typeof(optionalTrendId) == "string" and optionalTrendId ~= "" then
		target = TrendConfig.GetById(optionalTrendId)
	end
	if not target then
		target = pickNextTrend(currentTrend.Id)
	end
	return applyNewTrend(target :: TrendConfig.TrendDef, true)
end

function TrendService.Init()
	if initialized then
		return
	end
	initialized = true

	local initial = pickNextTrend(nil)
	applyNewTrend(initial, false)

	Remotes.RequestTrend.OnServerInvoke = function(_player: Player)
		return buildSnapshot()
	end

	if RunService:IsStudio() then
		local existingTestFn = ServerScriptService:FindFirstChild("TestForceTrend")
		if existingTestFn then
			existingTestFn:Destroy()
		end
		local testFn = Instance.new("BindableFunction")
		testFn.Name = "TestForceTrend"
		testFn.OnInvoke = function(trendId: any)
			local requestedId = if typeof(trendId) == "string" then trendId else nil
			return TrendService.ForceNextTrend(requestedId)
		end
		testFn.Parent = ServerScriptService
	end
end

function TrendService.Start()
	if started then
		return
	end
	started = true

	task.spawn(function()
		while true do
			task.wait(0.5)
			if Workspace:GetServerTimeNow() >= endsAt then
				applyNewTrend(pickNextTrend(currentTrend.Id), true)
			end
		end
	end)
end

return TrendService