--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PCPartCatalog = require(Shared:WaitForChild("PCPartCatalog"))

local PCVisualBuilder = {}

local function addPart(
	parent: Instance,
	anchorCF: CFrame,
	scale: number,
	name: string,
	relPos: Vector3,
	size: Vector3,
	colorHex: string,
	material: Enum.Material?,
	transparency: number?,
	canCollide: boolean?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size * scale
	p.CFrame = anchorCF * CFrame.new(relPos.X * scale, relPos.Y * scale, relPos.Z * scale)
	p.Color = Color3.fromHex(colorHex)
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = if canCollide ~= nil then canCollide else false
	p.CanQuery = false
	p.Parent = parent
	return p
end

local function addGhostBay(
	parent: Instance,
	anchorCF: CFrame,
	scale: number,
	category: PCPartCatalog.PartCategory,
	relPos: Vector3,
	size: Vector3,
	highlightCategory: PCPartCatalog.PartCategory?
)
	local isTarget = (highlightCategory == category)
	local colorHex = if isTarget then "#38E8FF" else "#475569"
	local trans = if isTarget then 0.55 else 0.78
	addPart(parent, anchorCF, scale, "Ghost_" .. category, relPos, size, colorHex, Enum.Material.Neon, trans, false)
end

function PCVisualBuilder.BuildCaseAssembly(
	parts: PCPartCatalog.PCBuildSlots?,
	anchorCF: CFrame,
	scaleOpt: number?,
	openSide: boolean?,
	highlightCategory: PCPartCatalog.PartCategory?,
	modelName: string?
): Model?
	if typeof(parts) ~= "table" then
		return nil
	end
	local caseDef = PCPartCatalog.GetPart(parts.Case)
	if not caseDef or caseDef.Category ~= "Case" then
		return nil
	end

	local s = scaleOpt or 1.0
	local isOpen = if openSide ~= nil then openSide else true
	local collide = not isOpen

	local model = Instance.new("Model")
	model.Name = modelName or "WorkbenchAssembly"

	local chassisHex = caseDef.VisualColorHex
	local trimHex = caseDef.AccentHex

	-- Rubber feet + Bottom/Top/Rear/BackTray chassis
	for i, fx in { -1.04, 1.04 } do
		for j, fz in { -0.42, 0.42 } do
			addPart(model, anchorCF, s, string.format("CaseFoot_%d_%d", i, j), Vector3.new(fx, 0.04, fz), Vector3.new(0.24, 0.08, 0.24), "#0B0F17", Enum.Material.SmoothPlastic, 0, collide)
		end
	end

	addPart(model, anchorCF, s, "CaseBottom", Vector3.new(0, 0.12, 0), Vector3.new(2.56, 0.08, 1.20), chassisHex, Enum.Material.SmoothPlastic, 0, collide)
	addPart(model, anchorCF, s, "CaseTop", Vector3.new(0, 2.15, 0), Vector3.new(2.56, 0.10, 1.20), chassisHex, Enum.Material.SmoothPlastic, 0, collide)
	addPart(model, anchorCF, s, "CaseBackTray", Vector3.new(0, 1.13, -0.56), Vector3.new(2.56, 1.94, 0.08), "#141923", Enum.Material.SmoothPlastic, 0, collide)
	addPart(model, anchorCF, s, "CaseRearWall", Vector3.new(-1.24, 1.13, 0), Vector3.new(0.08, 1.94, 1.20), chassisHex, Enum.Material.SmoothPlastic, 0, collide)
	addPart(model, anchorCF, s, "CaseFrontPanel", Vector3.new(1.23, 1.13, 0), Vector3.new(0.10, 1.94, 1.20), chassisHex, Enum.Material.SmoothPlastic, 0, collide)
	addPart(model, anchorCF, s, "CasePowerLED", Vector3.new(1.29, 1.88, 0.34), Vector3.new(0.03, 0.14, 0.14), trimHex, Enum.Material.Neon, 0, false)

	if caseDef.Tier >= 2 then
		addPart(model, anchorCF, s, "CaseTopVent", Vector3.new(0.10, 2.21, 0), Vector3.new(1.50, 0.03, 0.65), trimHex, Enum.Material.Neon, 0.15, false)
		for idx, barY in { 0.65, 1.05, 1.45 } do
			addPart(model, anchorCF, s, "FrontBar_" .. tostring(idx), Vector3.new(1.29, barY, 0), Vector3.new(0.03, 0.12, 0.84), trimHex, Enum.Material.Neon, 0.1, false)
		end
	end
	if caseDef.Tier >= 3 then
		addPart(model, anchorCF, s, "CaseCornerTrimLeft", Vector3.new(-1.20, 1.13, 0.58), Vector3.new(0.05, 1.92, 0.05), trimHex, Enum.Material.Neon, 0, false)
		addPart(model, anchorCF, s, "CaseCornerTrimRight", Vector3.new(1.20, 1.13, 0.58), Vector3.new(0.05, 1.92, 0.05), trimHex, Enum.Material.Neon, 0, false)
	end
	if caseDef.Tier >= 6 then
		addPart(model, anchorCF, s, "CaseTopRailL", Vector3.new(0.10, 2.24, -0.45), Vector3.new(1.80, 0.04, 0.06), trimHex, Enum.Material.Neon, 0, false)
		addPart(model, anchorCF, s, "CaseTopRailR", Vector3.new(0.10, 2.24, 0.45), Vector3.new(1.80, 0.04, 0.06), trimHex, Enum.Material.Neon, 0, false)
		addPart(model, anchorCF, s, "CaseRearGlow", Vector3.new(-1.29, 1.48, 0), Vector3.new(0.03, 0.72, 0.52), trimHex, Enum.Material.Neon, 0.2, false)
	end
	if caseDef.Tier >= 10 then
		addPart(model, anchorCF, s, "CaseFrontCore", Vector3.new(1.30, 1.13, 0), Vector3.new(0.03, 1.72, 0.16), trimHex, Enum.Material.Neon, 0, false)
		addPart(model, anchorCF, s, "CaseUnderglow", Vector3.new(0, 0.05, 0), Vector3.new(2.20, 0.03, 1.00), trimHex, Enum.Material.Neon, 0.3, false)
	end
	if caseDef.Tier >= 13 then
		addPart(model, anchorCF, s, "CaseApexCrest", Vector3.new(0, 2.34, 0), Vector3.new(0.85, 0.16, 0.36), trimHex, Enum.Material.Neon, 0, false)
	end
	if not isOpen then
		addPart(model, anchorCF, s, "CaseSideGlass", Vector3.new(0, 1.13, 0.58), Vector3.new(2.38, 1.90, 0.04), trimHex, Enum.Material.Glass, 0.72, false)
	end

	-- PSU Bay
	local psuDef = PCPartCatalog.GetPart(parts.PSU)
	if psuDef and psuDef.Category == "PSU" then
		addPart(model, anchorCF, s, "PSU_Body", Vector3.new(-0.78, 0.40, -0.04), Vector3.new(0.84, 0.48, 0.88), psuDef.VisualColorHex, Enum.Material.SmoothPlastic, 0, false)
		addPart(model, anchorCF, s, "PSU_Accent", Vector3.new(-0.78, 0.40, 0.41), Vector3.new(0.70, 0.14, 0.03), psuDef.AccentHex, Enum.Material.Neon, 0, false)
		addPart(model, anchorCF, s, "PSU_CableBus", Vector3.new(-0.34, 0.54, -0.34), Vector3.new(0.06, 0.36, 0.06), "#0F172A", Enum.Material.SmoothPlastic, 0, false)
	elseif isOpen then
		addGhostBay(model, anchorCF, s, "PSU", Vector3.new(-0.78, 0.40, -0.04), Vector3.new(0.84, 0.48, 0.88), highlightCategory)
	end

	-- Motherboard Bay
	local moboDef = PCPartCatalog.GetPart(parts.Motherboard)
	if moboDef and moboDef.Category == "Motherboard" then
		addPart(model, anchorCF, s, "Mobo_PCB", Vector3.new(-0.18, 1.38, -0.47), Vector3.new(1.70, 1.30, 0.08), moboDef.VisualColorHex, Enum.Material.SmoothPlastic, 0, false)
		addPart(model, anchorCF, s, "Mobo_IOShroud", Vector3.new(-0.84, 1.62, -0.39), Vector3.new(0.28, 0.52, 0.14), moboDef.AccentHex, Enum.Material.Neon, 0.25, false)
		addPart(model, anchorCF, s, "Mobo_SocketPad", Vector3.new(-0.26, 1.62, -0.41), Vector3.new(0.42, 0.42, 0.04), "#334155", Enum.Material.Metal, 0, false)
		addPart(model, anchorCF, s, "Mobo_PCIeSlot", Vector3.new(-0.18, 1.04, -0.41), Vector3.new(0.84, 0.07, 0.06), "#94A3B8", Enum.Material.Metal, 0, false)
		addPart(model, anchorCF, s, "Mobo_DIMMRail", Vector3.new(0.30, 1.62, -0.41), Vector3.new(0.36, 0.50, 0.04), "#1E293B", Enum.Material.SmoothPlastic, 0, false)

		-- CPU Bay
		local cpuDef = PCPartCatalog.GetPart(parts.CPU)
		if cpuDef and cpuDef.Category == "CPU" then
			local finDepth = if cpuDef.Tier >= 10 then 0.40 elseif cpuDef.Tier >= 3 then 0.34 elseif cpuDef.Tier == 2 then 0.28 else 0.22
			local finZ = -0.39 + finDepth * 0.5
			addPart(model, anchorCF, s, "CPU_Heatsink", Vector3.new(-0.26, 1.62, finZ), Vector3.new(0.38, 0.38, finDepth), "#1E293B", Enum.Material.Metal, 0, false)
			addPart(model, anchorCF, s, "CPU_CoolerGlow", Vector3.new(-0.26, 1.62, finZ + finDepth * 0.5 + 0.02), Vector3.new(0.28, 0.28, 0.04), cpuDef.VisualColorHex, Enum.Material.Neon, 0, false)
			if cpuDef.Tier >= 6 then
				addPart(model, anchorCF, s, "CPU_PumpRing", Vector3.new(-0.26, 1.62, finZ + finDepth * 0.5 + 0.05), Vector3.new(0.18, 0.18, 0.03), cpuDef.AccentHex, Enum.Material.Neon, 0, false)
			end
		elseif isOpen then
			addGhostBay(model, anchorCF, s, "CPU", Vector3.new(-0.26, 1.62, -0.26), Vector3.new(0.38, 0.38, 0.24), highlightCategory)
		end

		-- RAM Bay
		local ramDef = PCPartCatalog.GetPart(parts.RAM)
		if ramDef and ramDef.Category == "RAM" then
			local offsets = if ramDef.Tier >= 3
				then { 0.14, 0.24, 0.34, 0.44 }
				elseif ramDef.Tier == 2 then { 0.20, 0.32 }
				else { 0.24 }
			for idx, rx in offsets do
				addPart(model, anchorCF, s, "RAM_Stick_" .. tostring(idx), Vector3.new(rx, 1.62, -0.30), Vector3.new(0.05, 0.48, 0.20), "#111827", Enum.Material.SmoothPlastic, 0, false)
				addPart(model, anchorCF, s, "RAM_LED_" .. tostring(idx), Vector3.new(rx, 1.62, -0.19), Vector3.new(0.04, 0.46, 0.03), ramDef.VisualColorHex, Enum.Material.Neon, 0, false)
			end
		elseif isOpen then
			addGhostBay(model, anchorCF, s, "RAM", Vector3.new(0.28, 1.62, -0.29), Vector3.new(0.36, 0.48, 0.22), highlightCategory)
		end

		-- VGA Bay
		local vgaDef = PCPartCatalog.GetPart(parts.VGA)
		if vgaDef and vgaDef.Category == "VGA" then
			local len = if vgaDef.Tier >= 3 then 1.64 elseif vgaDef.Tier == 2 then 1.36 else 1.05
			local centerX = if vgaDef.Tier >= 3 then -0.18 elseif vgaDef.Tier == 2 then -0.32 else -0.47
			local assetRoot = ReplicatedStorage:FindFirstChild("AssetTemplates")
			local vgaTemplates = if assetRoot then assetRoot:FindFirstChild("VGA") else nil
			local template = if vgaTemplates then vgaTemplates:FindFirstChild(vgaDef.Id) else nil
			if template and template:IsA("Model") then
				local clone = template:Clone()
				clone.Name = "VGA_Model"
				if math.abs(s - 1.0) > 0.001 then
					clone:ScaleTo(s)
				end
				for _, desc in clone:GetDescendants() do
					if desc:IsA("BasePart") then
						desc.Anchored = true
						desc.CanCollide = false
						desc.CanQuery = false
						desc.CastShadow = false
					end
				end
				local targetCF = anchorCF
					* CFrame.new(centerX * s, 1.04 * s, -0.18 * s)
					* CFrame.Angles(math.rad(90), 0, 0)
					* CFrame.Angles(0, math.pi, 0)
				clone:PivotTo(targetCF)
				clone.Parent = model
			else
				addPart(model, anchorCF, s, "VGA_Shroud", Vector3.new(centerX, 1.04, -0.14), Vector3.new(len, 0.24, 0.48), "#1E2636", Enum.Material.SmoothPlastic, 0, false)
				addPart(model, anchorCF, s, "VGA_Backplate", Vector3.new(centerX, 1.17, -0.14), Vector3.new(len - 0.04, 0.03, 0.44), vgaDef.VisualColorHex, Enum.Material.SmoothPlastic, 0, false)
				addPart(model, anchorCF, s, "VGA_EdgeStrip", Vector3.new(centerX, 1.04, 0.11), Vector3.new(len - 0.10, 0.07, 0.03), vgaDef.VisualColorHex, Enum.Material.Neon, 0, false)
				if vgaDef.Tier >= 7 then
					addPart(model, anchorCF, s, "VGA_ApexEmblem", Vector3.new(centerX + len * 0.24, 1.19, -0.14), Vector3.new(0.36, 0.03, 0.22), vgaDef.AccentHex, Enum.Material.Neon, 0, false)
				end
			end
		elseif isOpen then
			addGhostBay(model, anchorCF, s, "VGA", Vector3.new(-0.34, 1.04, -0.14), Vector3.new(1.30, 0.24, 0.46), highlightCategory)
		end
	elseif isOpen then
		addGhostBay(model, anchorCF, s, "Motherboard", Vector3.new(-0.18, 1.38, -0.47), Vector3.new(1.70, 1.30, 0.08), highlightCategory)
	end

	return model
end

return PCVisualBuilder
