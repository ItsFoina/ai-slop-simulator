--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local ItemCatalog = require(ReplicatedStorage.Shared.ItemCatalog)
local GridConfig = require(ReplicatedStorage.Shared.GridConfig)
local PotionConfig = require(ReplicatedStorage.Shared.PotionConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local PlotService = require(script.Parent.PlotService)

export type EconomyBridge = {
	GetProfile: (number) -> any,
	ApplyManualClick: (Player, number) -> (boolean, number, boolean, string?),
}

type WorkSession = {
	Plot: Model,
	SlotIndex: number,
	Seat: Seat,
	LastClickTime: number,
	Conns: { RBXScriptConnection },
}

local CLICK_COOLDOWN = 0.09
local MAX_ENTER_DISTANCE = 24

local PCWorkService = {}

local bridge: EconomyBridge? = nil
local activeSessions: { [number]: WorkSession } = {}
local initialized = false

local function fireSessionEnded(player: Player)
	Remotes.WorkSessionChanged:FireClient(player, {
		Active = false,
	})
end

function PCWorkService.ExitPC(player: Player)
	local userId = player.UserId
	local session = activeSessions[userId]
	if not session then
		return
	end
	activeSessions[userId] = nil

	for _, conn in session.Conns do
		conn:Disconnect()
	end

	local seat = session.Seat
	if seat and seat.Parent then
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
	end

	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hum and hum.Parent then
		hum.Sit = false
	end

	fireSessionEnded(player)
end

function PCWorkService.ForceExitPlayer(player: Player)
	PCWorkService.ExitPC(player)
end

function PCWorkService.ForceExitSlot(userId: number, slotIndex: number)
	local session = activeSessions[userId]
	if not session or session.SlotIndex ~= slotIndex then
		return
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		PCWorkService.ExitPC(player)
	else
		activeSessions[userId] = nil
		for _, conn in session.Conns do
			conn:Disconnect()
		end
	end
end

function PCWorkService.RefreshSessionStats(player: Player)
	local session = activeSessions[player.UserId]
	if not session or not bridge then
		return
	end
	local profile = bridge.GetProfile(player.UserId)
	if not profile then
		PCWorkService.ExitPC(player)
		return
	end

	local itemId = profile.GridSlots[session.SlotIndex]
	local workerId = profile.SlotWorkers[session.SlotIndex]
	local isBroken = typeof(profile.BrokenSlots) == "table" and profile.BrokenSlots[session.SlotIndex] == true
	local customPC = if typeof(itemId) == "string" and typeof(profile.CustomPCs) == "table"
		then profile.CustomPCs[itemId]
		else nil
	if not customPC or workerId ~= nil or isBroken then
		PCWorkService.ExitPC(player)
		return
	end

	local rawClick = GridConfig.ComputeSlotManualClick(
		profile.GridSlots,
		profile.SlotWorkers,
		session.SlotIndex,
		profile.CustomPCs,
		profile.OverclockMode,
		profile.BrokenSlots,
		profile.LLMLevel,
		profile.SkillLevels
	)
	local slopPerClick = math.floor(rawClick * PotionConfig.GetCombinedSlopMultiplier(profile.ActivePotions) * 100 + 0.5) / 100
	Remotes.WorkSessionChanged:FireClient(player, {
		Active = true,
		SlotIndex = session.SlotIndex,
		ItemId = itemId,
		ItemName = tostring(customPC.Name or "Custom PC"),
		SlopPerClick = slopPerClick,
	})
end

function PCWorkService.EnterPC(player: Player, slotIndex: number): (boolean, string?)
	if not bridge then
		return false, "Work service unavailable"
	end
	if not GridConfig.IsValidSlot(slotIndex) then
		return false, "Invalid slot"
	end

	local profile = bridge.GetProfile(player.UserId)
	if not profile then
		return false, "Profile is still loading"
	end

	local plot = PlotService.GetPlayerPlot(player)
	if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
		return false, "You do not own this office"
	end

	local itemId = profile.GridSlots[slotIndex]
	local customPC = if typeof(itemId) == "string" and typeof(profile.CustomPCs) == "table"
		then profile.CustomPCs[itemId]
		else nil
	if not customPC then
		return false, "No PC on this slot"
	end
	if typeof(profile.BrokenSlots) == "table" and profile.BrokenSlots[slotIndex] == true then
		return false, "VGA is broken! Repair this PC first!"
	end
	if profile.SlotWorkers[slotIndex] ~= nil then
		return false, "PC is automated by a Worker"
	end

	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not hum or hum.Health <= 0 or not hrp or not hrp:IsA("BasePart") then
		return false, "Character unavailable"
	end

	local slotPart = PlotService.GetSlotPart(plot, slotIndex)
	if not slotPart or (hrp.Position - slotPart.Position).Magnitude > MAX_ENTER_DISTANCE then
		return false, "Move closer to use this PC"
	end

	local placed = plot:FindFirstChild("PlacedModels")
	local slotModel = if placed then placed:FindFirstChild("SlotModel_" .. tostring(slotIndex)) else nil
	local seatInst = if slotModel then slotModel:FindFirstChild("WorkSeat") else nil
	if not seatInst or not seatInst:IsA("Seat") then
		return false, "PC seat missing"
	end
	if seatInst.Occupant and seatInst.Occupant ~= hum then
		return false, "PC is already in use"
	end

	PCWorkService.ExitPC(player)
	seatInst:Sit(hum)

	local conns: { RBXScriptConnection } = {}
	table.insert(conns, seatInst:GetPropertyChangedSignal("Occupant"):Connect(function()
		if seatInst.Occupant ~= hum then
			PCWorkService.ExitPC(player)
		end
	end))
	table.insert(conns, hum.Died:Connect(function()
		PCWorkService.ExitPC(player)
	end))
	table.insert(conns, player.CharacterRemoving:Connect(function()
		PCWorkService.ExitPC(player)
	end))

	activeSessions[player.UserId] = {
		Plot = plot,
		SlotIndex = slotIndex,
		Seat = seatInst,
		LastClickTime = 0,
		Conns = conns,
	}

	local rawClick = GridConfig.ComputeSlotManualClick(
		profile.GridSlots,
		profile.SlotWorkers,
		slotIndex,
		profile.CustomPCs,
		profile.OverclockMode,
		profile.BrokenSlots,
		profile.LLMLevel,
		profile.SkillLevels
	)
	local slopPerClick = math.floor(rawClick * PotionConfig.GetCombinedSlopMultiplier(profile.ActivePotions) * 100 + 0.5) / 100
	Remotes.WorkSessionChanged:FireClient(player, {
		Active = true,
		SlotIndex = slotIndex,
		ItemId = itemId,
		ItemName = tostring(customPC.Name or "Custom PC"),
		SlopPerClick = slopPerClick,
	})

	return true, nil
end

function PCWorkService.BindSlotPrompt(plot: Model, slotIndex: number)
	local placed = plot:FindFirstChild("PlacedModels")
	local slotModel = if placed then placed:FindFirstChild("SlotModel_" .. tostring(slotIndex)) else nil
	if not slotModel then
		return
	end

	local prompt = slotModel:FindFirstChild("UsePCPrompt", true)
	if not prompt or not prompt:IsA("ProximityPrompt") then
		return
	end
	if prompt:GetAttribute("WorkBound") == true then
		return
	end
	prompt:SetAttribute("WorkBound", true)

	prompt.Triggered:Connect(function(triggerPlayer: Player)
		local ok, errMsg = PCWorkService.EnterPC(triggerPlayer, slotIndex)
		if not ok and errMsg then
			Remotes.FeedbackEvent:FireClient(triggerPlayer, {
				Type = "Toast",
				Message = errMsg,
				IsError = true,
			})
		end
	end)
end

local function processManualClick(player: Player): (boolean, number, boolean, string?)
	if not bridge then
		return false, 0, false, "Work service unavailable"
	end
	local session = activeSessions[player.UserId]
	if not session then
		return false, 0, false, "Not seated at a PC"
	end
	local now = os.clock()
	if (now - session.LastClickTime) < CLICK_COOLDOWN then
		return false, 0, false, "Too fast"
	end
	session.LastClickTime = now
	return bridge.ApplyManualClick(player, session.SlotIndex)
end

function PCWorkService.Init(economyBridge: EconomyBridge)
	bridge = economyBridge
	if initialized then
		return
	end
	initialized = true

	Remotes.RequestPCClick.OnServerEvent:Connect(function(player: Player)
		processManualClick(player)
	end)

	Remotes.RequestExitPC.OnServerEvent:Connect(function(player: Player)
		PCWorkService.ExitPC(player)
	end)

	if RunService:IsStudio() then
		local existing = ServerScriptService:FindFirstChild("TestPCWork")
		if existing then
			existing:Destroy()
		end
		local testFn = Instance.new("BindableFunction")
		testFn.Name = "TestPCWork"
		testFn.OnInvoke = function(action: any, arg1: any, arg2: any)
			if typeof(arg1) ~= "Instance" or not arg1:IsA("Player") then
				return { Success = false, Error = "Invalid player" }
			end
			local targetPlayer = arg1 :: Player
			if action == "enter" then
				local ok, errMsg = PCWorkService.EnterPC(targetPlayer, tonumber(arg2) or 1)
				return { Success = ok, Error = errMsg }
			elseif action == "click" then
				local ok, gained, isFull, errMsg = processManualClick(targetPlayer)
				return { Success = ok, Gained = gained, IsFull = isFull, Error = errMsg }
			elseif action == "exit" then
				PCWorkService.ExitPC(targetPlayer)
				return true
			elseif action == "status" then
				local session = activeSessions[targetPlayer.UserId]
				return {
					Active = session ~= nil,
					SlotIndex = if session then session.SlotIndex else nil,
				}
			end
			return nil
		end
		testFn.Parent = ServerScriptService
	end
end

return PCWorkService
