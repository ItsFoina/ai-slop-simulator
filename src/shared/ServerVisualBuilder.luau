--!strict
local ItemCatalog = require(script.Parent:WaitForChild("ItemCatalog"))

local ServerVisualBuilder = {}

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	pos: Vector3,
	colorHex: string,
	material: Enum.Material?,
	canCollide: boolean?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Position = pos
	part.Color = Color3.fromHex(colorHex)
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = if canCollide ~= nil then canCollide else (material ~= Enum.Material.Neon)
	part.Parent = parent
	return part
end

local function addPromptAnchor(parent: Instance, pos: Vector3)
	local anchor = makePart(parent, "PromptAnchor", Vector3.new(0.5, 0.5, 0.5), pos, "#FFFFFF", Enum.Material.SmoothPlastic, false)
	anchor.Transparency = 1
	anchor.CanQuery = false
end

function ServerVisualBuilder.BuildServerModel(def: ItemCatalog.ItemDefinition): Model
	local model = Instance.new("Model")
	model.Name = "Item_" .. def.Id

	local order = def.Order or 1
	local primaryHex = def.AccentHex
	local secondaryHex = def.SecondaryHex or "#38E8FF"

	if order <= 1 then
		makePart(model, "Base", Vector3.new(3.0, 0.3, 2.6), Vector3.new(0, 0.15, 0), "#1E2636")
		makePart(model, "Chassis", Vector3.new(2.6, 3.2, 2.2), Vector3.new(0, 1.9, 0), "#141923")
		for row = 1, 4 do
			makePart(model, "Blade_" .. row, Vector3.new(2.1, 0.24, 0.12), Vector3.new(0, 0.75 + row * 0.62, 1.12), primaryHex, Enum.Material.Neon)
		end
		addPromptAnchor(model, Vector3.new(0, 2.4, 1.35))
	elseif order == 2 then
		makePart(model, "Base", Vector3.new(3.8, 0.35, 3.0), Vector3.new(0, 0.175, 0), "#273145")
		makePart(model, "TowerL", Vector3.new(1.4, 4.1, 2.4), Vector3.new(-0.95, 2.4, 0), "#141923")
		makePart(model, "TowerR", Vector3.new(1.4, 4.1, 2.4), Vector3.new(0.95, 2.4, 0), "#141923")
		for row = 1, 5 do
			local c = if row % 2 == 0 then secondaryHex else primaryHex
			makePart(model, "BayL_" .. row, Vector3.new(1.0, 0.22, 0.1), Vector3.new(-0.95, 0.9 + row * 0.65, 1.22), c, Enum.Material.Neon)
			makePart(model, "BayR_" .. row, Vector3.new(1.0, 0.22, 0.1), Vector3.new(0.95, 0.9 + row * 0.65, 1.22), c, Enum.Material.Neon)
		end
		addPromptAnchor(model, Vector3.new(0, 2.7, 1.45))
	elseif order <= 6 then
		-- Tall single/dual compute monoliths (T3..T6)
		local h = 5.1 + (order - 3) * 0.35
		makePart(model, "Base", Vector3.new(4.0, 0.4, 3.4), Vector3.new(0, 0.2, 0), "#141923")
		makePart(model, "Cabinet", Vector3.new(3.4, h, 2.8), Vector3.new(0, 0.4 + h * 0.5, 0), "#1E2636")
		local bladeCount = if order >= 5 then 6 else 5
		for row = 1, bladeCount do
			local c = if row % 2 == 0 then primaryHex else secondaryHex
			local y = 0.9 + (row - 1) * ((h - 1.1) / math.max(1, bladeCount - 1))
			makePart(model, "Blade_" .. row, Vector3.new(2.8, 0.28, 0.12), Vector3.new(0, y, 1.42), c, Enum.Material.Neon)
		end
		if order >= 4 then
			makePart(model, "SideFinL", Vector3.new(0.14, h - 0.6, 0.3), Vector3.new(-1.74, 0.4 + h * 0.5, 0.8), primaryHex, Enum.Material.Neon)
			makePart(model, "SideFinR", Vector3.new(0.14, h - 0.6, 0.3), Vector3.new(1.74, 0.4 + h * 0.5, 0.8), primaryHex, Enum.Material.Neon)
		end
		makePart(model, "CrownCore", Vector3.new(1.2, 1.0, 1.2), Vector3.new(0, 0.95 + h, 0), secondaryHex, Enum.Material.Neon)
		addPromptAnchor(model, Vector3.new(0, 3.2, 1.65))
	elseif order <= 9 then
		-- Tri-core reactor mainframe (T7..T9)
		makePart(model, "Base", Vector3.new(4.0, 0.45, 3.4), Vector3.new(0, 0.225, 0), "#0F172A")
		makePart(model, "ColL", Vector3.new(1.1, 6.0, 2.4), Vector3.new(-1.15, 3.45, 0), "#1E2636")
		makePart(model, "ColR", Vector3.new(1.1, 6.0, 2.4), Vector3.new(1.15, 3.45, 0), "#1E2636")
		makePart(model, "TopBridge", Vector3.new(3.6, 0.6, 2.5), Vector3.new(0, 6.65, 0), "#141923")
		makePart(model, "ReactorCore", Vector3.new(0.95, 4.6, 0.95), Vector3.new(0, 3.45, 0), primaryHex, Enum.Material.Neon)
		for row = 1, 5 do
			local c = if row % 2 == 0 then secondaryHex else primaryHex
			makePart(model, "RibL_" .. row, Vector3.new(0.8, 0.22, 0.12), Vector3.new(-1.15, 1.2 + row * 0.9, 1.22), c, Enum.Material.Neon)
			makePart(model, "RibR_" .. row, Vector3.new(0.8, 0.22, 0.12), Vector3.new(1.15, 1.2 + row * 0.9, 1.22), c, Enum.Material.Neon)
		end
		addPromptAnchor(model, Vector3.new(0, 3.3, 1.65))
	elseif order <= 12 then
		-- High-tier orbital spire vault (T10..T12)
		makePart(model, "Base", Vector3.new(4.0, 0.45, 3.4), Vector3.new(0, 0.225, 0), "#0F172A")
		makePart(model, "BaseRing", Vector3.new(3.7, 0.12, 3.1), Vector3.new(0, 0.51, 0), primaryHex, Enum.Material.Neon)
		makePart(model, "SpireBody", Vector3.new(2.5, 6.8, 2.2), Vector3.new(0, 3.95, 0), "#1E1B2E")
		for _, sx in { -1.35, 1.35 } do
			makePart(model, "Wing_" .. (if sx < 0 then "L" else "R"), Vector3.new(0.32, 6.2, 2.5), Vector3.new(sx, 3.95, 0), "#141923")
			makePart(model, "WingTrim_" .. (if sx < 0 then "L" else "R"), Vector3.new(0.14, 5.6, 0.18), Vector3.new(sx * 1.08, 3.95, 1.22), primaryHex, Enum.Material.Neon)
		end
		for row = 1, 6 do
			local c = if row % 2 == 0 then secondaryHex else primaryHex
			makePart(model, "Matrix_" .. row, Vector3.new(1.9, 0.26, 0.12), Vector3.new(0, 1.05 + row * 0.92, 1.12), c, Enum.Material.Neon)
		end
		makePart(model, "Halo", Vector3.new(3.4, 0.28, 3.0), Vector3.new(0, 7.65, 0), secondaryHex, Enum.Material.Neon)
		addPromptAnchor(model, Vector3.new(0, 3.4, 1.65))
	else
		-- Apex Omega citadel monoliths (T13..T15)
		makePart(model, "Base", Vector3.new(4.0, 0.5, 3.4), Vector3.new(0, 0.25, 0), "#090D16")
		makePart(model, "BaseGlow", Vector3.new(3.8, 0.14, 3.2), Vector3.new(0, 0.57, 0), primaryHex, Enum.Material.Neon)
		for _, px in { -1.45, 1.45 } do
			makePart(model, "Pillar_" .. (if px < 0 then "L" else "R"), Vector3.new(0.75, 7.4, 2.6), Vector3.new(px, 4.35, 0), "#111827")
			makePart(model, "PillarStrip_" .. (if px < 0 then "L" else "R"), Vector3.new(0.18, 6.8, 0.16), Vector3.new(px, 4.35, 1.32), secondaryHex, Enum.Material.Neon)
		end
		makePart(model, "CentralCore", Vector3.new(1.75, 6.2, 1.75), Vector3.new(0, 4.2, 0), "#1E2636")
		for row = 1, 6 do
			local c = if row % 2 == 0 then primaryHex else secondaryHex
			makePart(model, "OmniBand_" .. row, Vector3.new(1.9, 0.24, 1.9), Vector3.new(0, 1.4 + row * 0.86, 0), c, Enum.Material.Neon)
		end
		makePart(model, "CrownRing", Vector3.new(3.6, 0.32, 2.8), Vector3.new(0, 8.2, 0), primaryHex, Enum.Material.Neon)
		makePart(model, "ApexCrystal", Vector3.new(1.35, 1.45, 1.35), Vector3.new(0, 9.25, 0), secondaryHex, Enum.Material.Neon)
		addPromptAnchor(model, Vector3.new(0, 3.5, 1.65))
	end

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

return ServerVisualBuilder
