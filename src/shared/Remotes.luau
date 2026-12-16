--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local remotesFolder = if RunService:IsServer()
	then ReplicatedStorage:FindFirstChild("Remotes") :: Folder
	else ReplicatedStorage:WaitForChild("Remotes") :: Folder

local function getRemote(name: string): Instance
	if RunService:IsServer() then
		local found = remotesFolder:FindFirstChild(name)
		assert(found, "Missing remote in ReplicatedStorage.Remotes: " .. name)
		return found
	end
	return remotesFolder:WaitForChild(name)
end

local Remotes = {
	RequestStarterPlace = getRemote("RequestStarterPlace") :: RemoteFunction,
	RequestUpload = getRemote("RequestUpload") :: RemoteFunction,
	RequestBuyItem = getRemote("RequestBuyItem") :: RemoteFunction,
	RequestBuyPCPart = getRemote("RequestBuyPCPart") :: RemoteFunction,
	RequestBuyPotion = getRemote("RequestBuyPotion") :: RemoteFunction,
	RequestUsePotion = getRemote("RequestUsePotion") :: RemoteFunction,
	RequestWorkbenchInstall = getRemote("RequestWorkbenchInstall") :: RemoteFunction,
	RequestWorkbenchRemove = getRemote("RequestWorkbenchRemove") :: RemoteFunction,
	RequestWorkbenchFinish = getRemote("RequestWorkbenchFinish") :: RemoteFunction,
	RequestWorkbenchLoadPC = getRemote("RequestWorkbenchLoadPC") :: RemoteFunction,
	RequestPlaceItem = getRemote("RequestPlaceItem") :: RemoteFunction,
	RequestMoveItem = getRemote("RequestMoveItem") :: RemoteFunction,
	RequestStoreItem = getRemote("RequestStoreItem") :: RemoteFunction,
	RequestAssignWorker = getRemote("RequestAssignWorker") :: RemoteFunction,
	RequestUnassignWorker = getRemote("RequestUnassignWorker") :: RemoteFunction,
	RequestHireWorker = getRemote("RequestHireWorker") :: RemoteFunction,
	RequestFireWorker = getRemote("RequestFireWorker") :: RemoteFunction,
	RequestRebirth = getRemote("RequestRebirth") :: RemoteFunction,
	RequestSetOverclock = getRemote("RequestSetOverclock") :: RemoteFunction,
	RequestRepairSlot = getRemote("RequestRepairSlot") :: RemoteFunction,
	RequestUpgradeLLM = getRemote("RequestUpgradeLLM") :: RemoteFunction,
	RequestUpgradeSkill = getRemote("RequestUpgradeSkill") :: RemoteFunction,
	RequestTeleport = getRemote("RequestTeleport") :: RemoteFunction,
	RequestClaimDailyLogin = getRemote("RequestClaimDailyLogin") :: RemoteFunction,
	RequestClaimDailyQuest = getRemote("RequestClaimDailyQuest") :: RemoteFunction,
	RequestClaimAchievement = getRemote("RequestClaimAchievement") :: RemoteFunction,
	RequestState = getRemote("RequestState") :: RemoteFunction,
	RequestTrend = getRemote("RequestTrend") :: RemoteFunction,
	RequestPCClick = getRemote("RequestPCClick") :: RemoteEvent,
	RequestExitPC = getRemote("RequestExitPC") :: RemoteEvent,
	WorkSessionChanged = getRemote("WorkSessionChanged") :: RemoteEvent,
	StateSync = getRemote("StateSync") :: RemoteEvent,
	FeedbackEvent = getRemote("FeedbackEvent") :: RemoteEvent,
	TrendUpdated = getRemote("TrendUpdated") :: RemoteEvent,
	PlotUpdated = getRemote("PlotUpdated") :: RemoteEvent,
	CompleteShopOnboarding = getRemote("CompleteShopOnboarding") :: RemoteEvent,
}

return Remotes