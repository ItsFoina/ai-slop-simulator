--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local RebirthConfig = require(Shared:WaitForChild("RebirthConfig"))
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

local function getWorkstationTemplate(): Model?
	local templates = ServerStorage:FindFirstChild("Templates")
	local template = if templates then templates:FindFirstChild("WorkstationBuilding") else nil
	if template and template:IsA("Model") then
		return template
	end
	return nil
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

	local buildingResult: Model? = nil
	local existingBuilding = plot:FindFirstChild("Building")
	if occupied then
		if existingBuilding and existingBuilding:IsA("Model") then
			buildingResult = existingBuilding
		elseif existingBuilding then
			existingBuilding:Destroy()
		end
		if not buildingResult and floor and floor:IsA("BasePart") then
			local building = getBuildingTemplate():Clone()
			building.Name = "Building"
			if building.PrimaryPart then
				building.WorldPivot = building.PrimaryPart.CFrame
			end
			building:PivotTo(floor.CFrame)
			building.Parent = plot
			buildingResult = building
		end
	else
		if existingBuilding then
			existingBuilding:Destroy()
		end
	end

	local existingWorkstation = plot:FindFirstChild("Workstation")
	if occupied then
		if existingWorkstation and not existingWorkstation:IsA("Model") then
			existingWorkstation:Destroy()
			existingWorkstation = nil
		end
		if not existingWorkstation and floor and floor:IsA("BasePart") then
			local wsTemplate = getWorkstationTemplate()
			if wsTemplate then
				local ws = wsTemplate:Clone()
				ws.Name = "Workstation"
				if ws.PrimaryPart then
					ws.WorldPivot = ws.PrimaryPart.CFrame
				end
				ws:PivotTo(floor.CFrame * CFrame.new(33, 0, 4))
				ws.Parent = plot
			end
		end
	else
		if existingWorkstation then
			existingWorkstation:Destroy()
		end
	end

	return buildingResult
end

local function addDecorPart(
	folder: Folder,
	floorCF: CFrame,
	name: string,
	relPos: Vector3,
	size: Vector3,
	colorHex: string,
	material: Enum.Material
)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = floorCF * CFrame.new(relPos.X, relPos.Y, relPos.Z)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Material = material
	p.Color = Color3.fromHex(colorHex)
	p.Parent = folder
end

local function applyBuildingTierVisuals(plot: Model, rebirths: number)
	local cleanRebirths = math.max(0, math.floor(rebirths))
	plot:SetAttribute("OwnerRebirths", cleanRebirths)

	local building = plot:FindFirstChild("Building")
	if not building or not building:IsA("Model") then
		return
	end

	local tier = RebirthConfig.GetBuildingTier(cleanRebirths)
	local floor = plot:FindFirstChild("Floor")
	if floor and floor:IsA("BasePart") then
		floor.Color = Color3.fromHex(tier.FloorHex)
	end

	local backWall = building:FindFirstChild("BackWall")
	if backWall and backWall:IsA("BasePart") then
		backWall.Color = Color3.fromHex(tier.WallHex)
		local headerSign = backWall:FindFirstChild("HeaderSign")
		local hFrame = if headerSign then headerSign:FindFirstChild("Frame") else nil
		if hFrame then
			local hStroke = hFrame:FindFirstChildOfClass("UIStroke")
			if hStroke then
				hStroke.Color = Color3.fromHex(tier.AccentHex)
			end
			local hLbl = hFrame:FindFirstChildOfClass("TextLabel")
			if hLbl then
				hLbl.Text = tier.HeaderText
				hLbl.TextColor3 = Color3.fromHex(tier.AccentHex)
			end
		end
	end

	local accentStrip = building:FindFirstChild("NeonAccentStrip")
	if accentStrip and accentStrip:IsA("BasePart") then
		accentStrip.Color = Color3.fromHex(tier.AccentHex)
	end
	for _, glassName in { "LeftGlassWall", "RightGlassWall", "RightGlassWallFront" } do
		local gWall = building:FindFirstChild(glassName)
		if gWall and gWall:IsA("BasePart") then
			gWall.Color = Color3.fromHex(tier.GlassHex)
		end
	end
	local rooftopBorder = building:FindFirstChild("RooftopNeonBorder")
	if rooftopBorder and rooftopBorder:IsA("BasePart") then
		rooftopBorder.Color = Color3.fromHex(tier.AccentHex)
	end

	local workstation = plot:FindFirstChild("Workstation")
	if workstation then
		local wsAccent = workstation:FindFirstChild("RoofAccentStrip")
		if wsAccent and wsAccent:IsA("BasePart") then
			wsAccent.Color = Color3.fromHex(tier.AccentHex)
		end
		local wsGlass = workstation:FindFirstChild("LeftGlassWall")
		if wsGlass and wsGlass:IsA("BasePart") then
			wsGlass.Color = Color3.fromHex(tier.GlassHex)
		end
	end

	local oldDecor = building:FindFirstChild("UpgradeDecor")
	if oldDecor then
		oldDecor:Destroy()
	end
	if tier.ExtraDecor <= 0 or not floor or not floor:IsA("BasePart") then
		return
	end

	local decorFolder = Instance.new("Folder")
	decorFolder.Name = "UpgradeDecor"
	decorFolder.Parent = building
	local cf = floor.CFrame

	if tier.ExtraDecor >= 1 then
		for i, cornerPos in {
			Vector3.new(-21.4, 7.5, -21.4),
			Vector3.new(21.4, 7.5, -21.4),
			Vector3.new(-21.4, 7.5, 21.4),
			Vector3.new(21.4, 7.5, 21.4),
		} do
			addDecorPart(decorFolder, cf, "CornerPillar_" .. tostring(i), cornerPos, Vector3.new(1.0, 14.5, 1.0), tier.AccentHex, Enum.Material.Neon)
		end
		addDecorPart(decorFolder, cf, "EntranceArchTop", Vector3.new(0, 11.2, 21.6), Vector3.new(14.2, 0.9, 1.0), tier.AccentHex, Enum.Material.Neon)
		addDecorPart(decorFolder, cf, "EntranceArchLeft", Vector3.new(-6.6, 5.6, 21.6), Vector3.new(0.9, 11.2, 1.0), tier.AccentHex, Enum.Material.Neon)
		addDecorPart(decorFolder, cf, "EntranceArchRight", Vector3.new(6.6, 5.6, 21.6), Vector3.new(0.9, 11.2, 1.0), tier.AccentHex, Enum.Material.Neon)
	end

	if tier.ExtraDecor >= 2 then
		addDecorPart(decorFolder, cf, "LeftWallCrown", Vector3.new(-22, 6.75, 0), Vector3.new(0.95, 0.45, 44.2), tier.AccentHex, Enum.Material.Neon)
		addDecorPart(decorFolder, cf, "RightWallCrown", Vector3.new(22, 6.75, 0), Vector3.new(0.95, 0.45, 44.2), tier.AccentHex, Enum.Material.Neon)
		addDecorPart(decorFolder, cf, "RoofPylonLeft", Vector3.new(-17, 20.5, -21.5), Vector3.new(1.4, 5.5, 1.4), tier.AccentHex, Enum.Material.Neon)
		addDecorPart(decorFolder, cf, "RoofPylonRight", Vector3.new(17, 20.5, -21.5), Vector3.new(1.4, 5.5, 1.4), tier.AccentHex, Enum.Material.Neon)
	end

	if tier.ExtraDecor >= 3 then
		addDecorPart(decorFolder, cf, "CyberSpire", Vector3.new(0, 25.0, -21.5), Vector3.new(1.6, 6.5, 1.6), tier.AccentHex, Enum.Material.Neon)
		addDecorPart(decorFolder, cf, "CyberHaloBar", Vector3.new(0, 22.8, -21.5), Vector3.new(36.5, 0.45, 0.45), tier.AccentHex, Enum.Material.Neon)
	end

	if tier.ExtraDecor >= 4 then
		addDecorPart(decorFolder, cf, "QuantumCrestLeft", Vector3.new(-19.5, 18.2, -21.5), Vector3.new(3.6, 3.6, 0.6), "#FFD147", Enum.Material.Neon)
		addDecorPart(decorFolder, cf, "QuantumCrestRight", Vector3.new(19.5, 18.2, -21.5), Vector3.new(3.6, 3.6, 0.6), "#FFD147", Enum.Material.Neon)
	end
end

function PlotService.ApplyBuildingTier(plot: Model, rebirths: number)
	applyBuildingTierVisuals(plot, rebirths)
end

local function applyPlotSign(plot: Model, ownerUserId: number, ownerName: string, cash: number, isLoading: boolean, rebirthsOpt: number?)
	local flooredCash = math.max(0, math.floor(cash))
	local rebirths = if rebirthsOpt ~= nil
		then math.max(0, math.floor(rebirthsOpt))
		else math.max(0, math.floor(tonumber(plot:GetAttribute("OwnerRebirths")) or 0))
	if ownerUserId == 0 then
		rebirths = 0
	end

	plot:SetAttribute("OwnerUserId", ownerUserId)
	plot:SetAttribute("OwnerName", ownerName)
	plot:SetAttribute("OwnerCash", flooredCash)
	plot:SetAttribute("OwnerRebirths", rebirths)

	local isClaimed = ownerUserId ~= 0
	local tier = RebirthConfig.GetBuildingTier(rebirths)
	local accentColor = Color3.fromHex(if isClaimed then (if rebirths >= 5 then tier.AccentHex else "#FFD147") else "#38E8FF")
	local building = setPlotOccupiedVisuals(plot, isClaimed)

	if isClaimed and building then
		applyBuildingTierVisuals(plot, rebirths)

		local neonBorder = building:FindFirstChild("RooftopNeonBorder")
		if neonBorder and neonBorder:IsA("BasePart") and rebirths < 5 then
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
					ownerLbl.Text = if rebirths > 0 then ("@" .. ownerName .. " • R" .. tostring(rebirths)) else ("@" .. ownerName)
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
		OwnerRebirths = rebirths,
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
	local roaming = plot:FindFirstChild("RoamingStaff")
	if roaming then
		roaming:Destroy()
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
			local roaming = child:FindFirstChild("RoamingStaff")
			if roaming then
				roaming:Destroy()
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
				local m = GridService.SpawnItemOnSlot(plot, tonumber(arg2) or 11, tostring(arg3 or "mini_server"))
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
							HasWorkstation = child:FindFirstChild("Workstation") ~= nil,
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

function PlotService.GetPlayerPlotByUserId(userId: number): Model?
	return plotsByUserId[userId]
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

function PlotService.TeleportPlayerToBase(player: Player): (boolean, string?)
	local plot = plotsByUserId[player.UserId]
	local spawnPart: BasePart? = if plot then plot:FindFirstChild("PlotSpawn") :: BasePart? else nil
	if not plot or not (spawnPart and spawnPart:IsA("BasePart")) then
		return false, "Office not ready"
	end

	local character = player.Character
	local hrp = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not character or not hrp or not hrp:IsA("BasePart") then
		return false, "Character unavailable"
	end

	local targetPos = spawnPart.Position + Vector3.new(0, 3.2, 0)
	local lookSlot: BasePart? = PlotService.GetSlotPart(plot, 13) or PlotService.GetSlotPart(plot, 1)
	local lookTarget = if lookSlot
		then Vector3.new(lookSlot.Position.X, targetPos.Y, lookSlot.Position.Z)
		else targetPos + spawnPart.CFrame.LookVector * 12

	hrp.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(CFrame.lookAt(targetPos, lookTarget))
	return true, nil
end

function PlotService.TeleportPlayerToLobby(player: Player): (boolean, string?)
	local character = player.Character
	local hrp = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not character or not hrp or not hrp:IsA("BasePart") then
		return false, "Character unavailable"
	end

	local anchorPos = Vector3.new(0, 0.5, 10)
	local spawnLoc = Workspace:FindFirstChildOfClass("SpawnLocation")
	if spawnLoc and spawnLoc:IsA("BasePart") then
		anchorPos = spawnLoc.Position
	else
		local wb = Workspace:FindFirstChild("WorldBlockout")
		local hub = if wb then wb:FindFirstChild("CentralHub") else nil
		local centerPad = if hub then hub:FindFirstChild("HubCenterPad") else nil
		if centerPad and centerPad:IsA("BasePart") then
			anchorPos = centerPad.Position
		end
	end

	local targetPos = anchorPos + Vector3.new(0, 3.5, 0)
	hrp.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(CFrame.lookAt(targetPos, Vector3.new(0, targetPos.Y, -24)))
	return true, nil
end

function PlotService.AssignPlot(player: Player): Model?
	return assignByIdentity(player.UserId, player.Name)
end

function PlotService.UpdatePlotStats(player: Player, cash: number, rebirths: number)
	local plot = plotsByUserId[player.UserId]
	if not plot then
		return
	end
	applyPlotSign(plot, player.UserId, player.Name, cash, false, rebirths)
end

function PlotService.UpdatePlotCash(player: Player, cash: number)
	local plot = plotsByUserId[player.UserId]
	if not plot then
		return
	end
	local currentRebirths = tonumber(plot:GetAttribute("OwnerRebirths")) or 0
	applyPlotSign(plot, player.UserId, player.Name, cash, false, currentRebirths)
end

function PlotService.ReleasePlot(player: Player)
	releaseByUserId(player.UserId)
end

return PlotService