--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemCatalog = require(ReplicatedStorage.Shared.ItemCatalog)
local GridConfig = require(ReplicatedStorage.Shared.GridConfig)
local WorkerConfig = require(ReplicatedStorage.Shared.WorkerConfig)
local RebirthConfig = require(ReplicatedStorage.Shared.RebirthConfig)
local PCPartCatalog = require(ReplicatedStorage.Shared.PCPartCatalog)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local PlotService = require(script.Parent.PlotService)
local GridService = require(script.Parent.GridService)
local DataService = require(script.Parent.DataService)
local TrendService = require(script.Parent.TrendService)
local PCWorkService = require(script.Parent.PCWorkService)
local WorkerService = require(script.Parent.WorkerService)
local PCBuilderService = require(script.Parent.PCBuilderService)

export type PlayerProfile = {
	Cash: number,
	Slop: number,
	MaxSlop: number,
	SlopPerSecond: number,
	TrendMultiplier: number,
	Rebirths: number,
	ClaimedMilestones: { [string]: boolean },
	OnboardingStep: number,
	PlotName: string,
	GridSlots: { [number]: string },
	SlotWorkers: { [number]: string },
	Workers: { [string]: WorkerConfig.WorkerRecord },
	NextWorkerSeq: number,
	Inventory: { [string]: number },
	PartInventory: { [string]: number },
	CustomPCs: { [string]: PCPartCatalog.CustomPCRecord },
	NextPCSeq: number,
	WorkbenchPC: PCPartCatalog.WorkbenchState,
	LastUploadTime: number,
	LastActionTime: number,
	ActionLocked: boolean,
}

local ACTION_COOLDOWN = 0.25
local UPLOAD_COOLDOWN = 2.0

local EconomyService = {}

local profiles: { [number]: PlayerProfile } = {}
local loadingUsers: { [number]: boolean } = {}
local removingUsers: { [number]: boolean } = {}
local started = false

local function cloneCustomPCs(src: { [string]: PCPartCatalog.CustomPCRecord }): { [string]: PCPartCatalog.CustomPCRecord }
	local out: { [string]: PCPartCatalog.CustomPCRecord } = {}
	for pcId, rec in src do
		out[pcId] = {
			Id = rec.Id,
			Name = rec.Name,
			Parts = table.clone(rec.Parts) :: PCPartCatalog.PCBuildSlots,
		}
	end
	return out
end

local function buildSnapshot(profile: PlayerProfile): { [string]: any }
	local serializedGrid: { [string]: string } = {}
	for slotIndex, itemId in profile.GridSlots do
		serializedGrid[tostring(slotIndex)] = itemId
	end
	local serializedWorkers: { [string]: string } = {}
	for slotIndex, workerId in profile.SlotWorkers do
		serializedWorkers[tostring(slotIndex)] = workerId
	end
	local serializedRoster: { [string]: WorkerConfig.WorkerRecord } = {}
	for wId, rec in profile.Workers do
		serializedRoster[wId] = table.clone(rec)
	end
	return {
		Ready = true,
		Cash = profile.Cash,
		Slop = profile.Slop,
		MaxSlop = profile.MaxSlop,
		SlopPerSecond = profile.SlopPerSecond,
		TrendMultiplier = TrendService.GetMultiplier(),
		Rebirths = profile.Rebirths,
		RebirthMultiplier = RebirthConfig.GetMoneyMultiplier(profile.Rebirths),
		NextRebirthCost = RebirthConfig.GetRebirthCost(profile.Rebirths),
		ClaimedMilestones = table.clone(profile.ClaimedMilestones),
		OnboardingStep = profile.OnboardingStep,
		PlotName = profile.PlotName,
		GridSlots = serializedGrid,
		SlotWorkers = serializedWorkers,
		Workers = serializedRoster,
		NextWorkerSeq = profile.NextWorkerSeq,
		Inventory = table.clone(profile.Inventory),
		PartInventory = table.clone(profile.PartInventory),
		CustomPCs = cloneCustomPCs(profile.CustomPCs),
		NextPCSeq = profile.NextPCSeq,
		WorkbenchPC = {
			EditingPCId = profile.WorkbenchPC.EditingPCId,
			EditingName = profile.WorkbenchPC.EditingName,
			Parts = table.clone(profile.WorkbenchPC.Parts) :: PCPartCatalog.PCBuildSlots,
		},
		UploadCooldownEndsAt = if profile.LastUploadTime > 0 then (profile.LastUploadTime + UPLOAD_COOLDOWN) else 0,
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
	local rebirthVal = leaderstats:FindFirstChild("Rebirths")
	if rebirthVal and rebirthVal:IsA("IntValue") then
		rebirthVal.Value = math.floor(profile.Rebirths)
	end
end

local function syncPlayer(player: Player, profile: PlayerProfile)
	Remotes.StateSync:FireClient(player, buildSnapshot(profile))
end

local function refreshProductionAndSync(player: Player, profile: PlayerProfile, updatePlotCash: boolean)
	local slopPerSec, maxSlop = GridService.ComputeProduction(profile.GridSlots, profile.SlotWorkers, profile.Workers)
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

local function isPlayerNearTownStation(player: Player, stationModelName: string): boolean
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not hrp or not hrp:IsA("BasePart") then
		return false
	end

	local wb = workspace:FindFirstChild("WorldBlockout")
	local hub = if wb then wb:FindFirstChild("CentralHub") else nil
	local shell = if hub then hub:FindFirstChild("ShopBuildingShell") else nil
	if not shell then
		return false
	end

	local station = shell:FindFirstChild(stationModelName)
	local targetPart: BasePart? = nil
	if station and station:IsA("Model") then
		local desk = station.PrimaryPart or station:FindFirstChild("Desk")
		if desk and desk:IsA("BasePart") then
			targetPart = desk
		end
	end
	if targetPart then
		return (hrp.Position - targetPart.Position).Magnitude <= 28
	end

	local shopFloor = shell:FindFirstChild("ShopFloor")
	if shopFloor and shopFloor:IsA("BasePart") then
		return (hrp.Position - shopFloor.Position).Magnitude <= 36
	end
	return false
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
		local plot = PlotService.GetPlayerPlot(player)
		if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
			return { Success = false, Code = "NO_PLOT", Message = "You do not own this office" }
		end

		local building = plot:FindFirstChild("Building")
		local uploadPad = if building then building:FindFirstChild("UploadPad") else nil
		if not uploadPad or not uploadPad:IsA("BasePart") then
			return { Success = false, Code = "NO_PAD", Message = "Upload Pad not ready yet" }
		end

		local char = player.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if not hrp or not hrp:IsA("BasePart") then
			return { Success = false, Code = "NOT_ON_PAD", Message = "Step on your office Upload Pad!" }
		end

		local dx = hrp.Position.X - uploadPad.Position.X
		local dz = hrp.Position.Z - uploadPad.Position.Z
		local dy = math.abs(hrp.Position.Y - uploadPad.Position.Y)
		if math.sqrt(dx * dx + dz * dz) > 7.5 or dy > 8 then
			return { Success = false, Code = "NOT_ON_PAD", Message = "Step on your office Upload Pad!" }
		end

		local serverNow = workspace:GetServerTimeNow()
		if profile.LastUploadTime > 0 then
			local remaining = (profile.LastUploadTime + UPLOAD_COOLDOWN) - serverNow
			if remaining > 0.01 then
				return {
					Success = false,
					Code = "COOLDOWN",
					Remaining = remaining,
					CooldownEndsAt = profile.LastUploadTime + UPLOAD_COOLDOWN,
					Message = string.format("Upload cooldown: %.1fs", remaining),
				}
			end
		end

		if profile.Slop < 1 then
			return { Success = false, Code = "NO_SLOP", Message = "Use a PC or hire a Worker to make Slop" }
		end

		local activeMultiplier = TrendService.GetMultiplier()
		local rebirthMult = RebirthConfig.GetMoneyMultiplier(profile.Rebirths)
		local totalMultiplier = activeMultiplier * rebirthMult
		profile.TrendMultiplier = activeMultiplier
		local payout = math.floor(profile.Slop * totalMultiplier)
		profile.Slop = 0
		profile.Cash += payout
		profile.LastUploadTime = serverNow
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
			Multiplier = totalMultiplier,
			AtUploadPad = true,
			SlotIndex = 1,
		})

		return {
			Success = true,
			Payout = payout,
			Multiplier = totalMultiplier,
			CooldownEndsAt = serverNow + UPLOAD_COOLDOWN,
			State = buildSnapshot(profile),
		}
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
		if ItemCatalog.IsPC(itemDef.Id) then
			return {
				Success = false,
				Code = "DEPRECATED_PC",
				Message = "Buy PC Parts and build PCs at your Workstation!",
			}
		end

		local stationName = "ServerShopCounter"
		if not isPlayerNearTownStation(player, stationName) then
			return { Success = false, Code = "TOO_FAR", Message = "Walk to the Town Shop Hub to buy!" }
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

function EconomyService.HandleBuyPCPart(player: Player, partId: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid purchase request" }
		end
		if not isPlayerNearTownStation(player, "PCShopCounter") then
			return {
				Success = false,
				Code = "TOO_FAR",
				Message = "Walk to PC Parts Store at Town Shop Hub!",
			}
		end

		local ok, errCode, def, newCount, errMsg = PCBuilderService.BuyPart(profile, partId)
		if not ok or not def then
			return {
				Success = false,
				Code = errCode,
				Message = errMsg or "Could not buy PC part",
			}
		end

		if profile.OnboardingStep == 3 then
			profile.OnboardingStep = 4
		end

		DataService.MarkDirty(player.UserId)
		updateLeaderstats(player, profile)
		PlotService.UpdatePlotCash(player, profile.Cash)
		syncPlayer(player, profile)

		return {
			Success = true,
			PartId = def.Id,
			NewCount = newCount,
			State = buildSnapshot(profile),
		}
	end)
end

local function isPlayerNearOwnWorkstation(player: Player): boolean
	local plot = PlotService.GetPlayerPlot(player)
	if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
		return false
	end
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not hrp or not hrp:IsA("BasePart") then
		return false
	end
	local ws = plot:FindFirstChild("Workstation")
	if not ws or not ws:IsA("Model") then
		return false
	end
	local buildDesk = ws:FindFirstChild("BuildDesk")
	local caseAnchor = if buildDesk then buildDesk:FindFirstChild("CaseAnchor") else nil
	local targetPos = if caseAnchor and caseAnchor:IsA("BasePart")
		then caseAnchor.Position
		else ws:GetPivot().Position
	return (hrp.Position - targetPos).Magnitude <= 26
end

function EconomyService.HandleWorkbenchInstall(player: Player, partId: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid install request" }
		end
		if not isPlayerNearOwnWorkstation(player) then
			return { Success = false, Code = "TOO_FAR", Message = "Walk to your Workstation desk first!" }
		end

		local ok, errCode, def, errMsg = PCBuilderService.InstallPart(profile, partId)
		if not ok or not def then
			return { Success = false, Code = errCode, Message = errMsg or "Could not install part" }
		end

		DataService.MarkDirty(player.UserId)
		syncPlayer(player, profile)
		return {
			Success = true,
			PartId = def.Id,
			Category = def.Category,
			State = buildSnapshot(profile),
		}
	end)
end

function EconomyService.HandleWorkbenchRemove(player: Player, category: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid remove request" }
		end
		if not isPlayerNearOwnWorkstation(player) then
			return { Success = false, Code = "TOO_FAR", Message = "Walk to your Workstation desk first!" }
		end

		local ok, errCode, removedIds, errMsg = PCBuilderService.RemovePart(profile, category)
		if not ok then
			return { Success = false, Code = errCode, Message = errMsg or "Could not remove part" }
		end

		DataService.MarkDirty(player.UserId)
		syncPlayer(player, profile)
		return {
			Success = true,
			RemovedIds = removedIds,
			State = buildSnapshot(profile),
		}
	end)
end

function EconomyService.HandleWorkbenchFinish(player: Player, customName: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid finish request" }
		end
		if not isPlayerNearOwnWorkstation(player) then
			return { Success = false, Code = "TOO_FAR", Message = "Walk to your Workstation desk first!" }
		end

		local ok, errCode, record, isUpdate, errMsg = PCBuilderService.FinishBuild(profile, customName)
		if not ok or not record then
			return { Success = false, Code = errCode, Message = errMsg or "PC build is incomplete" }
		end

		if profile.OnboardingStep == 3 then
			profile.OnboardingStep = 4
		end

		DataService.MarkDirty(player.UserId)
		syncPlayer(player, profile)

		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Toast",
			Message = (if isUpdate then "Updated " else "Built ") .. record.Name .. "!",
			IsError = false,
		})

		return {
			Success = true,
			PCId = record.Id,
			Name = record.Name,
			IsUpdate = isUpdate == true,
			State = buildSnapshot(profile),
		}
	end)
end

function EconomyService.HandleWorkbenchLoadPC(player: Player, pcId: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid load request" }
		end
		if not isPlayerNearOwnWorkstation(player) then
			return { Success = false, Code = "TOO_FAR", Message = "Walk to your Workstation desk first!" }
		end

		local ok, errCode, record, errMsg = PCBuilderService.LoadPCForEdit(profile, pcId)
		if not ok or not record then
			return { Success = false, Code = errCode, Message = errMsg or "Could not load PC" }
		end

		DataService.MarkDirty(player.UserId)
		syncPlayer(player, profile)

		return {
			Success = true,
			PCId = record.Id,
			Name = record.Name,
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
		if not GridConfig.IsValidSlot(slotIndex) then
			return { Success = false, Code = "INVALID_SLOT", Message = "Invalid slot" }
		end
		if not GridConfig.CanSlotAcceptItem(slotIndex, itemId) then
			return {
				Success = false,
				Code = "WRONG_SLOT_TYPE",
				Message = if ItemCatalog.IsPC(itemId)
					then "Place PCs on side-wall PC slots"
					else "Place Servers on center Server slots",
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

		GridService.SpawnItemOnSlot(plot, slotIndex, itemId, nil, player.UserId, nil)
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
					else "Move Servers to a center Server slot",
			}
		end
		if profile.GridSlots[toSlot] ~= nil then
			return { Success = false, Code = "SLOT_OCCUPIED", Message = "Target tile is occupied" }
		end

		PCWorkService.ForceExitSlot(player.UserId, fromSlot)

		local attachedWorkerId = profile.SlotWorkers[fromSlot]
		local attachedWorker = if attachedWorkerId then profile.Workers[attachedWorkerId] else nil
		profile.GridSlots[fromSlot] = nil
		profile.GridSlots[toSlot] = itemId
		profile.SlotWorkers[fromSlot] = nil
		profile.SlotWorkers[toSlot] = if attachedWorker then attachedWorkerId else nil

		GridService.RemoveItemOnSlot(plot, fromSlot)
		GridService.SpawnItemOnSlot(
			plot,
			toSlot,
			itemId,
			if attachedWorker then attachedWorker.RoleId else nil,
			player.UserId,
			if attachedWorker then WorkerService.FormatBadge(attachedWorker) else nil
		)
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
		profile.SlotWorkers[slotIndex] = nil

		GridService.RemoveItemOnSlot(plot, slotIndex)
		refreshProductionAndSync(player, profile, false)
		PCWorkService.RefreshSessionStats(player)

		return { Success = true, State = buildSnapshot(profile) }
	end)
end

function EconomyService.HandleHireWorker(player: Player, roleId: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid hire request" }
		end
		if not isPlayerNearTownStation(player, "WorkerHireCounter") then
			return { Success = false, Code = "TOO_FAR", Message = "Walk to Hire Staff at Town Shop Hub!" }
		end

		local ok, errCode, record, errMsg = WorkerService.HireWorker(profile, roleId)
		if not ok or not record then
			return { Success = false, Code = errCode, Message = errMsg or "Could not hire Worker" }
		end

		if profile.OnboardingStep == 3 then
			profile.OnboardingStep = 4
		end

		DataService.MarkDirty(player.UserId)
		updateLeaderstats(player, profile)
		PlotService.UpdatePlotCash(player, profile.Cash)
		syncPlayer(player, profile)

		local role = WorkerConfig.GetRole(record.RoleId)
		local roleName = if role then role.Name else record.RoleId
		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Toast",
			Message = "Hired " .. record.Name .. " (" .. roleName .. ")!",
			IsError = false,
		})

		return {
			Success = true,
			Worker = table.clone(record),
			State = buildSnapshot(profile),
		}
	end)
end

function EconomyService.HandleAssignWorker(player: Player, workerId: any, slotIndex: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid worker assignment" }
		end
		if not GridConfig.IsValidSlot(slotIndex) then
			return { Success = false, Code = "INVALID_SLOT", Message = "Invalid slot" }
		end

		local plot = PlotService.GetPlayerPlot(player)
		if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
			return { Success = false, Code = "NO_PLOT", Message = "You do not own this office" }
		end

		if profile.SlotWorkers[slotIndex] ~= workerId then
			PCWorkService.ForceExitSlot(player.UserId, slotIndex)
		end

		local ok, errCode, errMsg, previousSlot = WorkerService.AssignWorker(profile, plot, player, workerId, slotIndex)
		if not ok then
			return { Success = false, Code = errCode, Message = errMsg or "Could not assign Worker" }
		end

		if previousSlot then
			PCWorkService.BindSlotPrompt(plot, previousSlot)
		end
		if profile.OnboardingStep == 3 then
			profile.OnboardingStep = 4
		end

		refreshProductionAndSync(player, profile, false)

		local worker = profile.Workers[workerId]
		local workerName = if worker then worker.Name else "Worker"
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

		local plot = PlotService.GetPlayerPlot(player)
		if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
			return { Success = false, Code = "NO_PLOT", Message = "You do not own this office" }
		end

		local ok, errCode, errMsg = WorkerService.UnassignWorker(profile, plot, player, slotIndex)
		if not ok then
			return { Success = false, Code = errCode, Message = errMsg or "Could not unassign Worker" }
		end

		PCWorkService.BindSlotPrompt(plot, slotIndex)
		refreshProductionAndSync(player, profile, false)

		return { Success = true, State = buildSnapshot(profile) }
	end)
end

function EconomyService.HandleFireWorker(player: Player, workerId: any, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid fire request" }
		end

		local plot = PlotService.GetPlayerPlot(player)
		if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
			return { Success = false, Code = "NO_PLOT", Message = "You do not own this office" }
		end

		local ok, errCode, errMsg, freedSlot, firedName = WorkerService.FireWorker(profile, plot, player, workerId)
		if not ok then
			return { Success = false, Code = errCode, Message = errMsg or "Could not fire Worker" }
		end

		if freedSlot ~= nil then
			PCWorkService.BindSlotPrompt(plot, freedSlot)
		end

		refreshProductionAndSync(player, profile, false)

		local safeName = firedName or "Worker"
		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Toast",
			Message = "Fired " .. safeName .. ".",
			IsError = false,
		})

		return { Success = true, FiredName = safeName, State = buildSnapshot(profile) }
	end)
end

function EconomyService.HandleRebirth(player: Player, extraArg: any): { [string]: any }
	return withPlayerLock(player, function(profile)
		if extraArg ~= nil then
			return { Success = false, Code = "INVALID_PAYLOAD", Message = "Invalid rebirth request" }
		end

		local plot = PlotService.GetPlayerPlot(player)
		if not plot or plot:GetAttribute("OwnerUserId") ~= player.UserId then
			return { Success = false, Code = "NO_PLOT", Message = "You do not own this office" }
		end

		local cost = RebirthConfig.GetRebirthCost(profile.Rebirths)
		if profile.Cash < cost then
			local missing = cost - profile.Cash
			return {
				Success = false,
				Code = "INSUFFICIENT_CASH",
				Missing = missing,
				Message = "Need " .. ItemCatalog.FormatNumber(missing) .. " more Cash",
			}
		end

		local oldTier = RebirthConfig.GetBuildingTier(profile.Rebirths).Tier
		profile.Cash = 0
		profile.Slop = 0
		profile.Rebirths += 1

		local newTierDef = RebirthConfig.GetBuildingTier(profile.Rebirths)
		local unlockedUpgrade = newTierDef.Tier > oldTier
		local isMilestone = RebirthConfig.IsMilestone(profile.Rebirths)
		if isMilestone then
			profile.ClaimedMilestones["r_" .. tostring(profile.Rebirths)] = true
		end

		local newMult = RebirthConfig.GetMoneyMultiplier(profile.Rebirths)
		DataService.MarkDirty(player.UserId)
		updateLeaderstats(player, profile)
		PlotService.UpdatePlotStats(player, profile.Cash, profile.Rebirths)
		syncPlayer(player, profile)

		Remotes.FeedbackEvent:FireClient(player, {
			Type = "Rebirth",
			Rebirths = profile.Rebirths,
			Multiplier = newMult,
			BuildingUpgraded = unlockedUpgrade,
			BuildingName = newTierDef.Name,
			IsMilestone = isMilestone,
		})

		return {
			Success = true,
			Rebirths = profile.Rebirths,
			Multiplier = newMult,
			BuildingUpgraded = unlockedUpgrade,
			IsMilestone = isMilestone,
			State = buildSnapshot(profile),
		}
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

	local slopPerSec, maxSlop = GridService.ComputeProduction(loadedData.GridSlots, loadedData.SlotWorkers, loadedData.Workers)
	local profile: PlayerProfile = {
		Cash = loadedData.Cash,
		Slop = math.clamp(loadedData.Slop, 0, maxSlop),
		MaxSlop = maxSlop,
		SlopPerSecond = slopPerSec,
		TrendMultiplier = TrendService.GetMultiplier(),
		Rebirths = loadedData.Rebirths,
		ClaimedMilestones = loadedData.ClaimedMilestones,
		OnboardingStep = loadedData.OnboardingStep,
		PlotName = if plot then plot.Name else "",
		GridSlots = loadedData.GridSlots,
		SlotWorkers = loadedData.SlotWorkers,
		Workers = loadedData.Workers,
		NextWorkerSeq = loadedData.NextWorkerSeq,
		Inventory = loadedData.Inventory,
		PartInventory = loadedData.PartInventory,
		CustomPCs = loadedData.CustomPCs,
		NextPCSeq = loadedData.NextPCSeq,
		WorkbenchPC = loadedData.WorkbenchPC,
		LastUploadTime = 0,
		LastActionTime = 0,
		ActionLocked = false,
	}
	profiles[userId] = profile

	if plot then
		for slotIndex, itemId in profile.GridSlots do
			local workerId = profile.SlotWorkers[slotIndex]
			local worker = if workerId then profile.Workers[workerId] else nil
			GridService.SpawnItemOnSlot(
				plot,
				slotIndex,
				itemId,
				if worker then worker.RoleId else nil,
				userId,
				if worker then WorkerService.FormatBadge(worker) else nil
			)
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

	local rebirthStat = Instance.new("IntValue")
	rebirthStat.Name = "Rebirths"
	rebirthStat.Value = math.floor(profile.Rebirths)
	rebirthStat.Parent = leaderstats

	updateLeaderstats(player, profile)
	PlotService.UpdatePlotStats(player, profile.Cash, profile.Rebirths)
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

	Remotes.RequestBuyPCPart.OnServerInvoke = function(player: Player, partId: any, extraArg: any)
		return EconomyService.HandleBuyPCPart(player, partId, extraArg)
	end

	Remotes.RequestWorkbenchInstall.OnServerInvoke = function(player: Player, partId: any, extraArg: any)
		return EconomyService.HandleWorkbenchInstall(player, partId, extraArg)
	end

	Remotes.RequestWorkbenchRemove.OnServerInvoke = function(player: Player, category: any, extraArg: any)
		return EconomyService.HandleWorkbenchRemove(player, category, extraArg)
	end

	Remotes.RequestWorkbenchFinish.OnServerInvoke = function(player: Player, customName: any, extraArg: any)
		return EconomyService.HandleWorkbenchFinish(player, customName, extraArg)
	end

	Remotes.RequestWorkbenchLoadPC.OnServerInvoke = function(player: Player, pcId: any, extraArg: any)
		return EconomyService.HandleWorkbenchLoadPC(player, pcId, extraArg)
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

	Remotes.RequestHireWorker.OnServerInvoke = function(player: Player, roleId: any, extraArg: any)
		return EconomyService.HandleHireWorker(player, roleId, extraArg)
	end

	Remotes.RequestFireWorker.OnServerInvoke = function(player: Player, workerId: any, extraArg: any)
		return EconomyService.HandleFireWorker(player, workerId, extraArg)
	end

	Remotes.RequestRebirth.OnServerInvoke = function(player: Player, extraArg: any)
		return EconomyService.HandleRebirth(player, extraArg)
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
						local plot = if player then PlotService.GetPlayerPlot(player) else nil
						local leveledUp = WorkerService.TickWorkingXp(profile, plot)
						if #leveledUp > 0 then
							local newRate, newMax = GridService.ComputeProduction(
								profile.GridSlots,
								profile.SlotWorkers,
								profile.Workers
							)
							profile.SlopPerSecond = newRate
							profile.MaxSlop = newMax
							if player then
								updateLeaderstats(player, profile)
							end
						end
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
							for _, w in leveledUp do
								local mult = WorkerConfig.GetEffectiveMultiplier(w.RoleId, w.Level)
								Remotes.FeedbackEvent:FireClient(player, {
									Type = "Toast",
									Message = string.format("%s reached Lv.%d! (x%.2g Auto)", w.Name, w.Level, mult),
									IsError = false,
								})
							end
						end
					end
				end
			end
		end
	end)
end

return EconomyService