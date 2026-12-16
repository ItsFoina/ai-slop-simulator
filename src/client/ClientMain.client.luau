--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))

local Client = script.Parent:WaitForChild("Client")
local HUDController = require(Client:WaitForChild("HUDController"))
local ShopController = require(Client:WaitForChild("ShopController"))
local PotionShopController = require(Client:WaitForChild("PotionShopController"))
local ShopShowcaseUI = require(Client:WaitForChild("ShopShowcaseUI"))
local BuildCameraController = require(Client:WaitForChild("BuildCameraController"))
local WorkerManagerController = require(Client:WaitForChild("WorkerManagerController"))
local RebirthController = require(Client:WaitForChild("RebirthController"))
local SkillTreeController = require(Client:WaitForChild("SkillTreeController"))
local InventoryController = require(Client:WaitForChild("InventoryController"))
local MissionsController = require(Client:WaitForChild("MissionsController"))
local WorkstationCameraController = require(Client:WaitForChild("WorkstationCameraController"))
local WorkstationBuilderController = require(Client:WaitForChild("WorkstationBuilderController"))
local OperatorConsoleController = require(Client:WaitForChild("OperatorConsoleController"))
local TownHubController = require(Client:WaitForChild("TownHubController"))
local WorldSignifierController = require(Client:WaitForChild("WorldSignifierController"))
local PCWorkController = require(Client:WaitForChild("PCWorkController"))

local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local WorkerConfig = require(Shared:WaitForChild("WorkerConfig"))
local PCPartCatalog = require(Shared:WaitForChild("PCPartCatalog"))
local OverclockConfig = require(Shared:WaitForChild("OverclockConfig"))
local PotionConfig = require(Shared:WaitForChild("PotionConfig"))

local actionInFlight = false
local latestState: { [string]: any }? = nil
local latestTrend: { [string]: any }? = nil
local lastWorkFullToastTime = 0

local function applyTrend(trend: { [string]: any })
	if typeof(trend) ~= "table" or not trend.TrendId then
		return
	end
	latestTrend = trend
	HUDController.ApplyTrend(trend)
	TownHubController.ApplyTrend(trend)
	WorldSignifierController.ApplyTrend(trend)
end

local function applySnapshot(state: { [string]: any })
	if not state or state.Ready ~= true then
		return
	end
	latestState = state
	HUDController.ApplyState(state)
	ShopController.ApplyState(state)
	PotionShopController.ApplyState(state)
	ShopShowcaseUI.ApplyState(state)
	BuildCameraController.ApplyState(state)
	WorkerManagerController.ApplyState(state)
	RebirthController.ApplyState(state)
	SkillTreeController.ApplyState(state)
	InventoryController.ApplyState(state)
	MissionsController.ApplyState(state)
	WorkstationBuilderController.ApplyState(state)
	OperatorConsoleController.ApplyState(state)
	TownHubController.ApplyState(state)
	WorldSignifierController.ApplyState(state)
	PCWorkController.ApplyState(state)
end

local function onStarterPlaceRequested()
	if not latestState or latestState.Ready ~= true then
		HUDController.ShowToast("Profile is still loading", true)
		return
	end
	if actionInFlight then
		return
	end
	actionInFlight = true
	local ok, res = pcall(function()
		return Remotes.RequestStarterPlace:InvokeServer()
	end)
	actionInFlight = false

	if not ok or typeof(res) ~= "table" then
		HUDController.ShowToast("Connection error, try again", true)
		return
	end

	if res.Success then
		if res.State then
			applySnapshot(res.State)
		end
	elseif res.Message then
		HUDController.ShowToast(tostring(res.Message), true)
	end
end

local function onUploadRequested()
	if not latestState or latestState.Ready ~= true then
		return
	end
	if actionInFlight then
		return
	end
	if latestState and (latestState.Slop or 0) < 1 then
		return
	end

	actionInFlight = true
	local ok, res = pcall(function()
		return Remotes.RequestUpload:InvokeServer()
	end)
	actionInFlight = false

	if not ok or typeof(res) ~= "table" then
		HUDController.ShowToast("Upload failed, try again", true)
		return
	end

	if typeof(res.CooldownEndsAt) == "number" then
		TownHubController.SetLocalCooldownEndsAt(res.CooldownEndsAt)
	end

	if res.Success then
		if res.State then
			applySnapshot(res.State)
		end
	elseif res.Message and res.Code ~= "COOLDOWN" then
		HUDController.ShowToast(tostring(res.Message), true)
	end
end

local function onWorkersRequested()
	if WorkstationCameraController.IsActive() then
		return
	end
	if not latestState or latestState.Ready ~= true then
		HUDController.ShowToast("Profile is still loading", true)
		return
	end
	if PCWorkController.IsActive() then
		PCWorkController.RequestExit()
	end
	if BuildCameraController.IsActive() then
		BuildCameraController.Exit(true)
	end
	if ShopController.IsOpen() then
		ShopController.Close()
	end
	if PotionShopController.IsOpen() then
		PotionShopController.Close()
	end
	if ShopShowcaseUI.IsOpen() then
		ShopShowcaseUI.Close()
	end
	if RebirthController.IsOpen() then
		RebirthController.Close()
	end
	if OperatorConsoleController.IsOpen() then
		OperatorConsoleController.Close()
	end
	if SkillTreeController.IsOpen() then
		SkillTreeController.Close()
	end
	if InventoryController.IsOpen() then
		InventoryController.Close()
	end
	if MissionsController.IsOpen() then
		MissionsController.Close()
	end
	WorkerManagerController.Toggle()
end

local function onBuildRequested()
	if WorkstationCameraController.IsActive() then
		return
	end
	if not latestState or latestState.Ready ~= true then
		HUDController.ShowToast("Profile is still loading", true)
		return
	end
	if not WorldSignifierController.HasOwnedPlot() then
		HUDController.ShowToast("Setting up your office...", true)
		return
	end
	if PCWorkController.IsActive() then
		PCWorkController.RequestExit()
	end
	if ShopController.IsOpen() then
		ShopController.Close()
	end
	if PotionShopController.IsOpen() then
		PotionShopController.Close()
	end
	if ShopShowcaseUI.IsOpen() then
		ShopShowcaseUI.Close()
	end
	if WorkerManagerController.IsOpen() then
		WorkerManagerController.Close()
	end
	if RebirthController.IsOpen() then
		RebirthController.Close()
	end
	if OperatorConsoleController.IsOpen() then
		OperatorConsoleController.Close()
	end
	if SkillTreeController.IsOpen() then
		SkillTreeController.Close()
	end
	if InventoryController.IsOpen() then
		InventoryController.Close()
	end
	if MissionsController.IsOpen() then
		MissionsController.Close()
	end
	BuildCameraController.Toggle()
end

local function onRebirthRequested()
	if WorkstationCameraController.IsActive() then
		return
	end
	if not latestState or latestState.Ready ~= true then
		HUDController.ShowToast("Profile is still loading", true)
		return
	end
	if PCWorkController.IsActive() then
		PCWorkController.RequestExit()
	end
	if BuildCameraController.IsActive() then
		BuildCameraController.Exit(true)
	end
	if ShopController.IsOpen() then
		ShopController.Close()
	end
	if PotionShopController.IsOpen() then
		PotionShopController.Close()
	end
	if ShopShowcaseUI.IsOpen() then
		ShopShowcaseUI.Close()
	end
	if WorkerManagerController.IsOpen() then
		WorkerManagerController.Close()
	end
	if OperatorConsoleController.IsOpen() then
		OperatorConsoleController.Close()
	end
	if SkillTreeController.IsOpen() then
		SkillTreeController.Close()
	end
	if InventoryController.IsOpen() then
		InventoryController.Close()
	end
	if MissionsController.IsOpen() then
		MissionsController.Close()
	end
	RebirthController.Toggle()
end

local function onSkillsRequested()
	if WorkstationCameraController.IsActive() then
		return
	end
	if not latestState or latestState.Ready ~= true then
		HUDController.ShowToast("Profile is still loading", true)
		return
	end
	if PCWorkController.IsActive() then
		PCWorkController.RequestExit()
	end
	if BuildCameraController.IsActive() then
		BuildCameraController.Exit(true)
	end
	if ShopController.IsOpen() then
		ShopController.Close()
	end
	if PotionShopController.IsOpen() then
		PotionShopController.Close()
	end
	if ShopShowcaseUI.IsOpen() then
		ShopShowcaseUI.Close()
	end
	if WorkerManagerController.IsOpen() then
		WorkerManagerController.Close()
	end
	if RebirthController.IsOpen() then
		RebirthController.Close()
	end
	if OperatorConsoleController.IsOpen() then
		OperatorConsoleController.Close()
	end
	if InventoryController.IsOpen() then
		InventoryController.Close()
	end
	if MissionsController.IsOpen() then
		MissionsController.Close()
	end
	SkillTreeController.Toggle()
end

local function onInventoryRequested()
	if WorkstationCameraController.IsActive() then
		return
	end
	if not latestState or latestState.Ready ~= true then
		HUDController.ShowToast("Profile is still loading", true)
		return
	end
	if PCWorkController.IsActive() then
		PCWorkController.RequestExit()
	end
	if BuildCameraController.IsActive() then
		BuildCameraController.Exit(true)
	end
	if ShopController.IsOpen() then
		ShopController.Close()
	end
	if PotionShopController.IsOpen() then
		PotionShopController.Close()
	end
	if ShopShowcaseUI.IsOpen() then
		ShopShowcaseUI.Close()
	end
	if WorkerManagerController.IsOpen() then
		WorkerManagerController.Close()
	end
	if RebirthController.IsOpen() then
		RebirthController.Close()
	end
	if OperatorConsoleController.IsOpen() then
		OperatorConsoleController.Close()
	end
	if SkillTreeController.IsOpen() then
		SkillTreeController.Close()
	end
	if MissionsController.IsOpen() then
		MissionsController.Close()
	end
	InventoryController.Toggle()
end

local function onMissionsRequested()
	if WorkstationCameraController.IsActive() then
		return
	end
	if not latestState or latestState.Ready ~= true then
		HUDController.ShowToast("Profile is still loading", true)
		return
	end
	if PCWorkController.IsActive() then
		PCWorkController.RequestExit()
	end
	if BuildCameraController.IsActive() then
		BuildCameraController.Exit(true)
	end
	if ShopController.IsOpen() then
		ShopController.Close()
	end
	if PotionShopController.IsOpen() then
		PotionShopController.Close()
	end
	if ShopShowcaseUI.IsOpen() then
		ShopShowcaseUI.Close()
	end
	if WorkerManagerController.IsOpen() then
		WorkerManagerController.Close()
	end
	if RebirthController.IsOpen() then
		RebirthController.Close()
	end
	if OperatorConsoleController.IsOpen() then
		OperatorConsoleController.Close()
	end
	if SkillTreeController.IsOpen() then
		SkillTreeController.Close()
	end
	if InventoryController.IsOpen() then
		InventoryController.Close()
	end
	MissionsController.Toggle()
end

local function onClaimDailyLoginRequested(): { [string]: any }
	if not latestState or latestState.Ready ~= true then
		HUDController.ShowToast("Profile is still loading", true)
		return { Success = false, Message = "Profile is still loading" }
	end
	if actionInFlight then
		return { Success = false, Message = "Action in progress" }
	end

	actionInFlight = true
	local ok, res = pcall(function()
		return Remotes.RequestClaimDailyLogin:InvokeServer()
	end)
	actionInFlight = false

	if not ok or typeof(res) ~= "table" then
		HUDController.ShowToast("Claim failed, try again", true)
		return { Success = false, Message = "Claim failed" }
	end

	if res.Success then
		if res.State then
			applySnapshot(res.State)
		end
	elseif res.Message then
		HUDController.ShowToast(tostring(res.Message), true)
	end
	return res
end

local function onClaimDailyQuestRequested(questId: string): { [string]: any }
	if not latestState or latestState.Ready ~= true then
		HUDController.ShowToast("Profile is still loading", true)
		return { Success = false, Message = "Profile is still loading" }
	end
	if actionInFlight then
		return { Success = false, Message = "Action in progress" }
	end

	actionInFlight = true
	local ok, res = pcall(function()
		return Remotes.RequestClaimDailyQuest:InvokeServer(questId)
	end)
	actionInFlight = false

	if not ok or typeof(res) ~= "table" then
		HUDController.ShowToast("Claim failed, try again", true)
		return { Success = false, Message = "Claim failed" }
	end

	if res.Success then
		if res.State then
			applySnapshot(res.State)
		end
	elseif res.Message then
		HUDController.ShowToast(tostring(res.Message), true)
	end
	return res
end

local function onClaimAchievementRequested(achId: string): { [string]: any }
	if not latestState or latestState.Ready ~= true then
		HUDController.ShowToast("Profile is still loading", true)
		return { Success = false, Message = "Profile is still loading" }
	end
	if actionInFlight then
		return { Success = false, Message = "Action in progress" }
	end

	actionInFlight = true
	local ok, res = pcall(function()
		return Remotes.RequestClaimAchievement:InvokeServer(achId)
	end)
	actionInFlight = false

	if not ok or typeof(res) ~= "table" then
		HUDController.ShowToast("Claim failed, try again", true)
		return { Success = false, Message = "Claim failed" }
	end

	if res.Success then
		if res.State then
			applySnapshot(res.State)
		end
	elseif res.Message then
		HUDController.ShowToast(tostring(res.Message), true)
	end
	return res
end

local function onTeleportRequested(target: "Base" | "Lobby")
	if WorkstationCameraController.IsActive() then
		return
	end
	if not latestState or latestState.Ready ~= true then
		HUDController.ShowToast("Profile is still loading", true)
		return
	end
	if actionInFlight then
		return
	end

	if PCWorkController.IsActive() then
		PCWorkController.RequestExit()
	end
	if BuildCameraController.IsActive() then
		BuildCameraController.Exit(true)
	end
	if ShopController.IsOpen() then
		ShopController.Close()
	end
	if PotionShopController.IsOpen() then
		PotionShopController.Close()
	end
	if ShopShowcaseUI.IsOpen() then
		ShopShowcaseUI.Close()
	end
	if WorkerManagerController.IsOpen() then
		WorkerManagerController.Close()
	end
	if RebirthController.IsOpen() then
		RebirthController.Close()
	end
	if OperatorConsoleController.IsOpen() then
		OperatorConsoleController.Close()
	end
	if SkillTreeController.IsOpen() then
		SkillTreeController.Close()
	end
	if InventoryController.IsOpen() then
		InventoryController.Close()
	end
	if MissionsController.IsOpen() then
		MissionsController.Close()
	end

	actionInFlight = true
	local ok, res = pcall(function()
		return Remotes.RequestTeleport:InvokeServer(target)
	end)
	actionInFlight = false

	if not ok or typeof(res) ~= "table" then
		HUDController.ShowToast("Teleport failed, try again", true)
		return
	end

	if res.Success then
		HUDController.ShowToast(
			if target == "Base" then "Teleported to Base!" else "Teleported to Lobby!",
			false
		)
	elseif res.Message then
		HUDController.ShowToast(tostring(res.Message), true)
	end
end

local function onWorkstationRequested(plot: Model)
	if not latestState or latestState.Ready ~= true then
		HUDController.ShowToast("Profile is still loading", true)
		return
	end
	if PCWorkController.IsActive() then
		PCWorkController.RequestExit()
	end
	if BuildCameraController.IsActive() then
		BuildCameraController.Exit(true)
	end
	if ShopController.IsOpen() then
		ShopController.Close()
	end
	if PotionShopController.IsOpen() then
		PotionShopController.Close()
	end
	if ShopShowcaseUI.IsOpen() then
		ShopShowcaseUI.Close()
	end
	if WorkerManagerController.IsOpen() then
		WorkerManagerController.Close()
	end
	if RebirthController.IsOpen() then
		RebirthController.Close()
	end
	if OperatorConsoleController.IsOpen() then
		OperatorConsoleController.Close()
	end
	if SkillTreeController.IsOpen() then
		SkillTreeController.Close()
	end
	if InventoryController.IsOpen() then
		InventoryController.Close()
	end
	if MissionsController.IsOpen() then
		MissionsController.Close()
	end
	WorkstationCameraController.Enter(plot)
end

local function onOperatorRequested(plot: Model)
	if WorkstationCameraController.IsActive() then
		return
	end
	if not latestState or latestState.Ready ~= true then
		HUDController.ShowToast("Profile is still loading", true)
		return
	end
	if PCWorkController.IsActive() then
		PCWorkController.RequestExit()
	end
	if BuildCameraController.IsActive() then
		BuildCameraController.Exit(true)
	end
	if ShopController.IsOpen() then
		ShopController.Close()
	end
	if PotionShopController.IsOpen() then
		PotionShopController.Close()
	end
	if ShopShowcaseUI.IsOpen() then
		ShopShowcaseUI.Close()
	end
	if WorkerManagerController.IsOpen() then
		WorkerManagerController.Close()
	end
	if RebirthController.IsOpen() then
		RebirthController.Close()
	end
	if SkillTreeController.IsOpen() then
		SkillTreeController.Close()
	end
	if InventoryController.IsOpen() then
		InventoryController.Close()
	end
	if MissionsController.IsOpen() then
		MissionsController.Close()
	end
	OperatorConsoleController.Open(plot)
end

local function onSetOverclockRequested(mode: OverclockConfig.OverclockMode): { [string]: any }
	if not latestState or latestState.Ready ~= true then
		return { Success = false, Message = "Profile is still loading" }
	end
	if actionInFlight then
		return { Success = false, Message = "Action in progress" }
	end

	actionInFlight = true
	local ok, res = pcall(function()
		return Remotes.RequestSetOverclock:InvokeServer(mode)
	end)
	actionInFlight = false

	if not ok or typeof(res) ~= "table" then
		HUDController.ShowToast("Overclock error, try again", true)
		return { Success = false, Message = "Overclock error" }
	end

	if res.Success then
		if res.State then
			applySnapshot(res.State)
		end
	elseif res.Message then
		HUDController.ShowToast(tostring(res.Message), true)
	end
	return res
end

local function onUpgradeLLMRequested(): { [string]: any }
	if not latestState or latestState.Ready ~= true then
		return { Success = false, Message = "Profile is still loading" }
	end
	if actionInFlight then
		return { Success = false, Message = "Action in progress" }
	end

	actionInFlight = true
	local ok, res = pcall(function()
		return Remotes.RequestUpgradeLLM:InvokeServer()
	end)
	actionInFlight = false

	if not ok or typeof(res) ~= "table" then
		HUDController.ShowToast("LLM upgrade error, try again", true)
		return { Success = false, Message = "LLM upgrade error" }
	end

	if res.Success then
		if res.State then
			applySnapshot(res.State)
		end
	elseif res.Message then
		HUDController.ShowToast(tostring(res.Message), true)
	end
	return res
end

local function onUpgradeSkillRequested(nodeId: string): { [string]: any }
	if not latestState or latestState.Ready ~= true then
		return { Success = false, Message = "Profile is still loading" }
	end
	if actionInFlight then
		return { Success = false, Message = "Action in progress" }
	end

	actionInFlight = true
	local ok, res = pcall(function()
		return Remotes.RequestUpgradeSkill:InvokeServer(nodeId)
	end)
	actionInFlight = false

	if not ok or typeof(res) ~= "table" then
		HUDController.ShowToast("Skill upgrade error, try again", true)
		return { Success = false, Message = "Skill upgrade error" }
	end

	if res.Success then
		if res.State then
			applySnapshot(res.State)
		end
	elseif res.Message then
		HUDController.ShowToast(tostring(res.Message), true)
	end
	return res
end

local function onRepairSlotRequested(slotIndex: number)
	if not latestState or latestState.Ready ~= true then
		return
	end
	if actionInFlight then
		return
	end

	actionInFlight = true
	local ok, res = pcall(function()
		return Remotes.RequestRepairSlot:InvokeServer(slotIndex)
	end)
	actionInFlight = false

	if not ok or typeof(res) ~= "table" then
		HUDController.ShowToast("Repair failed, try again", true)
		return
	end

	if res.Success then
		if res.State then
			applySnapshot(res.State)
		end
	elseif res.Message then
		HUDController.ShowToast(tostring(res.Message), true)
	end
end

local function onExecuteRebirthRequested(): { [string]: any }
	if not latestState or latestState.Ready ~= true then
		return { Success = false, Message = "Profile is still loading" }
	end
	if actionInFlight then
		return { Success = false, Message = "Action in progress" }
	end

	actionInFlight = true
	local ok, res = pcall(function()
		return Remotes.RequestRebirth:InvokeServer()
	end)
	actionInFlight = false

	if not ok or typeof(res) ~= "table" then
		HUDController.ShowToast("Rebirth failed, try again", true)
		return { Success = false, Message = "Rebirth failed" }
	end

	if res.Success then
		if res.State then
			applySnapshot(res.State)
		end
	elseif res.Message then
		HUDController.ShowToast(tostring(res.Message), true)
	end
	return res
end

local function onBuyItemRequested(itemId: string): { [string]: any }
	if not latestState or latestState.Ready ~= true then
		HUDController.ShowToast("Profile is still loading", true)
		return { Success = false, Message = "Profile is still loading" }
	end
	if actionInFlight then
		return { Success = false, Message = "Action in progress" }
	end

	actionInFlight = true
	local ok, res = pcall(function()
		return Remotes.RequestBuyItem:InvokeServer(itemId)
	end)
	actionInFlight = false

	if not ok or typeof(res) ~= "table" then
		HUDController.ShowToast("Purchase failed, try again", true)
		return { Success = false, Message = "Purchase failed" }
	end

	if res.Success then
		if res.State then
			applySnapshot(res.State)
		end
		local def = ItemCatalog.GetItem(itemId)
		local itemName = if def then def.Name else itemId
		HUDController.ShowToast("Bought " .. itemName .. "!", false)
	elseif res.Message then
		HUDController.ShowToast(tostring(res.Message), true)
	end

	return res
end

local function onBuyPCPartRequested(partId: string): { [string]: any }
	if not latestState or latestState.Ready ~= true then
		HUDController.ShowToast("Profile is still loading", true)
		return { Success = false, Message = "Profile is still loading" }
	end
	if actionInFlight then
		return { Success = false, Message = "Action in progress" }
	end

	actionInFlight = true
	local ok, res = pcall(function()
		return Remotes.RequestBuyPCPart:InvokeServer(partId)
	end)
	actionInFlight = false

	if not ok or typeof(res) ~= "table" then
		HUDController.ShowToast("Purchase failed, try again", true)
		return { Success = false, Message = "Purchase failed" }
	end

	if res.Success then
		if res.State then
			applySnapshot(res.State)
		end
		local def = PCPartCatalog.GetPart(partId)
		local partName = if def then def.Name else partId
		HUDController.ShowToast("Bought " .. partName .. "!", false)
	elseif res.Message then
		HUDController.ShowToast(tostring(res.Message), true)
	end

	return res
end

local function onBuyPotionRequested(potionId: string): { [string]: any }
	if not latestState or latestState.Ready ~= true then
		HUDController.ShowToast("Profile is still loading", true)
		return { Success = false, Message = "Profile is still loading" }
	end
	if actionInFlight then
		return { Success = false, Message = "Action in progress" }
	end

	actionInFlight = true
	local ok, res = pcall(function()
		return Remotes.RequestBuyPotion:InvokeServer(potionId)
	end)
	actionInFlight = false

	if not ok or typeof(res) ~= "table" then
		HUDController.ShowToast("Purchase failed, try again", true)
		return { Success = false, Message = "Purchase failed" }
	end

	if res.Success then
		if res.State then
			applySnapshot(res.State)
		end
		local def = PotionConfig.GetPotion(potionId)
		local potName = if def then def.Name else potionId
		HUDController.ShowToast("Bought " .. potName .. "!", false)
	elseif res.Message then
		HUDController.ShowToast(tostring(res.Message), true)
	end

	return res
end

local function onUsePotionRequested(potionId: string): { [string]: any }
	if not latestState or latestState.Ready ~= true then
		HUDController.ShowToast("Profile is still loading", true)
		return { Success = false, Message = "Profile is still loading" }
	end
	if actionInFlight then
		return { Success = false, Message = "Action in progress" }
	end

	actionInFlight = true
	local ok, res = pcall(function()
		return Remotes.RequestUsePotion:InvokeServer(potionId)
	end)
	actionInFlight = false

	if not ok or typeof(res) ~= "table" then
		HUDController.ShowToast("Could not use potion, try again", true)
		return { Success = false, Message = "Use failed" }
	end

	if res.Success then
		if res.State then
			applySnapshot(res.State)
		end
	elseif res.Message then
		HUDController.ShowToast(tostring(res.Message), true)
	end

	return res
end

local function onPlaceNowRequested(itemId: string)
	ShopController.Close()
	PotionShopController.Close()
	ShopShowcaseUI.Close()
	InventoryController.Close()
	MissionsController.Close()
	if not WorldSignifierController.HasOwnedPlot() then
		HUDController.ShowToast("Setting up your office...", true)
		return
	end
	BuildCameraController.Enter(itemId)
end

local function onPlaceItemRequested(itemId: string, slotIndex: number): { [string]: any }
	if not latestState or latestState.Ready ~= true then
		return { Success = false, Message = "Profile is still loading" }
	end
	if actionInFlight then
		return { Success = false, Message = "Action in progress" }
	end

	actionInFlight = true
	local ok, res = pcall(function()
		return Remotes.RequestPlaceItem:InvokeServer(itemId, slotIndex)
	end)
	actionInFlight = false

	if not ok or typeof(res) ~= "table" then
		HUDController.ShowToast("Place failed, try again", true)
		return { Success = false, Message = "Place failed" }
	end

	if res.Success then
		if res.State then
			applySnapshot(res.State)
		end
	elseif res.Message then
		HUDController.ShowToast(tostring(res.Message), true)
	end
	return res
end

local function onMoveItemRequested(fromSlot: number, toSlot: number): { [string]: any }
	if not latestState or latestState.Ready ~= true then
		return { Success = false, Message = "Profile is still loading" }
	end
	if actionInFlight then
		return { Success = false, Message = "Action in progress" }
	end

	actionInFlight = true
	local ok, res = pcall(function()
		return Remotes.RequestMoveItem:InvokeServer(fromSlot, toSlot)
	end)
	actionInFlight = false

	if not ok or typeof(res) ~= "table" then
		HUDController.ShowToast("Move failed, try again", true)
		return { Success = false, Message = "Move failed" }
	end

	if res.Success then
		if res.State then
			applySnapshot(res.State)
		end
	elseif res.Message then
		HUDController.ShowToast(tostring(res.Message), true)
	end
	return res
end

local function onStoreItemRequested(slotIndex: number): { [string]: any }
	if not latestState or latestState.Ready ~= true then
		return { Success = false, Message = "Profile is still loading" }
	end
	if actionInFlight then
		return { Success = false, Message = "Action in progress" }
	end

	actionInFlight = true
	local ok, res = pcall(function()
		return Remotes.RequestStoreItem:InvokeServer(slotIndex)
	end)
	actionInFlight = false

	if not ok or typeof(res) ~= "table" then
		HUDController.ShowToast("Store failed, try again", true)
		return { Success = false, Message = "Store failed" }
	end

	if res.Success then
		if res.State then
			applySnapshot(res.State)
		end
	elseif res.Message then
		HUDController.ShowToast(tostring(res.Message), true)
	end
	return res
end

local function onHireWorkerRequested(roleId: string): { [string]: any }
	if not latestState or latestState.Ready ~= true then
		HUDController.ShowToast("Profile is still loading", true)
		return { Success = false, Message = "Profile is still loading" }
	end
	if actionInFlight then
		return { Success = false, Message = "Action in progress" }
	end

	actionInFlight = true
	local ok, res = pcall(function()
		return Remotes.RequestHireWorker:InvokeServer(roleId)
	end)
	actionInFlight = false

	if not ok or typeof(res) ~= "table" then
		HUDController.ShowToast("Hire failed, try again", true)
		return { Success = false, Message = "Hire failed" }
	end

	if res.Success then
		if res.State then
			applySnapshot(res.State)
		end
		if typeof(res.Worker) == "table" then
			local roleDef = WorkerConfig.GetRole(tostring(res.Worker.RoleId))
			local roleName = if roleDef then roleDef.Name else tostring(res.Worker.RoleId)
			HUDController.ShowToast("Hired " .. tostring(res.Worker.Name) .. " (" .. roleName .. ")!", false)
		end
	elseif res.Message then
		HUDController.ShowToast(tostring(res.Message), true)
	end
	return res
end

local function onAssignWorkerRequested(workerId: string, slotIndex: number): { [string]: any }
	if not latestState or latestState.Ready ~= true then
		return { Success = false, Message = "Profile is still loading" }
	end
	if actionInFlight then
		return { Success = false, Message = "Action in progress" }
	end

	actionInFlight = true
	local ok, res = pcall(function()
		return Remotes.RequestAssignWorker:InvokeServer(workerId, slotIndex)
	end)
	actionInFlight = false

	if not ok or typeof(res) ~= "table" then
		HUDController.ShowToast("Assign failed, try again", true)
		return { Success = false, Message = "Assign failed" }
	end

	if res.Success then
		if res.State then
			applySnapshot(res.State)
		end
	elseif res.Message then
		HUDController.ShowToast(tostring(res.Message), true)
	end
	return res
end

local function onUnassignWorkerRequested(slotIndex: number): { [string]: any }
	if not latestState or latestState.Ready ~= true then
		return { Success = false, Message = "Profile is still loading" }
	end
	if actionInFlight then
		return { Success = false, Message = "Action in progress" }
	end

	actionInFlight = true
	local ok, res = pcall(function()
		return Remotes.RequestUnassignWorker:InvokeServer(slotIndex)
	end)
	actionInFlight = false

	if not ok or typeof(res) ~= "table" then
		HUDController.ShowToast("Unassign failed, try again", true)
		return { Success = false, Message = "Unassign failed" }
	end

	if res.Success then
		if res.State then
			applySnapshot(res.State)
		end
	elseif res.Message then
		HUDController.ShowToast(tostring(res.Message), true)
	end
	return res
end

local function onFireWorkerRequested(workerId: string): { [string]: any }
	if not latestState or latestState.Ready ~= true then
		return { Success = false, Message = "Profile is still loading" }
	end
	if actionInFlight then
		return { Success = false, Message = "Action in progress" }
	end

	actionInFlight = true
	local ok, res = pcall(function()
		return Remotes.RequestFireWorker:InvokeServer(workerId)
	end)
	actionInFlight = false

	if not ok or typeof(res) ~= "table" then
		HUDController.ShowToast("Fire failed, try again", true)
		return { Success = false, Message = "Fire failed" }
	end

	if res.Success then
		if res.State then
			applySnapshot(res.State)
		end
	elseif res.Message then
		HUDController.ShowToast(tostring(res.Message), true)
	end
	return res
end

local function hasPlacedPC(): boolean
	if not latestState or typeof(latestState.GridSlots) ~= "table" or typeof(latestState.CustomPCs) ~= "table" then
		return false
	end
	for _, itemId in latestState.GridSlots do
		if typeof(itemId) == "string" and latestState.CustomPCs[itemId] ~= nil then
			return true
		end
	end
	return false
end

local function invokeWorkbenchRemote(remote: RemoteFunction, ...: any): { [string]: any }
	if not latestState or latestState.Ready ~= true then
		return { Success = false, Message = "Profile is still loading" }
	end
	if actionInFlight then
		return { Success = false, Message = "Action in progress" }
	end

	local args = table.pack(...)
	actionInFlight = true
	local ok, res = pcall(function()
		return remote:InvokeServer(table.unpack(args, 1, args.n))
	end)
	actionInFlight = false

	if not ok or typeof(res) ~= "table" then
		HUDController.ShowToast("Workbench error, try again", true)
		return { Success = false, Message = "Workbench error" }
	end

	if res.Success then
		if res.State then
			applySnapshot(res.State)
		end
	elseif res.Message then
		HUDController.ShowToast(tostring(res.Message), true)
	end
	return res
end

HUDController.Init(
	onBuildRequested,
	onWorkersRequested,
	onRebirthRequested,
	onSkillsRequested,
	onInventoryRequested,
	onTeleportRequested,
	onMissionsRequested
)
ShopController.Init({
	OnBuyItem = onBuyItemRequested,
	OnBuyPCPart = onBuyPCPartRequested,
	OnHireWorker = onHireWorkerRequested,
	OnPlaceNow = onPlaceNowRequested,
})
PotionShopController.Init({
	OnBuyPotion = onBuyPotionRequested,
})
ShopShowcaseUI.Init({
	OnBuyItem = onBuyItemRequested,
	OnBuyPCPart = onBuyPCPartRequested,
	OnHireWorker = onHireWorkerRequested,
	OnBuyPotion = onBuyPotionRequested,
	OnPlaceNow = onPlaceNowRequested,
	OnOpenChanged = function(isOpen: boolean)
		HUDController.SetVisible(not isOpen)
	end,
})
WorkerManagerController.Init({
	OnStartAssignMode = function(workerId: string)
		if not hasPlacedPC() then
			HUDController.ShowToast("Place a PC in BUILD mode first!", true)
			return
		end
		if not WorldSignifierController.HasOwnedPlot() then
			HUDController.ShowToast("Setting up your office...", true)
			return
		end
		WorkerManagerController.Close()
		BuildCameraController.EnterAssignWorker(workerId)
	end,
	OnFireWorker = onFireWorkerRequested,
})
RebirthController.Init({
	OnExecuteRebirth = onExecuteRebirthRequested,
})
SkillTreeController.Init({
	OnUpgradeSkill = onUpgradeSkillRequested,
})
InventoryController.Init({
	OnPlaceItem = onPlaceNowRequested,
	OnUsePotion = onUsePotionRequested,
})
MissionsController.Init({
	OnClaimDailyLogin = onClaimDailyLoginRequested,
	OnClaimDailyQuest = onClaimDailyQuestRequested,
	OnClaimAchievement = onClaimAchievementRequested,
})
BuildCameraController.Init({
	OnPlaceItem = onPlaceItemRequested,
	OnMoveItem = onMoveItemRequested,
	OnStoreItem = onStoreItemRequested,
	OnAssignWorker = onAssignWorkerRequested,
	OnUnassignWorker = onUnassignWorkerRequested,
	OnCancelAssignWorker = function(workerId: string)
		WorkerManagerController.Open(workerId)
	end,
	OnEnter = function()
		HUDController.SetVisible(false)
	end,
	OnExit = function()
		HUDController.SetVisible(true)
	end,
})
WorkstationCameraController.Init({
	OnEnter = function(plot: Model)
		HUDController.SetVisible(false)
		WorkstationBuilderController.OnWorkbenchOpened(plot)
	end,
	OnExit = function()
		WorkstationBuilderController.OnWorkbenchClosed()
		HUDController.SetVisible(true)
		WorldSignifierController.SyncPlotInteractions()
	end,
	OnEscapeIntercept = function(): boolean
		return WorkstationBuilderController.HandleEscape()
	end,
})
WorkstationBuilderController.Init({
	OnInstallPart = function(partId: string)
		return invokeWorkbenchRemote(Remotes.RequestWorkbenchInstall, partId)
	end,
	OnRemovePart = function(category)
		return invokeWorkbenchRemote(Remotes.RequestWorkbenchRemove, category)
	end,
	OnFinishBuild = function(customName: string?)
		return invokeWorkbenchRemote(Remotes.RequestWorkbenchFinish, customName)
	end,
	OnLoadPC = function(pcId: string)
		return invokeWorkbenchRemote(Remotes.RequestWorkbenchLoadPC, pcId)
	end,
})
OperatorConsoleController.Init({
	OnSetOverclock = onSetOverclockRequested,
	OnUpgradeLLM = onUpgradeLLMRequested,
})
WorldSignifierController.Init(
	onStarterPlaceRequested,
	onWorkstationRequested,
	function()
		return WorkstationCameraController.IsActive()
	end,
	onOperatorRequested,
	onRepairSlotRequested
)
PCWorkController.Init({
	OnSessionChanged = function(active: boolean)
		HUDController.SetWorkMode(active)
	end,
})
TownHubController.Init({
	OnOpenStation = function(station)
		if WorkstationCameraController.IsActive() then
			return
		end
		if not latestState or latestState.Ready ~= true then
			return
		end
		if PCWorkController.IsActive() then
			PCWorkController.RequestExit()
		end
		if BuildCameraController.IsActive() then
			BuildCameraController.Exit(true)
		end
		if WorkerManagerController.IsOpen() then
			WorkerManagerController.Close()
		end
		if RebirthController.IsOpen() then
			RebirthController.Close()
		end
		if OperatorConsoleController.IsOpen() then
			OperatorConsoleController.Close()
		end
		if SkillTreeController.IsOpen() then
			SkillTreeController.Close()
		end
		if InventoryController.IsOpen() then
			InventoryController.Close()
		end
		if ShopController.IsOpen() then
			ShopController.Close()
		end
		if PotionShopController.IsOpen() then
			PotionShopController.Close()
		end
		ShopShowcaseUI.Open(station)
		if latestState.OnboardingStep == 3 then
			Remotes.CompleteShopOnboarding:FireServer()
		end
	end,
	OnCloseStation = function()
		ShopController.Close()
		PotionShopController.Close()
		ShopShowcaseUI.Close()
	end,
	IsStationOpen = function(): boolean
		return ShopShowcaseUI.IsOpen()
	end,
	OnUploadPadTriggered = onUploadRequested,
})

Remotes.StateSync.OnClientEvent:Connect(function(state)
	applySnapshot(state)
end)

Remotes.WorkSessionChanged.OnClientEvent:Connect(function(payload)
	PCWorkController.ApplySession(payload)
end)

Remotes.TrendUpdated.OnClientEvent:Connect(function(trend)
	applyTrend(trend)
end)

Remotes.PlotUpdated.OnClientEvent:Connect(function(_plotPayload)
	WorldSignifierController.SyncPlotInteractions()
end)

Remotes.FeedbackEvent.OnClientEvent:Connect(function(payload)
	if typeof(payload) ~= "table" then
		return
	end
	if payload.Type == "Toast" and payload.Message then
		HUDController.ShowToast(tostring(payload.Message), payload.IsError == true)
	elseif payload.Type == "Repaired" then
		local byWorker = payload.ByWorker
		local isServer = payload.SlotType == "Server"
		local msg: string
		if typeof(byWorker) == "string" and #byWorker > 0 then
			msg = (if isServer then "Maintained by " else "Fixed by ") .. byWorker .. "!"
		else
			msg = if isServer then "Server Maintained!" else "VGA Repaired!"
		end
		WorldSignifierController.SpawnFloatingText(payload.SlotIndex or 1, msg, "#39FF88")
	elseif payload.Type == "SlopTick" and payload.Amount then
		local txt = WorldSignifierController.FormatGainText("+", payload.Amount, " Slop")
		WorldSignifierController.SpawnFloatingText(payload.SlotIndex or 1, txt, "#39FF88")
	elseif payload.Type == "ManualWork" and payload.Amount then
		local txt = WorldSignifierController.FormatGainText("+", payload.Amount, " Slop")
		WorldSignifierController.SpawnFloatingText(payload.SlotIndex or 1, txt, "#39FF88")
	elseif payload.Type == "WorkFull" then
		local now = os.clock()
		if (now - lastWorkFullToastTime) >= 1.5 then
			lastWorkFullToastTime = now
			HUDController.ShowToast("Storage FULL! Use your UPLOAD PAD!", true)
		end
	elseif payload.Type == "Upload" and payload.Amount then
		local txt = WorldSignifierController.FormatGainText("+", payload.Amount, " Cash")
		local pad = if payload.AtUploadPad then TownHubController.GetOwnedUploadPad() else nil
		if pad then
			WorldSignifierController.SpawnFloatingTextAtPart(pad, txt, "#FFD147")
		else
			WorldSignifierController.SpawnFloatingText(payload.SlotIndex or 1, txt, "#FFD147")
		end
		local mult = payload.Multiplier
		if typeof(mult) == "number" and mult > 1 then
			HUDController.ShowToast("Uploaded " .. txt .. " (" .. string.format("x%.1f", mult) .. ")!", false)
		else
			HUDController.ShowToast("Uploaded " .. txt .. "!", false)
		end
	elseif payload.Type == "Rebirth" then
		local r = payload.Rebirths or 1
		local m = payload.Multiplier or 1
		if payload.BuildingUpgraded and payload.BuildingName then
			HUDController.ShowToast(string.format("REBIRTH #%d! Money x%.1f • Upgrade: %s!", r, m, tostring(payload.BuildingName)), false)
		else
			HUDController.ShowToast(string.format("REBIRTH #%d! Money Multiplier: x%.1f!", r, m), false)
		end
	elseif payload.Type == "LLMUpgrade" then
		local lp = game:GetService("Players").LocalPlayer
		local modelName = tostring(payload.Name or "Upgraded")
		local msg = "LLM: " .. modelName .. "!"
		local spawned = false
		local plots = game:GetService("Workspace"):FindFirstChild("Plots")
		if plots and lp then
			for _, plot in ipairs(plots:GetChildren()) do
				if plot:IsA("Model") and plot:GetAttribute("OwnerUserId") == lp.UserId then
					local building = plot:FindFirstChild("Building")
					local desk = if building then building:FindFirstChild("OperatorDesk") else nil
					local anchor = if desk then desk:FindFirstChild("PromptAnchor") else nil
					if anchor and anchor:IsA("BasePart") then
						WorldSignifierController.SpawnFloatingTextAtPart(anchor, msg, "#FF4FD8")
						spawned = true
					end
					break
				end
			end
		end
		if not spawned then
			WorldSignifierController.SpawnFloatingText(1, msg, "#FF4FD8")
		end
	elseif payload.Type == "SkillUpgrade" then
		local lp = game:GetService("Players").LocalPlayer
		local skillName = tostring(payload.Name or "Skill")
		local lvl = tostring(payload.Level or 1)
		local msg = "SKILL: " .. skillName .. " Lv." .. lvl .. "!"
		local char = if lp then lp.Character else nil
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if hrp and hrp:IsA("BasePart") then
			WorldSignifierController.SpawnFloatingTextAtPart(hrp, msg, "#39FF88")
		else
			WorldSignifierController.SpawnFloatingText(1, msg, "#39FF88")
		end
	end
end)

-- Desktop convenience shortcuts: [B] Build, [R] Workers, [T] Rebirth, [K] Skills, [I] Inventory
UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed or WorkstationCameraController.IsActive() or ShopShowcaseUI.IsOpen() then
		return
	end
	if UserInputService.PreferredInput ~= Enum.PreferredInput.KeyboardAndMouse then
		return
	end
	if input.KeyCode == Enum.KeyCode.B then
		onBuildRequested()
	elseif input.KeyCode == Enum.KeyCode.R then
		onWorkersRequested()
	elseif input.KeyCode == Enum.KeyCode.T then
		onRebirthRequested()
	elseif input.KeyCode == Enum.KeyCode.K then
		onSkillsRequested()
	elseif input.KeyCode == Enum.KeyCode.I then
		onInventoryRequested()
	elseif input.KeyCode == Enum.KeyCode.M then
		onMissionsRequested()
	end
end)

task.spawn(function()
	for _ = 1, 8 do
		if latestState and latestState.Ready == true then
			return
		end
		local ok, initialState = pcall(function()
			return Remotes.RequestState:InvokeServer()
		end)
		if ok and typeof(initialState) == "table" and initialState.Ready == true then
			applySnapshot(initialState)
			return
		end
		task.wait(0.5)
	end
end)

task.spawn(function()
	for _ = 1, 6 do
		if latestTrend ~= nil then
			return
		end
		local ok, initialTrend = pcall(function()
			return Remotes.RequestTrend:InvokeServer()
		end)
		if ok and typeof(initialTrend) == "table" and initialTrend.TrendId ~= nil then
			applyTrend(initialTrend)
			return
		end
		task.wait(0.5)
	end
end)