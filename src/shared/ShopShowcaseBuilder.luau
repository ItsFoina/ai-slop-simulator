--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local PCPartCatalog = require(Shared:WaitForChild("PCPartCatalog"))
local PCVisualBuilder = require(Shared:WaitForChild("PCVisualBuilder"))
local ServerVisualBuilder = require(Shared:WaitForChild("ServerVisualBuilder"))
local WorkerConfig = require(Shared:WaitForChild("WorkerConfig"))
local PotionConfig = require(Shared:WaitForChild("PotionConfig"))

local ShopShowcaseBuilder = {}

local function addPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	colorHex: string,
	material: Enum.Material?,
	transparency: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(colorHex)
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Parent = parent
	return p
end

local function addCylinder(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	colorHex: string,
	material: Enum.Material?,
	transparency: number?
): Part
	local p = addPart(parent, name, size, cf, colorHex, material, transparency)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function sanitizeModel(model: Model)
	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
			desc.CanQuery = false
		elseif desc:IsA("ProximityPrompt") or desc:IsA("Seat") then
			desc:Destroy()
		end
	end
	model.WorldPivot = CFrame.new(0, 0, 0)
end

function ShopShowcaseBuilder.BuildPedestal(accentHex: string): Model
	local model = Instance.new("Model")
	model.Name = "ShowcasePedestal"

	local base = addCylinder(
		model,
		"PedestalBase",
		Vector3.new(0.18, 3.0, 3.0),
		CFrame.new(0, 0.09, 0) * CFrame.Angles(0, 0, math.rad(90)),
		"#141923",
		Enum.Material.Metal,
		0
	)
	addCylinder(
		model,
		"PedestalRing",
		Vector3.new(0.08, 3.22, 3.22),
		CFrame.new(0, 0.14, 0) * CFrame.Angles(0, 0, math.rad(90)),
		accentHex,
		Enum.Material.Neon,
		0.1
	)
	addCylinder(
		model,
		"PedestalCap",
		Vector3.new(0.06, 2.55, 2.55),
		CFrame.new(0, 0.19, 0) * CFrame.Angles(0, 0, math.rad(90)),
		"#1E2636",
		Enum.Material.SmoothPlastic,
		0
	)

	local light = Instance.new("PointLight")
	light.Color = Color3.fromHex(accentHex)
	light.Range = 8
	light.Brightness = 1.2
	light.Parent = base

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

function ShopShowcaseBuilder.BuildPCPartModel(def: PCPartCatalog.PCPartDef): Model
	if def.Category == "Case" then
		local caseModel = PCVisualBuilder.BuildCaseAssembly(
			{ Case = def.Id },
			CFrame.new(0, 0.05, 0),
			0.72,
			false,
			nil,
			"Showcase_" .. def.Id
		)
		if caseModel then
			sanitizeModel(caseModel)
			return caseModel
		end
	end

	local model = Instance.new("Model")
	model.Name = "Showcase_" .. def.Id

	local baseHex = def.VisualColorHex
	local accentHex = def.AccentHex
	local tier = def.Tier or 1

	if def.Category == "Motherboard" then
		-- Angled upright PCB board
		local boardCF = CFrame.new(0, 1.15, 0) * CFrame.Angles(math.rad(-14), 0, 0)
		addPart(model, "PCB", Vector3.new(1.8, 1.7, 0.10), boardCF, baseHex, Enum.Material.SmoothPlastic)
		addPart(model, "CPUSocket", Vector3.new(0.55, 0.55, 0.08), boardCF * CFrame.new(-0.15, 0.25, 0.07), "#CBD5E1", Enum.Material.Metal)
		addPart(model, "SocketDie", Vector3.new(0.36, 0.36, 0.06), boardCF * CFrame.new(-0.15, 0.25, 0.11), accentHex, Enum.Material.Neon)
		addPart(model, "VRMTop", Vector3.new(0.85, 0.20, 0.18), boardCF * CFrame.new(-0.15, 0.70, 0.10), "#0F172A", Enum.Material.Metal)
		addPart(model, "VRMLeft", Vector3.new(0.22, 0.78, 0.18), boardCF * CFrame.new(-0.68, 0.28, 0.10), "#0F172A", Enum.Material.Metal)
		local ramCount = if tier >= 8 then 4 else 2
		for r = 1, ramCount do
			local rx = 0.35 + (r - 1) * 0.12
			addPart(model, "RAMSlot_" .. r, Vector3.new(0.06, 0.72, 0.08), boardCF * CFrame.new(rx, 0.25, 0.08), "#1E2636")
		end
		addPart(model, "PCIeSlot", Vector3.new(1.10, 0.10, 0.10), boardCF * CFrame.new(-0.15, -0.35, 0.08), "#E2E8F0", Enum.Material.Metal)
		addPart(model, "Chipset", Vector3.new(0.52, 0.45, 0.14), boardCF * CFrame.new(0.45, -0.45, 0.10), "#141923")
		addPart(model, "NeonTrace", Vector3.new(1.62, 0.08, 0.06), boardCF * CFrame.new(0, -0.72, 0.07), accentHex, Enum.Material.Neon)
	elseif def.Category == "CPU" then
		local tilt = CFrame.new(0, 0.85, 0) * CFrame.Angles(math.rad(-25), 0, 0)
		addPart(model, "Substrate", Vector3.new(1.20, 0.14, 1.20), tilt, baseHex, Enum.Material.SmoothPlastic)
		addPart(model, "GoldTrim", Vector3.new(1.24, 0.06, 1.24), tilt * CFrame.new(0, -0.02, 0), "#F59E0B", Enum.Material.Metal)
		addPart(model, "IHS", Vector3.new(0.92, 0.14, 0.92), tilt * CFrame.new(0, 0.12, 0), "#CBD5E1", Enum.Material.Metal)
		local coreSize = math.min(0.68, 0.30 + tier * 0.024)
		addPart(model, "DieCore", Vector3.new(coreSize, 0.06, coreSize), tilt * CFrame.new(0, 0.20, 0), accentHex, Enum.Material.Neon)
		addPart(model, "CornerPin", Vector3.new(0.14, 0.08, 0.14), tilt * CFrame.new(-0.48, 0.08, 0.48), "#FFD147", Enum.Material.Neon)
	elseif def.Category == "VGA" then
		local assetRoot = ReplicatedStorage:FindFirstChild("AssetTemplates")
		local vgaTemplates = if assetRoot then assetRoot:FindFirstChild("VGA") else nil
		local template = if vgaTemplates then vgaTemplates:FindFirstChild(def.Id) else nil
		if template and template:IsA("Model") then
			local clone = template:Clone()
			clone.Name = "Showcase_" .. def.Id
			local ext = clone:GetExtentsSize()
			local displayScale = math.clamp(2.25 / math.max(0.5, ext.X), 1.15, 1.85)
			clone:ScaleTo(displayScale)
			local scaledExt = clone:GetExtentsSize()
			clone:PivotTo(CFrame.new(0, 0.24 + scaledExt.Y * 0.5, 0) * CFrame.Angles(math.rad(-10), math.pi, 0))
			sanitizeModel(clone)
			return clone
		end
		local vgaCF = CFrame.new(0, 0.82, 0) * CFrame.Angles(math.rad(-10), 0, 0)
		addPart(model, "Shroud", Vector3.new(2.25, 0.86, 0.44), vgaCF, baseHex, Enum.Material.SmoothPlastic)
		addPart(model, "Backplate", Vector3.new(2.22, 0.84, 0.06), vgaCF * CFrame.new(0, 0, -0.23), "#0F172A", Enum.Material.Metal)
		addPart(model, "PCIeFinger", Vector3.new(0.85, 0.12, 0.08), vgaCF * CFrame.new(-0.35, -0.47, 0), "#F59E0B", Enum.Material.Metal)
		addPart(model, "SideBar", Vector3.new(1.70, 0.10, 0.08), vgaCF * CFrame.new(0.10, 0.42, 0.18), accentHex, Enum.Material.Neon)
		local fanCount = if tier >= 7 then 3 else 2
		for f = 1, fanCount do
			local fx = if fanCount == 2 then (if f == 1 then -0.52 else 0.52) else (-0.68 + (f - 1) * 0.68)
			addCylinder(
				model,
				"FanRing_" .. f,
				Vector3.new(0.08, 0.56, 0.56),
				vgaCF * CFrame.new(fx, 0, 0.23) * CFrame.Angles(0, math.rad(90), 0),
				accentHex,
				Enum.Material.Neon
			)
			addCylinder(
				model,
				"FanHub_" .. f,
				Vector3.new(0.10, 0.22, 0.22),
				vgaCF * CFrame.new(fx, 0, 0.24) * CFrame.Angles(0, math.rad(90), 0),
				"#141923",
				Enum.Material.Metal
			)
		end
	elseif def.Category == "RAM" then
		addPart(model, "DIMMBase", Vector3.new(0.92, 0.12, 0.72), CFrame.new(0, 0.34, 0), "#141923", Enum.Material.Metal)
		for idx, rx in { -0.18, 0.18 } do
			local stickCF = CFrame.new(rx, 0.96, 0) * CFrame.Angles(0, math.rad(if idx == 1 then -8 else 8), 0)
			addPart(model, "Stick_" .. idx, Vector3.new(0.14, 1.24, 0.44), stickCF, baseHex, Enum.Material.SmoothPlastic)
			addPart(model, "Pins_" .. idx, Vector3.new(0.10, 0.08, 0.40), stickCF * CFrame.new(0, -0.64, 0), "#F59E0B", Enum.Material.Metal)
			addPart(model, "LightBar_" .. idx, Vector3.new(0.16, 0.16, 0.46), stickCF * CFrame.new(0, 0.62, 0), accentHex, Enum.Material.Neon)
		end
	elseif def.Category == "PSU" then
		local psuCF = CFrame.new(0, 0.74, 0)
		addPart(model, "Body", Vector3.new(1.42, 0.96, 1.22), psuCF, baseHex, Enum.Material.SmoothPlastic)
		addPart(model, "AccentBand", Vector3.new(1.46, 0.14, 0.48), psuCF * CFrame.new(0, -0.18, 0.38), accentHex, Enum.Material.Neon)
		addCylinder(
			model,
			"TopFan",
			Vector3.new(0.08, 0.88, 0.88),
			psuCF * CFrame.new(0, 0.49, 0) * CFrame.Angles(0, 0, math.rad(90)),
			accentHex,
			Enum.Material.Neon
		)
		addCylinder(
			model,
			"TopHub",
			Vector3.new(0.10, 0.30, 0.30),
			psuCF * CFrame.new(0, 0.50, 0) * CFrame.Angles(0, 0, math.rad(90)),
			"#141923",
			Enum.Material.Metal
		)
		for pIdx, px in { -0.42, -0.14, 0.14, 0.42 } do
			addPart(model, "Port_" .. pIdx, Vector3.new(0.18, 0.18, 0.08), psuCF * CFrame.new(px, 0.14, 0.62), "#0F172A")
		end
	end

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

function ShopShowcaseBuilder.BuildServerModel(def: ItemCatalog.ItemDefinition): Model
	local model = ServerVisualBuilder.BuildServerModel(def)
	model.Name = "Showcase_" .. def.Id
	sanitizeModel(model)

	local bbCF, bbSize = model:GetBoundingBox()
	local maxDim = math.max(bbSize.X, bbSize.Y, bbSize.Z, 0.01)
	local scale = if maxDim > 2.6 then (2.6 / maxDim) else 1.0
	local anchorOrigin = Vector3.new(bbCF.Position.X, bbCF.Position.Y - bbSize.Y * 0.5, bbCF.Position.Z)

	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") then
			local relCF = CFrame.new(-anchorOrigin) * desc.CFrame
			local pos = relCF.Position * scale + Vector3.new(0, 0.02, 0)
			local rot = relCF - relCF.Position
			desc.Size = desc.Size * scale
			desc.CFrame = CFrame.new(pos) * rot
		end
	end

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

function ShopShowcaseBuilder.BuildWorkerModel(roleDef: WorkerConfig.WorkerRoleDef): Model
	local model = Instance.new("Model")
	model.Name = "Showcase_" .. roleDef.Id

	local accent = roleDef.AccentHex
	local torsoHex = accent

	-- Shoes + Legs + Torso + Arms + Head (~2.3 studs tall)
	addPart(model, "ShoeL", Vector3.new(0.32, 0.16, 0.44), CFrame.new(-0.24, 0.08, 0.05), "#0F172A")
	addPart(model, "ShoeR", Vector3.new(0.32, 0.16, 0.44), CFrame.new(0.24, 0.08, 0.05), "#0F172A")
	addPart(model, "LegL", Vector3.new(0.32, 0.72, 0.34), CFrame.new(-0.24, 0.52, 0), "#1E2636")
	addPart(model, "LegR", Vector3.new(0.32, 0.72, 0.34), CFrame.new(0.24, 0.52, 0), "#1E2636")
	addPart(model, "Torso", Vector3.new(0.86, 0.88, 0.46), CFrame.new(0, 1.32, 0), torsoHex)
	addPart(model, "ArmL", Vector3.new(0.26, 0.80, 0.30), CFrame.new(-0.62, 1.30, 0.08) * CFrame.Angles(math.rad(-22), 0, 0), torsoHex)
	addPart(model, "ArmR", Vector3.new(0.26, 0.80, 0.30), CFrame.new(0.62, 1.30, 0.08) * CFrame.Angles(math.rad(-22), 0, 0), torsoHex)
	addPart(model, "Head", Vector3.new(0.62, 0.62, 0.62), CFrame.new(0, 2.08, 0), "#F1C27D")

	if roleDef.Id == "intern" then
		addPart(model, "LaptopBase", Vector3.new(0.68, 0.06, 0.46), CFrame.new(0, 1.18, 0.48), "#CBD5E1", Enum.Material.Metal)
		addPart(model, "LaptopScreen", Vector3.new(0.68, 0.44, 0.05), CFrame.new(0, 1.38, 0.68) * CFrame.Angles(math.rad(-16), 0, 0), "#38E8FF", Enum.Material.Neon)
	elseif roleDef.Id == "prompt_engineer" then
		addPart(model, "HeadsetBand", Vector3.new(0.72, 0.16, 0.18), CFrame.new(0, 2.16, 0), "#38E8FF", Enum.Material.Neon)
		addPart(model, "Tablet", Vector3.new(0.56, 0.06, 0.42), CFrame.new(0, 1.24, 0.46) * CFrame.Angles(math.rad(18), 0, 0), "#38E8FF", Enum.Material.Neon)
	elseif roleDef.Id == "ai_architect" then
		addPart(model, "Visor", Vector3.new(0.66, 0.22, 0.18), CFrame.new(0, 2.12, 0.28), "#FF4FD8", Enum.Material.Neon)
		addPart(model, "HoloCube", Vector3.new(0.42, 0.42, 0.42), CFrame.new(0, 1.56, 0.56) * CFrame.Angles(math.rad(25), math.rad(35), 0), "#39FF88", Enum.Material.Neon, 0.15)
	elseif roleDef.Id == "pc_technician" then
		addPart(model, "HardHat", Vector3.new(0.72, 0.24, 0.72), CFrame.new(0, 2.44, 0), "#FF9F1C")
		addPart(model, "HatBrim", Vector3.new(0.74, 0.06, 0.24), CFrame.new(0, 2.34, 0.34), "#FF9F1C")
		addPart(model, "WrenchHandle", Vector3.new(0.10, 0.72, 0.10), CFrame.new(0.68, 1.38, 0.36) * CFrame.Angles(math.rad(35), 0, 0), "#CBD5E1", Enum.Material.Metal)
		addPart(model, "WrenchHead", Vector3.new(0.24, 0.14, 0.14), CFrame.new(0.68, 1.66, 0.54), "#E2E8F0", Enum.Material.Metal)
	elseif roleDef.Id == "server_engineer" then
		addPart(model, "EngVisor", Vector3.new(0.66, 0.20, 0.18), CFrame.new(0, 2.12, 0.28), "#39FF88", Enum.Material.Neon)
		addPart(model, "DiagPad", Vector3.new(0.58, 0.08, 0.44), CFrame.new(0, 1.24, 0.46) * CFrame.Angles(math.rad(15), 0, 0), "#39FF88", Enum.Material.Neon)
	end

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

function ShopShowcaseBuilder.BuildPotionModel(def: PotionConfig.PotionDef): Model
	local model = Instance.new("Model")
	model.Name = "Showcase_" .. def.Id

	local accent = def.AccentHex
	local tier = def.Tier or 1

	addCylinder(
		model,
		"FlaskGlass",
		Vector3.new(1.42, 1.05, 1.05),
		CFrame.new(0, 0.76, 0) * CFrame.Angles(0, 0, math.rad(90)),
		"#E2E8F0",
		Enum.Material.Glass,
		0.65
	)
	addCylinder(
		model,
		"LiquidCore",
		Vector3.new(1.12, 0.84, 0.84),
		CFrame.new(0, 0.68, 0) * CFrame.Angles(0, 0, math.rad(90)),
		accent,
		Enum.Material.Neon,
		0.05
	)
	addCylinder(
		model,
		"FlaskNeck",
		Vector3.new(0.42, 0.46, 0.46),
		CFrame.new(0, 1.62, 0) * CFrame.Angles(0, 0, math.rad(90)),
		"#E2E8F0",
		Enum.Material.Glass,
		0.55
	)
	addCylinder(
		model,
		"StopperCap",
		Vector3.new(0.28, 0.56, 0.56),
		CFrame.new(0, 1.94, 0) * CFrame.Angles(0, 0, math.rad(90)),
		if tier >= 3 then "#FFD147" else "#F8FAFC",
		Enum.Material.SmoothPlastic,
		0
	)

	if tier >= 2 then
		addCylinder(
			model,
			"HaloRing1",
			Vector3.new(0.06, 1.56, 1.56),
			CFrame.new(0, 0.96, 0) * CFrame.Angles(math.rad(18), 0, math.rad(90 + 18)),
			accent,
			Enum.Material.Neon,
			0.15
		)
	end
	if tier >= 3 then
		addCylinder(
			model,
			"HaloRing2",
			Vector3.new(0.06, 1.66, 1.66),
			CFrame.new(0, 0.96, 0) * CFrame.Angles(math.rad(-22), 0, math.rad(90 - 22)),
			"#FFFFFF",
			Enum.Material.Neon,
			0.2
		)
		addPart(
			model,
			"CrystalCrown",
			Vector3.new(0.26, 0.26, 0.26),
			CFrame.new(0, 2.34, 0) * CFrame.Angles(math.rad(45), math.rad(45), 0),
			accent,
			Enum.Material.Neon
		)
	end

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

return ShopShowcaseBuilder
