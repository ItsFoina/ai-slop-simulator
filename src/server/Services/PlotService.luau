--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local EMPTY_FLOOR_COLOR = Color3.fromHex("#111418")
local OCCUPIED_FLOOR_COLOR = Color3.fromHex("#1E2636")

local PlotService = {}

local plotsByUserId: { [number]: Model } = {}

local function getPlotsFolder(): Folder
	local folder = Workspace:FindFirstChild("Plots")
	assert(folder and folder:IsA("Folder"), "Workspace.Plots folder not found")
	return folder
end

local function getBuildingTemplate(): Model
	local templates = ServerStorage:WaitForChild("Templates")
	local template = templates:WaitForChild("OfficeBuilding")
	assert(template and template:IsA("Model"), "Missing ServerStorage.Templates.OfficeBuilding")
	return template
end

local function setPlotOccupiedVisuals(plot: Model, occupied: boolean): Model?
	local floor = plot:FindFirstChild("Floor")
	if floor and floor:IsA("BasePart") then
		floor.Color = if occupied then OCCUPIED_FLOOR_COLOR else EMPTY_FLOOR_COLOR
	end

	local gridSlots = plot:FindFirstChild("GridSlots")
	if gridSlots then
		for _, slot in gridSlots:GetChildren() do
			if slot:IsA("BasePart") then
				slot.Transparency = if occupied then 0 else 1
				slot.CanCollide = occupied
				slot.CanQuery = occupied
				local outline = slot:FindFirstChild("TileOutline")
				if outline and outline:IsA("SelectionBox") then
					outline.Visible = occupied
				end
				local slotTag = slot:FindFirstChild("SlotTag")
				if slotTag and slotTag:IsA("SurfaceGui") then
					slotTag.Enabled = occupied
				end
				if not occupied then
					local detector = slot:FindFirstChildOfClass("ClickDetector")
					if detector then
						detector.MaxActivationDistance = 0
					end
				end
			end
		end
	end

	local existingBuilding = plot:FindFirstChild("Building")
	if occupied then
		if existingBuilding and existingBuilding:IsA("Model") then
			return existingBuilding
		elseif existingBuilding then
			existingBuilding:Destroy()
		end
		if floor and floor:IsA("BasePart") then
			local building = getBuildingTemplate():Clone()
			building.Name = "Building"
			if building.PrimaryPart then
				building.WorldPivot = building.PrimaryPart.CFrame
			end
			building:PivotTo(floor.CFrame)
			building.Parent = plot
			return building
		end
		return nil
	else
		if existingBuilding then
			existingBuilding:Destroy()
		end
		return nil
	end
end

local function applyPlotSign(plot: Model, ownerUserId: number, ownerName: string, cash: number, isLoading: boolean)
	local flooredCash = math.max(0, math.floor(cash))
	plot:SetAttribute("OwnerUserId", ownerUserId)
	plot:SetAttribute("OwnerName", ownerName)
	plot:SetAttribute("OwnerCash", flooredCash)

	local isClaimed = ownerUserId ~= 0
	local accentColor = Color3.fromHex(if isClaimed then "#FFD147" else "#38E8FF")
	local building = setPlotOccupiedVisuals(plot, isClaimed)

	if isClaimed and building then
		local neonBorder = building:FindFirstChild("RooftopNeonBorder")
		if neonBorder and neonBorder:IsA("BasePart") then
			neonBorder.Color = accentColor
		end

		local rooftopSign = building:FindFirstChild("RooftopSign")
		if rooftopSign then
			local sg = rooftopSign:FindFirstChild("SignDisplay")
			local root = if sg then sg:FindFirstChild("Root") else nil
			if root then
				local stroke = root:FindFirstChild("BorderStroke")
				if stroke and stroke:IsA("UIStroke") then
					stroke.Color = accentColor
				end
				local ownerLbl = root:FindFirstChild("OwnerLabel")
				if ownerLbl and ownerLbl:IsA("TextLabel") then
					ownerLbl.Text = "@" .. ownerName
				end
				local cashLbl = root:FindFirstChild("CashLabel")
				if cashLbl and cashLbl:IsA("TextLabel") then
					if isLoading then
						cashLbl.Text = "Setting up office..."
						cashLbl.TextColor3 = Color3.fromHex("#A9B4C7")
					else
						cashLbl.Text = ItemCatalog.FormatNumber(flooredCash) .. " Cash"
						cashLbl.TextColor3 = Color3.fromHex("#FFD147")
					end
				end
			end
		end
	end

	Remotes.PlotUpdated:FireAllClients({
		PlotName = plot.Name,
		PlotIndex = plot:GetAttribute("PlotIndex") or 0,
		OwnerUserId = ownerUserId,
		OwnerName = ownerName,
		OwnerCash = flooredCash,
		IsLoading = isLoading,
	})
end

local function assignByIdentity(userId: number, playerName: string): Model?
	if plotsByUserId[userId] then
		return plotsByUserId[userId]
	end

	local plots = getPlotsFolder()
	local candidates = plots:GetChildren()
	table.sort(candidates, function(a, b)
		local idxA = a:GetAttribute("PlotIndex")
		local idxB = b:GetAttribute("PlotIndex")
		if typeof(idxA) == "number" and typeof(idxB) == "number" and idxA ~= idxB then
			return idxA < idxB
		end
		return a.Name < b.Name
	end)

	for _, candidate in candidates do
		if candidate:IsA("Model") then
			local owner = candidate:GetAttribute("OwnerUserId")
			if owner == nil or owner == 0 then
				plotsByUserId[userId] = candidate
				applyPlotSign(candidate, userId, playerName, 0, true)
				return candidate
			end
		end
	end

	return nil
end

local function releaseByUserId(userId: number)
	local plot = plotsByUserId[userId]
	plotsByUserId[userId] = nil
	if not plot then
		return
	end
	local placed = plot:FindFirstChild("PlacedModels")
	if placed then
		for _, child in placed:GetChildren() do
			child:Destroy()
		end
	end
	applyPlotSign(plot, 0, "", 0, false)
end

function PlotService.Init()
	local plots = getPlotsFolder()
	for _, child in plots:GetChildren() do
		if child:IsA("Model") then
			local placed = child:FindFirstChild("PlacedModels")
			if placed then
				for _, m in placed:GetChildren() do
					m:Destroy()
				end
			end
			applyPlotSign(child, 0, "", 0, false)
		end
	end

	if RunService:IsStudio() then
		local existing = ServerScriptService:FindFirstChild("TestPlotLifecycle")
		if existing then
			existing:Destroy()
		end
		local testFn = Instance.new("BindableFunction")
		testFn.Name = "TestPlotLifecycle"
		testFn.OnInvoke = function(action: any, arg1: any, arg2: any, arg3: any)
			if action == "claim" and typeof(arg1) == "number" then
				local plot = assignByIdentity(arg1, tostring(arg2 or ("Test_" .. tostring(arg1))))
				if plot then
					return {
						PlotName = plot.Name,
						PlotIndex = plot:GetAttribute("PlotIndex"),
						OwnerUserId = plot:GetAttribute("OwnerUserId"),
					}
				end
				return nil
			elseif action == "updateCash" and typeof(arg1) == "number" then
				local plot = plotsByUserId[arg1]
				if not plot then
					return false
				end
				local ownerName = tostring(plot:GetAttribute("OwnerName") or ("Test_" .. tostring(arg1)))
				applyPlotSign(plot, arg1, ownerName, tonumber(arg2) or 0, false)
				return true
			elseif action == "spawnDummy" and typeof(arg1) == "number" then
				local plot = plotsByUserId[arg1]
				if not plot then
					return false
				end
				local GridService = require(script.Parent:WaitForChild("GridService"))
				local m = GridService.SpawnItemOnSlot(plot, tonumber(arg2) or 1, tostring(arg3 or "potato_pc"))
				return m ~= nil
			elseif action == "release" and typeof(arg1) == "number" then
				releaseByUserId(arg1)
				return true
			elseif action == "summary" then
				local out = {}
				for _, child in getPlotsFolder():GetChildren() do
					if child:IsA("Model") then
						local placedFolder = child:FindFirstChild("PlacedModels")
						local floorPart = child:FindFirstChild("Floor")
						table.insert(out, {
							PlotName = child.Name,
							PlotIndex = child:GetAttribute("PlotIndex"),
							OwnerUserId = child:GetAttribute("OwnerUserId"),
							OwnerName = child:GetAttribute("OwnerName"),
							OwnerCash = child:GetAttribute("OwnerCash"),
							PlacedCount = if placedFolder then #placedFolder:GetChildren() else 0,
							HasBuilding = child:FindFirstChild("Building") ~= nil,
							FloorHex = if floorPart and floorPart:IsA("BasePart") then floorPart.Color:ToHex() else "",
						})
					end
				end
				return out
			end
			return nil
		end
		testFn.Parent = ServerScriptService
	end
end

function PlotService.GetPlayerPlot(player: Player): Model?
	return plotsByUserId[player.UserId]
end

function PlotService.GetSlotPart(plot: Model, slotIndex: number): BasePart?
	local gridSlots = plot:FindFirstChild("GridSlots")
	if not gridSlots then
		return nil
	end
	local slot = gridSlots:FindFirstChild("Slot_" .. tostring(slotIndex))
	if slot and slot:IsA("BasePart") then
		return slot
	end
	return nil
end

function PlotService.TeleportToPlotSpawn(player: Player, character: Model)
	local plot = plotsByUserId[player.UserId]
	local spawnPart: BasePart? = if plot then plot:FindFirstChild("PlotSpawn") :: BasePart? else nil
	local lookSlot: BasePart? = if plot
		then (PlotService.GetSlotPart(plot, 13) or PlotService.GetSlotPart(plot, 1))
		else nil
	local fallbackSpawn = Workspace:FindFirstChildOfClass("SpawnLocation")

	if not (spawnPart and spawnPart:IsA("BasePart")) and not fallbackSpawn then
		return
	end

	task.defer(function()
		if not character.Parent then
			return
		end
		local hrp = character:WaitForChild("HumanoidRootPart", 5)
		if hrp and hrp:IsA("BasePart") then
			if spawnPart and spawnPart:IsA("BasePart") then
				local targetPos = spawnPart.Position + Vector3.new(0, 3, 0)
				local lookTarget = if lookSlot
					then Vector3.new(lookSlot.Position.X, targetPos.Y, lookSlot.Position.Z)
					else targetPos + spawnPart.CFrame.LookVector * 12
				character:PivotTo(CFrame.lookAt(targetPos, lookTarget))
			elseif fallbackSpawn then
				local targetPos = fallbackSpawn.Position + Vector3.new(0, 3, 0)
				character:PivotTo(CFrame.lookAt(targetPos, Vector3.new(0, targetPos.Y, -12)))
			end
		end
	end)
end

function PlotService.AssignPlot(player: Player): Model?
	return assignByIdentity(player.UserId, player.Name)
end

function PlotService.UpdatePlotCash(player: Player, cash: number)
	local plot = plotsByUserId[player.UserId]
	if not plot then
		return
	end
	applyPlotSign(plot, player.UserId, player.Name, cash, false)
end

function PlotService.ReleasePlot(player: Player)
	releaseByUserId(player.UserId)
end

return PlotService