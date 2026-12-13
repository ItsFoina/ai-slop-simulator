--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemCatalog = require(ReplicatedStorage.Shared.ItemCatalog)
local GridConfig = require(ReplicatedStorage.Shared.GridConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local PlotService = require(script.Parent.PlotService)
local GridService = require(script.Parent.GridService)
local DataService = require(script.Parent.DataService)
local TrendService = require(script.Parent.TrendService)
local PCWorkService = require(script.Parent.PCWorkService)

export type PlayerProfile = {
	Cash: number,
	Slop: number,
	MaxSlop: number,
	SlopPerSecond: number,
	TrendMultiplier: number,
	OnboardingStep: number,
	PlotName: string,
	GridSlots: { [number]: string },
	SlotWorkers: { [number]: string },
	Inventory: { [string]: number },
	LastActionTime: number,
	ActionLocked: boolean,
}

local ACTION_COOLDOWN = 0.25

local EconomyService = {}

local profiles: { [number]: PlayerProfile } = {}
local loadingUsers: { [number]: boolean } = {}
local removingUsers: { [number]: boolean } = {}
local started = false

local function buildSnapshot(profile: PlayerProfile): { [string]: any }
	local serializedGrid: { [string]: string } = {}
	for slotIndex, itemId in profile.GridSlots do
		serializedGrid[tostring(slotIndex)] = itemId
	end
	local serializedWorkers: { [string]: string } = {}
	for slotIndex, workerId in profile.SlotWorkers do
		serializedWorkers[tostring(slotIndex)] = workerId
	end
	return {
		Ready = true,
		Cash = profile.Cash,
		Slop = profile.Slop,
		MaxSlop = profile.MaxSlop,
		SlopPerSecond = profile.SlopPerSecond,
		TrendMultiplier = TrendService.GetMultiplier(),
		OnboardingStep = profile.OnboardingStep,
		PlotName = profile.PlotName,
		GridSlots = serializedGrid,
		SlotWorkers = serializedWorkers,
		Inventory = table.clone(profile.Inventory),
	}
end

local function updateLeaderstats(player: Player, profile: PlayerProfile)
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		return
	end
	local cashVal = leaderstats:FindFirstChild("Cash")
	if cashVal and cashVal:IsA("IntValue") then
		cashVal.Value = math.floor(profile.Cash)
	end
	local slopRateVal = leaderstats:FindFirstChild("Slop/s")
	if slopRateVal and slopRateVal:IsA("NumberValue") then
		slopRateVal.Value = profile.SlopPerSecond
	end
end

local function syncPlayer(player: Player, profile: PlayerProfile)
	Remotes.StateSync:FireClient(player, buildSnapshot(profile))
end

local function refreshProductionAndSync(player: Player, profile: PlayerProfile, updatePlotCash: boolean)
	local slopPerSec, maxSlop = GridService.ComputeProduction(profile.GridSlots, profile.SlotWorkers)
	profile.SlopPerSecond = slopPerSec
	profile.MaxSlop = maxSlop
	profile.Slop = math.min(profile.Slop, maxSlop)

	DataService.MarkDirty(player.UserId)
	updateLeaderstats(player, profile)
	if updatePlotCash then
		PlotService.UpdatePlotCash(player, profile.Cash)
	end
	syncPlayer(player, profile)
end

function EconomyService.ApplyManualClick(player: Player, slotIndex: number): (boolean, number, boolean, string?)
	local profile = profiles[player.UserId]
	if not profile then
		return false, 0, false, "Profile is still loading"
	end
	local itemId = profile.GridSlots[slotIndex]
	if not ItemCatalog.IsPC(itemId) then
		return false, 0, false, "No PC on this slot"
	end
	if profile.SlotWorkers[slotIndex] ~= nil then
		return false, 0, false, "PC is automated by a Worker"
	end
	if profile.Slop >= profile.MaxSlop then
		Remotes.FeedbackEvent:FireClient(player, {
			Type = "WorkFull",
			SlotIndex = slotIndex,
		})
		return false, 0, true, "Storage is full! Press UPLOAD"
	end

	local gain = GridConfig.ComputeSlotManualClick(profile.GridSlots, profile.SlotWorkers, slotIndex)
	if gain <= 0 then
		return false, 0, false, "Cannot work on this PC"
	end

	local nextSlop = math.min(profile.MaxSlop, profile.Slop + gain)
	local gained = nextSlop - profile.Slop
	profile.Slop = nextSlop

	DataService.MarkDirty(player.UserId)
	syncPlayer(player, profile)
	local isFull = profile.Slop >= profile.MaxSlop
	Remotes.FeedbackEvent:FireClient(player, {
		Type = "ManualWork",
		Amount = gained,
		SlotIndex = slotIndex,
		IsFull = isFull,
	})
	return true, gained, isFull, nil
end

local function withPlayerLock(player: Player, fn: (PlayerProfile) -> { [string]: any }): { [string]: any }
	local profile = profiles[player.UserId]
	if not profile then
		return { Success = false, Message = "Profile is still loading" }
	end

	local now = os.clock()
	if (now - profile.LastActionTime) < ACTION_COOLDOWN then
		return { Success = false, Message = "Please wait a moment" }
	end
	if profile.ActionLocked then
		return { Success = false, Message = "Action in progress" }
	end

	profile.ActionLocked = true
	profile.LastActionTime = now

	local ok, result = pcall(fn, profile)
	profile.ActionLocked = false

	if not ok then
		warn("[EconomyService] Action error for", player.Name, result)
		return { Success = false, Message = "Server error, please retry" }
	end
	return result
end

function EconomyService.HandleStarterPlace(player: Player): { [string]: any }
	return withPlayerLock(player, function(profile)
		local plot = PlotService.GetPlayerPlot(player)
		if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
			return { Success = false, Code = "NO_PLOT", Message = "You do not own this office" }
		end
		if profile.OnboardingStep ~= 1 or profile.GridSlots[1] ~= nil then
			return { Success = false, Message = "Starter PC already placed" }
		end

		local itemDef = ItemCatalog.GetItem("potato_pc")
		if not itemDef then
			return { Success = false, Message = "Starter item unavailable" }
		end
		if profile.Cash < itemDef.Price then
			return { Success = false, Message = "Need " .. tostring(itemDef.Price - profile.Cash) .. " more Cash" }
		end

		profile.Cash -= itemDef.Price
		profile.GridSlots[1] = itemDef.Id
		profile.OnboardingStep = 2

		GridService.SpawnItemOnSlot(plot, 1, itemDef.Id, nil, player.UserId)
		PCWorkService.BindSlotPrompt(plot, 1)
		refreshProductionAndSync(player, profile, true)
		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Toast",
			Message = "Potato PC placed! Use it [E] to make Slop!",
			IsError = false,
		})

		return { Success = true, State = buildSnapshot(profile) }
	end)
end

function EconomyService.HandleUpload(player: Player): { [string]: any }
	return withPlayerLock(player, function(profile)
		if profile.Slop < 1 then
			return { Success = false, Message = "Use a PC or hire a Worker to make Slop" }
		end

		local activeMultiplier = TrendService.GetMultiplier()
		profile.TrendMultiplier = activeMultiplier
		local payout = math.floor(profile.Slop * activeMultiplier)
		profile.Slop = 0
		profile.Cash += payout
		if profile.OnboardingStep == 2 then
			profile.OnboardingStep = 3
		end

		DataService.MarkDirty(player.UserId)
		updateLeaderstats(player, profile)
		PlotService.UpdatePlotCash(player, profile.Cash)
		syncPlayer(player, profile)
		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Upload",
			Amount = payout,
			Multiplier = activeMultiplier,
			SlotIndex = 1,
		})

		return { Success = true, Payout = payout, Multiplier = activeMultiplier, State = buildSnapshot(profile) }
	end)
end

function EconomyService.HandleBuyItem(player: Player, itemId: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid purchase request" }
		end
		if typeof(itemId) ~= "string" or #itemId == 0 or #itemId > 40 then
			return { Success = false, Code = "INVALID_ITEM", Message = "Invalid item" }
		end

		local itemDef = ItemCatalog.GetItem(itemId)
		if not itemDef or typeof(itemDef.Price) ~= "number" or itemDef.Price <= 0 then
			return { Success = false, Code = "UNKNOWN_ITEM", Message = "Unknown item" }
		end

		if profile.Cash < itemDef.Price then
			local missing = itemDef.Price - profile.Cash
			return {
				Success = false,
				Code = "INSUFFICIENT_CASH",
				Missing = missing,
				Message = "Need " .. ItemCatalog.FormatNumber(missing) .. " more Cash",
			}
		end

		profile.Cash -= itemDef.Price
		local newCount = (profile.Inventory[itemDef.Id] or 0) + 1
		profile.Inventory[itemDef.Id] = newCount

		DataService.MarkDirty(player.UserId)
		updateLeaderstats(player, profile)
		PlotService.UpdatePlotCash(player, profile.Cash)
		syncPlayer(player, profile)

		return {
			Success = true,
			ItemId = itemDef.Id,
			NewCount = newCount,
			State = buildSnapshot(profile),
		}
	end)
end

function EconomyService.HandlePlaceItem(player: Player, itemId: any, slotIndex: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid placement request" }
		end
		if typeof(itemId) ~= "string" or not ItemCatalog.GetItem(itemId) then
			return { Success = false, Code = "INVALID_ITEM", Message = "Unknown item" }
		end
		if ItemCatalog.IsWorker(itemId) then
			return { Success = false, Code = "USE_ASSIGN_WORKER", Message = "Select a PC tile to assign this Worker" }
		end
		if not GridConfig.IsValidSlot(slotIndex) then
			return { Success = false, Code = "INVALID_SLOT", Message = "Invalid slot" }
		end
		if not GridConfig.CanSlotAcceptItem(slotIndex, itemId) then
			return {
				Success = false,
				Code = "WRONG_SLOT_TYPE",
				Message = if ItemCatalog.IsPC(itemId)
					then "Place PCs on side-wall PC slots"
					else "Place Parts on center Part slots",
			}
		end

		local plot = PlotService.GetPlayerPlot(player)
		if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
			return { Success = false, Code = "NO_PLOT", Message = "You do not own this office" }
		end

		local owned = profile.Inventory[itemId] or 0
		if owned < 1 then
			return { Success = false, Code = "NOT_OWNED", Message = "Item not in Inventory" }
		end
		if profile.GridSlots[slotIndex] ~= nil then
			return { Success = false, Code = "SLOT_OCCUPIED", Message = "Tile occupied — tap Move/Store" }
		end

		if owned - 1 <= 0 then
			profile.Inventory[itemId] = nil
		else
			profile.Inventory[itemId] = owned - 1
		end
		profile.GridSlots[slotIndex] = itemId
		if slotIndex == 1 and profile.OnboardingStep < 2 then
			profile.OnboardingStep = 2
		end

		GridService.SpawnItemOnSlot(plot, slotIndex, itemId, nil, player.UserId)
		PCWorkService.BindSlotPrompt(plot, slotIndex)
		refreshProductionAndSync(player, profile, false)
		PCWorkService.RefreshSessionStats(player)

		return { Success = true, State = buildSnapshot(profile) }
	end)
end

function EconomyService.HandleMoveItem(player: Player, fromSlot: any, toSlot: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid move request" }
		end
		if not GridConfig.IsValidSlot(fromSlot) or not GridConfig.IsValidSlot(toSlot) or fromSlot == toSlot then
			return { Success = false, Code = "INVALID_SLOT", Message = "Invalid move target" }
		end

		local plot = PlotService.GetPlayerPlot(player)
		if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
			return { Success = false, Code = "NO_PLOT", Message = "You do not own this office" }
		end

		local itemId = profile.GridSlots[fromSlot]
		if not itemId then
			return { Success = false, Code = "SOURCE_EMPTY", Message = "Nothing on source tile" }
		end
		if not GridConfig.CanSlotAcceptItem(toSlot, itemId) then
			return {
				Success = false,
				Code = "WRONG_SLOT_TYPE",
				Message = if ItemCatalog.IsPC(itemId)
					then "Move PCs to a side-wall PC slot"
					else "Move Parts to a center Part slot",
			}
		end
		if profile.GridSlots[toSlot] ~= nil then
			return { Success = false, Code = "SLOT_OCCUPIED", Message = "Target tile is occupied" }
		end

		PCWorkService.ForceExitSlot(player.UserId, fromSlot)

		local attachedWorker = profile.SlotWorkers[fromSlot]
		profile.GridSlots[fromSlot] = nil
		profile.GridSlots[toSlot] = itemId
		profile.SlotWorkers[fromSlot] = nil
		profile.SlotWorkers[toSlot] = attachedWorker

		GridService.RemoveItemOnSlot(plot, fromSlot)
		GridService.SpawnItemOnSlot(plot, toSlot, itemId, attachedWorker, player.UserId)
		PCWorkService.BindSlotPrompt(plot, toSlot)

		refreshProductionAndSync(player, profile, false)
		PCWorkService.RefreshSessionStats(player)

		return { Success = true, State = buildSnapshot(profile) }
	end)
end

function EconomyService.HandleStoreItem(player: Player, slotIndex: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid store request" }
		end
		if not GridConfig.IsValidSlot(slotIndex) then
			return { Success = false, Code = "INVALID_SLOT", Message = "Invalid slot" }
		end

		local plot = PlotService.GetPlayerPlot(player)
		if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
			return { Success = false, Code = "NO_PLOT", Message = "You do not own this office" }
		end

		local itemId = profile.GridSlots[slotIndex]
		if not itemId then
			return { Success = false, Code = "SLOT_EMPTY", Message = "Tile is already empty" }
		end

		PCWorkService.ForceExitSlot(player.UserId, slotIndex)

		profile.GridSlots[slotIndex] = nil
		profile.Inventory[itemId] = (profile.Inventory[itemId] or 0) + 1

		local attachedWorker = profile.SlotWorkers[slotIndex]
		if attachedWorker then
			profile.SlotWorkers[slotIndex] = nil
			profile.Inventory[attachedWorker] = (profile.Inventory[attachedWorker] or 0) + 1
		end

		GridService.RemoveItemOnSlot(plot, slotIndex)
		refreshProductionAndSync(player, profile, false)
		PCWorkService.RefreshSessionStats(player)

		return { Success = true, State = buildSnapshot(profile) }
	end)
end

function EconomyService.HandleAssignWorker(player: Player, workerId: any, slotIndex: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid worker assignment" }
		end
		if typeof(workerId) ~= "string" or not ItemCatalog.IsWorker(workerId) then
			return { Success = false, Code = "INVALID_WORKER", Message = "Select a valid Worker" }
		end
		if not GridConfig.IsValidSlot(slotIndex) then
			return { Success = false, Code = "INVALID_SLOT", Message = "Invalid slot" }
		end

		local plot = PlotService.GetPlayerPlot(player)
		if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
			return { Success = false, Code = "NO_PLOT", Message = "You do not own this office" }
		end

		local owned = profile.Inventory[workerId] or 0
		if owned < 1 then
			return { Success = false, Code = "NOT_OWNED", Message = "Worker not in Inventory" }
		end

		local pcItemId = profile.GridSlots[slotIndex]
		if not ItemCatalog.IsPC(pcItemId) then
			return { Success = false, Code = "NOT_A_PC", Message = "Assign Workers onto a placed PC" }
		end
		if profile.SlotWorkers[slotIndex] == workerId then
			return { Success = false, Code = "SAME_WORKER", Message = "Worker already assigned here" }
		end

		PCWorkService.ForceExitSlot(player.UserId, slotIndex)

		if owned - 1 <= 0 then
			profile.Inventory[workerId] = nil
		else
			profile.Inventory[workerId] = owned - 1
		end

		local prevWorker = profile.SlotWorkers[slotIndex]
		if prevWorker then
			profile.Inventory[prevWorker] = (profile.Inventory[prevWorker] or 0) + 1
		end

		profile.SlotWorkers[slotIndex] = workerId
		GridService.SpawnItemOnSlot(plot, slotIndex, pcItemId, workerId, player.UserId)
		refreshProductionAndSync(player, profile, false)

		local workerDef = ItemCatalog.GetItem(workerId)
		local workerName = if workerDef then workerDef.Name else workerId
		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Toast",
			Message = workerName .. " assigned! Auto Slop active!",
			IsError = false,
		})

		return { Success = true, State = buildSnapshot(profile) }
	end)
end

function EconomyService.HandleUnassignWorker(player: Player, slotIndex: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid unassign request" }
		end
		if not GridConfig.IsValidSlot(slotIndex) then
			return { Success = false, Code = "INVALID_SLOT", Message = "Invalid slot" }
		end

		local plot = PlotService.GetPlayerPlot(player)
		if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
			return { Success = false, Code = "NO_PLOT", Message = "You do not own this office" }
		end

		local workerId = profile.SlotWorkers[slotIndex]
		if not workerId then
			return { Success = false, Code = "NO_WORKER", Message = "No Worker assigned to this PC" }
		end
		local pcItemId = profile.GridSlots[slotIndex]
		if not ItemCatalog.IsPC(pcItemId) then
			return { Success = false, Code = "NOT_A_PC", Message = "No PC on this slot" }
		end

		profile.SlotWorkers[slotIndex] = nil
		profile.Inventory[workerId] = (profile.Inventory[workerId] or 0) + 1

		GridService.SpawnItemOnSlot(plot, slotIndex, pcItemId, nil, player.UserId)
		PCWorkService.BindSlotPrompt(plot, slotIndex)
		refreshProductionAndSync(player, profile, false)

		return { Success = true, State = buildSnapshot(profile) }
	end)
end

function EconomyService.OnPlayerAdded(player: Player)
	local userId = player.UserId
	if profiles[userId] or loadingUsers[userId] then
		return
	end
	loadingUsers[userId] = true

	local plot = PlotService.AssignPlot(player)
	local loadedData, canSave, warningMsg = DataService.LoadProfile(player)
	loadingUsers[userId] = nil

	-- If player disconnected while DataStore was yielding, release lock cleanly
	if not player.Parent or removingUsers[userId] then
		if canSave then
			DataService.SaveProfile(userId, loadedData, true)
		end
		PlotService.ReleasePlot(player)
		return
	end

	local slopPerSec, maxSlop = GridService.ComputeProduction(loadedData.GridSlots, loadedData.SlotWorkers)
	local profile: PlayerProfile = {
		Cash = loadedData.Cash,
		Slop = math.clamp(loadedData.Slop, 0, maxSlop),
		MaxSlop = maxSlop,
		SlopPerSecond = slopPerSec,
		TrendMultiplier = TrendService.GetMultiplier(),
		OnboardingStep = loadedData.OnboardingStep,
		PlotName = if plot then plot.Name else "",
		GridSlots = loadedData.GridSlots,
		SlotWorkers = loadedData.SlotWorkers,
		Inventory = loadedData.Inventory,
		LastActionTime = 0,
		ActionLocked = false,
	}
	profiles[userId] = profile

	if plot then
		for slotIndex, itemId in profile.GridSlots do
			GridService.SpawnItemOnSlot(plot, slotIndex, itemId, profile.SlotWorkers[slotIndex], userId)
			PCWorkService.BindSlotPrompt(plot, slotIndex)
		end
	end

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local cashStat = Instance.new("IntValue")
	cashStat.Name = "Cash"
	cashStat.Value = math.floor(profile.Cash)
	cashStat.Parent = leaderstats

	local rateStat = Instance.new("NumberValue")
	rateStat.Name = "Slop/s"
	rateStat.Value = profile.SlopPerSecond
	rateStat.Parent = leaderstats

	updateLeaderstats(player, profile)
	PlotService.UpdatePlotCash(player, profile.Cash)
	syncPlayer(player, profile)

	if warningMsg then
		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Toast",
			Message = warningMsg,
			IsError = true,
		})
	end
end

function EconomyService.OnPlayerRemoving(player: Player)
	local userId = player.UserId
	removingUsers[userId] = true

	PCWorkService.ForceExitPlayer(player)

	local profile = profiles[userId]
	if profile then
		DataService.SaveProfile(userId, profile, true)
		profiles[userId] = nil
	end

	PlotService.ReleasePlot(player)
	removingUsers[userId] = nil
end

function EconomyService.ForceSave(player: Player): boolean
	local profile = profiles[player.UserId]
	if not profile then
		return false
	end
	return DataService.SaveProfile(player.UserId, profile, false)
end

function EconomyService.Init()
	DataService.RegisterActiveGetter(function(userId: number)
		return profiles[userId]
	end)
	DataService.BindShutdown()

	PCWorkService.Init({
		GetProfile = function(userId: number)
			return profiles[userId]
		end,
		ApplyManualClick = EconomyService.ApplyManualClick,
	})

	TrendService.OnTrendChanged(function(snapshot)
		for _, profile in profiles do
			profile.TrendMultiplier = snapshot.Multiplier
		end
	end)

	Remotes.RequestState.OnServerInvoke = function(player: Player)
		local profile = profiles[player.UserId]
		if not profile then
			return { Ready = false }
		end
		return buildSnapshot(profile)
	end

	Remotes.RequestStarterPlace.OnServerInvoke = function(player: Player)
		return EconomyService.HandleStarterPlace(player)
	end

	Remotes.RequestUpload.OnServerInvoke = function(player: Player)
		return EconomyService.HandleUpload(player)
	end

	Remotes.RequestBuyItem.OnServerInvoke = function(player: Player, itemId: any, extraArg: any)
		return EconomyService.HandleBuyItem(player, itemId, extraArg)
	end

	Remotes.RequestPlaceItem.OnServerInvoke = function(player: Player, itemId: any, slotIndex: any, extraArg: any)
		return EconomyService.HandlePlaceItem(player, itemId, slotIndex, extraArg)
	end

	Remotes.RequestMoveItem.OnServerInvoke = function(player: Player, fromSlot: any, toSlot: any, extraArg: any)
		return EconomyService.HandleMoveItem(player, fromSlot, toSlot, extraArg)
	end

	Remotes.RequestStoreItem.OnServerInvoke = function(player: Player, slotIndex: any, extraArg: any)
		return EconomyService.HandleStoreItem(player, slotIndex, extraArg)
	end

	Remotes.RequestAssignWorker.OnServerInvoke = function(player: Player, workerId: any, slotIndex: any, extraArg: any)
		return EconomyService.HandleAssignWorker(player, workerId, slotIndex, extraArg)
	end

	Remotes.RequestUnassignWorker.OnServerInvoke = function(player: Player, slotIndex: any, extraArg: any)
		return EconomyService.HandleUnassignWorker(player, slotIndex, extraArg)
	end

	Remotes.CompleteShopOnboarding.OnServerEvent:Connect(function(player: Player)
		local profile = profiles[player.UserId]
		if not profile then
			return
		end
		if profile.OnboardingStep == 3 then
			profile.OnboardingStep = 4
			DataService.MarkDirty(player.UserId)
			syncPlayer(player, profile)
		end
	end)

	-- Connect Slot 1 ClickDetector for world-click interaction
	local plots = workspace:FindFirstChild("Plots")
	if plots then
		for _, plot in plots:GetChildren() do
			if plot:IsA("Model") then
				local slot1 = PlotService.GetSlotPart(plot, 1)
				if slot1 then
					local detector = slot1:FindFirstChildOfClass("ClickDetector")
					if detector then
						detector.MouseClick:Connect(function(clickingPlayer: Player)
							if plot:GetAttribute("OwnerUserId") == clickingPlayer.UserId then
								EconomyService.HandleStarterPlace(clickingPlayer)
							end
						end)
					end
				end
			end
		end
	end
end

function EconomyService.Start()
	if started then
		return
	end
	started = true

	task.spawn(function()
		while true do
			task.wait(ItemCatalog.TickInterval)
			for userId, profile in profiles do
				if profile.SlopPerSecond > 0 and profile.Slop < profile.MaxSlop then
					local nextSlop = math.min(profile.MaxSlop, profile.Slop + profile.SlopPerSecond)
					local gained = nextSlop - profile.Slop
					if gained > 0 then
						profile.Slop = nextSlop
						DataService.MarkDirty(userId)
						local player = Players:GetPlayerByUserId(userId)
						if player then
							local feedbackSlot = 1
							for idx = 1, GridConfig.TotalSlots do
								local sid = profile.GridSlots[idx]
								if ItemCatalog.IsPC(sid) and profile.SlotWorkers[idx] ~= nil then
									feedbackSlot = idx
									break
								end
							end
							syncPlayer(player, profile)
							Remotes.FeedbackEvent:FireClient(player, {
								Type = "SlopTick",
								Amount = gained,
								SlotIndex = feedbackSlot,
							})
						end
					end
				end
			end
		end
	end)
end

return EconomyService