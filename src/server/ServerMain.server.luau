--!strict
local Players = game:GetService("Players")

local Services = script.Parent:WaitForChild("Services")
local DataService = require(Services:WaitForChild("DataService"))
local PlotService = require(Services:WaitForChild("PlotService"))
local GridService = require(Services:WaitForChild("GridService"))
local TrendService = require(Services:WaitForChild("TrendService"))
local EconomyService = require(Services:WaitForChild("EconomyService"))

DataService.Init()
PlotService.Init()
TrendService.Init()
EconomyService.Init()

local function setupPlayer(player: Player)
	PlotService.AssignPlot(player)
	player.CharacterAdded:Connect(function(character: Model)
		PlotService.TeleportToPlotSpawn(player, character)
		EconomyService.ApplyPlayerSkillSpeed(player, character)
	end)
	if player.Character then
		PlotService.TeleportToPlotSpawn(player, player.Character)
		EconomyService.ApplyPlayerSkillSpeed(player, player.Character)
	end
	task.spawn(EconomyService.OnPlayerAdded, player)
end

Players.PlayerAdded:Connect(setupPlayer)
Players.PlayerRemoving:Connect(function(player: Player)
	EconomyService.OnPlayerRemoving(player)
end)

for _, player in Players:GetPlayers() do
	setupPlayer(player)
end

TrendService.Start()
EconomyService.Start()
DataService.StartAutosave()