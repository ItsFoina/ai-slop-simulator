--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemCatalog = require(ReplicatedStorage.Shared.ItemCatalog)
local GridConfig = require(ReplicatedStorage.Shared.GridConfig)

local GridService = {}

local function makePart(parent: Instance, name: string, size: Vector3, pos: Vector3, colorHex: string, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Position = pos
	part.Color = Color3.fromHex(colorHex)
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = true
	part.Parent = parent
	return part
end

function GridService.BuildItemModel(itemId: string): Model?
	local model = Instance.new("Model")
	model.Name = "Item_" .. itemId

	if itemId == "potato_pc" then
		makePart(model, "DeskTop", Vector3.new(4.2, 0.25, 2.4), Vector3.new(0, 1.8, 0), "#2B364C")
		makePart(model, "LegFL", Vector3.new(0.22, 1.68, 0.22), Vector3.new(-1.85, 0.84, 0.95), "#141923")
		makePart(model, "LegFR", Vector3.new(0.22, 1.68, 0.22), Vector3.new(1.85, 0.84, 0.95), "#141923")
		makePart(model, "LegBL", Vector3.new(0.22, 1.68, 0.22), Vector3.new(-1.85, 0.84, -0.95), "#141923")
		makePart(model, "LegBR", Vector3.new(0.22, 1.68, 0.22), Vector3.new(1.85, 0.84, -0.95), "#141923")
		makePart(model, "MonitorStand", Vector3.new(0.32, 0.45, 0.32), Vector3.new(0, 2.15, -0.45), "#141923")
		makePart(model, "MonitorFrame", Vector3.new(1.9, 1.35, 0.22), Vector3.new(0, 2.9, -0.45), "#1E2636")
		local screen = makePart(model, "MonitorScreen", Vector3.new(1.65, 1.1, 0.06), Vector3.new(0, 2.9, -0.33), "#39FF88", Enum.Material.Neon)
		screen.CanCollide = false
		makePart(model, "Tower", Vector3.new(0.7, 1.3, 1.4), Vector3.new(1.45, 2.575, -0.15), "#A9B4C7")
		local led = makePart(model, "PowerLED", Vector3.new(0.12, 0.12, 0.05), Vector3.new(1.45, 2.95, 0.56), "#FFD147", Enum.Material.Neon)
		led.CanCollide = false
		makePart(model, "Keyboard", Vector3.new(1.3, 0.08, 0.45), Vector3.new(0, 1.965, 0.45), "#394763")
	elseif itemId == "gamer_rig" then
		makePart(model, "DeskTop", Vector3.new(4.8, 0.28, 2.6), Vector3.new(0, 1.85, 0), "#141923")
		makePart(model, "LegL", Vector3.new(0.25, 1.71, 2.2), Vector3.new(-2.1, 0.855, 0), "#273145")
		makePart(model, "LegR", Vector3.new(0.25, 1.71, 2.2), Vector3.new(2.1, 0.855, 0), "#273145")
		makePart(model, "DeskRGB", Vector3.new(4.82, 0.1, 0.12), Vector3.new(0, 1.85, 1.28), "#38E8FF", Enum.Material.Neon).CanCollide = false
		makePart(model, "MonFrameL", Vector3.new(1.75, 1.2, 0.16), Vector3.new(-0.95, 2.85, -0.45), "#1E2636")
		makePart(model, "MonScreenL", Vector3.new(1.55, 1.0, 0.06), Vector3.new(-0.95, 2.85, -0.36), "#38E8FF", Enum.Material.Neon).CanCollide = false
		makePart(model, "MonFrameR", Vector3.new(1.75, 1.2, 0.16), Vector3.new(0.9, 2.85, -0.45), "#1E2636")
		makePart(model, "MonScreenR", Vector3.new(1.55, 1.0, 0.06), Vector3.new(0.9, 2.85, -0.36), "#38E8FF", Enum.Material.Neon).CanCollide = false
		makePart(model, "RGBTower", Vector3.new(0.8, 1.6, 1.6), Vector3.new(1.9, 2.79, 0.1), "#1E2636")
		makePart(model, "TowerStrip", Vector3.new(0.12, 1.4, 0.08), Vector3.new(1.9, 2.79, 0.92), "#FF4FD8", Enum.Material.Neon).CanCollide = false
	elseif itemId == "ai_server_rack" then
		makePart(model, "Base", Vector3.new(3.6, 0.3, 3.2), Vector3.new(0, 0.15, 0), "#273145")
		makePart(model, "Cabinet", Vector3.new(3.2, 5.2, 2.8), Vector3.new(0, 2.9, 0), "#141923")
		for row = 1, 5 do
			local y = 0.9 + (row * 0.85)
			local bladeColor = if row % 2 == 0 then "#FF4FD8" else "#38E8FF"
			makePart(model, "Blade_" .. row, Vector3.new(2.6, 0.25, 0.1), Vector3.new(0, y, 1.42), bladeColor, Enum.Material.Neon).CanCollide = false
		end
	elseif itemId == "cooling_fan" then
		makePart(model, "Pedestal", Vector3.new(2.4, 0.5, 2.4), Vector3.new(0, 0.25, 0), "#1E2636")
		makePart(model, "Housing", Vector3.new(2.2, 2.6, 1.4), Vector3.new(0, 1.8, 0), "#2B364C")
		local fanCore = makePart(model, "FanGlow", Vector3.new(1.6, 1.6, 1.48), Vector3.new(0, 1.85, 0), "#38E8FF", Enum.Material.Neon)
		fanCore.Shape = Enum.PartType.Cylinder
		fanCore.Orientation = Vector3.new(0, 90, 0)
		fanCore.CanCollide = false
	elseif itemId == "ssd_storage" then
		makePart(model, "Base", Vector3.new(3.0, 0.3, 2.6), Vector3.new(0, 0.15, 0), "#1E2636")
		makePart(model, "RackFrame", Vector3.new(2.6, 3.2, 2.2), Vector3.new(0, 1.9, 0), "#273145")
		for i = 1, 4 do
			makePart(model, "Drive_" .. i, Vector3.new(2.1, 0.35, 0.12), Vector3.new(0, 0.75 + i * 0.65, 1.12), "#39FF88", Enum.Material.Neon).CanCollide = false
		end
	elseif itemId == "liquid_cooler" then
		makePart(model, "Base", Vector3.new(3.0, 0.4, 3.0), Vector3.new(0, 0.2, 0), "#141923")
		makePart(model, "Radiator", Vector3.new(2.4, 4.0, 2.0), Vector3.new(0, 2.4, 0), "#1E2636")
		makePart(model, "TubeL", Vector3.new(0.45, 3.4, 0.45), Vector3.new(-0.7, 2.4, 1.05), "#38E8FF", Enum.Material.Neon).CanCollide = false
		makePart(model, "TubeR", Vector3.new(0.45, 3.4, 0.45), Vector3.new(0.7, 2.4, 1.05), "#FF4FD8", Enum.Material.Neon).CanCollide = false
	elseif itemId == "intern" or itemId == "prompt_engineer" or itemId == "ai_architect" then
		local accent = if itemId == "intern" then "#FFD147" elseif itemId == "prompt_engineer" then "#38E8FF" else "#FF4FD8"
		makePart(model, "ChairBase", Vector3.new(1.8, 0.3, 1.8), Vector3.new(0, 0.15, 0.2), "#141923")
		makePart(model, "Seat", Vector3.new(1.6, 0.25, 1.5), Vector3.new(0, 1.0, 0.2), "#273145")
		makePart(model, "Backrest", Vector3.new(1.5, 1.5, 0.25), Vector3.new(0, 1.85, -0.45), "#1E2636")
		makePart(model, "Torso", Vector3.new(1.4, 1.5, 0.8), Vector3.new(0, 1.9, 0.2), accent)
		makePart(model, "Head", Vector3.new(1.0, 1.0, 1.0), Vector3.new(0, 3.2, 0.2), "#F1C27D")
		if itemId == "ai_architect" then
			makePart(model, "Visor", Vector3.new(1.06, 0.35, 0.3), Vector3.new(0, 3.25, 0.6), "#FF4FD8", Enum.Material.Neon).CanCollide = false
			makePart(model, "HoloCube", Vector3.new(0.8, 0.8, 0.8), Vector3.new(0, 4.4, 0.8), "#39FF88", Enum.Material.Neon).CanCollide = false
		elseif itemId == "prompt_engineer" then
			makePart(model, "Headset", Vector3.new(1.18, 0.3, 0.35), Vector3.new(0, 3.3, 0.2), "#38E8FF", Enum.Material.Neon).CanCollide = false
			makePart(model, "Device", Vector3.new(1.5, 0.15, 1.0), Vector3.new(0, 1.7, 1.1), "#38E8FF", Enum.Material.Neon).CanCollide = false
		else
			makePart(model, "Laptop", Vector3.new(1.2, 0.12, 0.85), Vector3.new(0, 1.65, 1.05), "#A9B4C7")
		end
	else
		model:Destroy()
		return nil
	end

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

function GridService.RemoveItemOnSlot(plot: Model, slotIndex: number)
	local placedFolder = plot:FindFirstChild("PlacedModels")
	if not placedFolder then
		return
	end
	local model = placedFolder:FindFirstChild("SlotModel_" .. tostring(slotIndex))
	if model then
		model:Destroy()
	end
end

function GridService.SpawnItemOnSlot(plot: Model, slotIndex: number, itemId: string): Model?
	local placedFolder = plot:FindFirstChild("PlacedModels")
	local gridSlots = plot:FindFirstChild("GridSlots")
	if not placedFolder or not gridSlots then
		return nil
	end

	local slotPart = gridSlots:FindFirstChild("Slot_" .. tostring(slotIndex))
	if not slotPart or not slotPart:IsA("BasePart") then
		return nil
	end

	local modelName = "SlotModel_" .. tostring(slotIndex)
	local existing = placedFolder:FindFirstChild(modelName)
	if existing then
		existing:Destroy()
	end

	local model = GridService.BuildItemModel(itemId)
	if not model then
		return nil
	end

	model.Name = modelName
	model:SetAttribute("SlotIndex", slotIndex)
	model:SetAttribute("ItemId", itemId)

	local slotTopY = slotPart.Position.Y + (slotPart.Size.Y * 0.5)
	model:PivotTo(CFrame.new(slotPart.Position.X, slotTopY, slotPart.Position.Z) * slotPart.CFrame.Rotation)
	model.Parent = placedFolder
	return model
end

function GridService.ClearPlotModels(plot: Model)
	local placedFolder = plot:FindFirstChild("PlacedModels")
	if not placedFolder then
		return
	end
	for _, child in placedFolder:GetChildren() do
		child:Destroy()
	end
end

function GridService.ComputeProduction(gridSlots: { [number]: string }): (number, number)
	local totalSlopPerSec, maxSlop = GridConfig.ComputeProduction(gridSlots)
	return totalSlopPerSec, maxSlop
end

return GridService