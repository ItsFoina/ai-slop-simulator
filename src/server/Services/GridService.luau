--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemCatalog = require(ReplicatedStorage.Shared.ItemCatalog)
local GridConfig = require(ReplicatedStorage.Shared.GridConfig)
local WorkerConfig = require(ReplicatedStorage.Shared.WorkerConfig)
local PCPartCatalog = require(ReplicatedStorage.Shared.PCPartCatalog)
local PCVisualBuilder = require(ReplicatedStorage.Shared.PCVisualBuilder)
local OverclockConfig = require(ReplicatedStorage.Shared.OverclockConfig)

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

local function attachWorkerBadge(head: BasePart, roleAccentHex: string, badgeText: string)
	local bb = Instance.new("BillboardGui")
	bb.Name = "WorkerBadge"
	bb.Adornee = head
	bb.AlwaysOnTop = false
	bb.MaxDistance = 28
	bb.Size = UDim2.fromOffset(128, 28)
	bb.StudsOffset = Vector3.new(0, 1.5, 0)
	bb.Parent = head

	local lbl = Instance.new("TextLabel")
	lbl.Name = "BadgeLabel"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromHex("#141923")
	lbl.BackgroundTransparency = 0.08
	lbl.Font = Enum.Font.GothamBold
	lbl.Text = badgeText
	lbl.TextColor3 = Color3.fromHex("#FFFFFF")
	lbl.TextScaled = true
	lbl.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = lbl

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromHex(roleAccentHex)
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = lbl

	local tc = Instance.new("UITextSizeConstraint")
	tc.MinTextSize = 10
	tc.MaxTextSize = 14
	tc.Parent = lbl
end

local function buildWorkerSubModel(workerRoleId: string, omitDeskProps: boolean, badgeText: string?): Model
	local sub = Instance.new("Model")
	sub.Name = "AssignedWorker"

	local roleDef = WorkerConfig.GetRole(workerRoleId)
	local accent = if roleDef then roleDef.AccentHex else "#FFD147"
	makePart(sub, "ChairBase", Vector3.new(1.8, 0.3, 1.8), Vector3.new(0, 0.15, 0.2), "#141923")
	makePart(sub, "Seat", Vector3.new(1.6, 0.25, 1.5), Vector3.new(0, 1.0, 0.2), "#273145")
	makePart(sub, "Backrest", Vector3.new(1.5, 1.5, 0.25), Vector3.new(0, 1.85, -0.45), "#1E2636")
	makePart(sub, "Torso", Vector3.new(1.4, 1.5, 0.8), Vector3.new(0, 1.9, 0.2), accent)
	local head = makePart(sub, "Head", Vector3.new(1.0, 1.0, 1.0), Vector3.new(0, 3.2, 0.2), "#F1C27D")

	if workerRoleId == "ai_architect" then
		makePart(sub, "Visor", Vector3.new(1.06, 0.35, 0.3), Vector3.new(0, 3.25, 0.6), "#FF4FD8", Enum.Material.Neon)
		makePart(sub, "HoloCube", Vector3.new(0.8, 0.8, 0.8), Vector3.new(0, 4.4, 0.8), "#39FF88", Enum.Material.Neon)
	elseif workerRoleId == "prompt_engineer" then
		makePart(sub, "Headset", Vector3.new(1.18, 0.3, 0.35), Vector3.new(0, 3.3, 0.2), "#38E8FF", Enum.Material.Neon)
		if not omitDeskProps then
			makePart(sub, "Device", Vector3.new(1.5, 0.15, 1.0), Vector3.new(0, 1.7, 1.1), "#38E8FF", Enum.Material.Neon)
		end
	elseif not omitDeskProps then
		makePart(sub, "Laptop", Vector3.new(1.2, 0.12, 0.85), Vector3.new(0, 1.65, 1.05), "#A9B4C7")
	end

	for _, desc in sub:GetDescendants() do
		if desc:IsA("BasePart") then
			if omitDeskProps or desc.Material == Enum.Material.Neon then
				desc.CanCollide = false
			end
			if omitDeskProps then
				desc.CanQuery = false
			end
		end
	end

	if badgeText and #badgeText > 0 then
		attachWorkerBadge(head, accent, badgeText)
	end

	sub.WorldPivot = CFrame.new(0, 0, 0)
	return sub
end

local function attachPCInteraction(model: Model, pcName: string, workerRoleId: string?, workerBadge: string?)
	local seatZ = 2.1

	local seat = Instance.new("Seat")
	seat.Name = "WorkSeat"
	seat.Size = Vector3.new(2, 0.4, 2)
	seat.CFrame = CFrame.new(0, 1.15, seatZ)
	seat.Anchored = true
	seat.CanCollide = false
	seat.CanTouch = false
	seat.CanQuery = false
	seat.Disabled = false
	seat.Transparency = 1
	seat.TopSurface = Enum.SurfaceType.Smooth
	seat.BottomSurface = Enum.SurfaceType.Smooth
	seat.Parent = model

	local promptAnchor = makePart(model, "PromptAnchor", Vector3.new(0.5, 0.5, 0.5), Vector3.new(0, 2.7, 0.6), "#FFFFFF")
	promptAnchor.Transparency = 1
	promptAnchor.CanCollide = false
	promptAnchor.CanQuery = false

	local hasWorker = workerRoleId ~= nil and WorkerConfig.IsValidRole(workerRoleId)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "UsePCPrompt"
	prompt.ActionText = "Use PC"
	prompt.ObjectText = if #pcName > 0 then pcName else "Custom PC"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Enabled = not hasWorker
	prompt.Parent = promptAnchor

	if hasWorker and workerRoleId then
		local workerModel = buildWorkerSubModel(workerRoleId, true, workerBadge)
		workerModel:PivotTo(CFrame.new(0, 0, seatZ) * CFrame.Angles(0, math.pi, 0))
		workerModel.Parent = model
	else
		local chairBase = makePart(model, "ChairBase", Vector3.new(1.5, 0.25, 1.5), Vector3.new(0, 0.125, seatZ), "#141923")
		local chairSeat = makePart(model, "ChairSeat", Vector3.new(1.5, 0.22, 1.4), Vector3.new(0, 0.95, seatZ), "#273145")
		local chairBack = makePart(model, "ChairBack", Vector3.new(1.4, 1.3, 0.22), Vector3.new(0, 1.72, seatZ + 0.65), "#1E2636")
		for _, chairPart in { chairBase, chairSeat, chairBack } do
			chairPart.CanCollide = false
		end
	end
end

function GridService.BuildItemModel(
	itemId: string,
	workerRoleId: string?,
	workerBadge: string?,
	customPC: PCPartCatalog.CustomPCRecord?
): Model?
	local model = Instance.new("Model")
	model.Name = "Item_" .. itemId

	if customPC ~= nil then
		local vgaDef = PCPartCatalog.GetPart(customPC.Parts.VGA)
		local caseDef = PCPartCatalog.GetPart(customPC.Parts.Case)
		local accentHex = if vgaDef
			then vgaDef.AccentHex
			elseif caseDef then caseDef.AccentHex
			else "#38E8FF"

		makePart(model, "DeskTop", Vector3.new(4.4, 0.25, 2.4), Vector3.new(0, 1.8, 0), "#233044")
		makePart(model, "LegFL", Vector3.new(0.22, 1.68, 0.22), Vector3.new(-1.95, 0.84, 0.95), "#141923")
		makePart(model, "LegFR", Vector3.new(0.22, 1.68, 0.22), Vector3.new(1.95, 0.84, 0.95), "#141923")
		makePart(model, "LegBL", Vector3.new(0.22, 1.68, 0.22), Vector3.new(-1.95, 0.84, -0.95), "#141923")
		makePart(model, "LegBR", Vector3.new(0.22, 1.68, 0.22), Vector3.new(1.95, 0.84, -0.95), "#141923")

		local deskTrim = makePart(model, "DeskAccent", Vector3.new(4.2, 0.06, 0.08), Vector3.new(0, 1.80, 1.22), accentHex, Enum.Material.Neon)
		deskTrim.CanCollide = false

		makePart(model, "MonitorStand", Vector3.new(0.32, 0.45, 0.32), Vector3.new(-0.45, 2.15, -0.45), "#141923")
		makePart(model, "MonitorFrame", Vector3.new(2.1, 1.3, 0.16), Vector3.new(-0.45, 2.75, -0.45), "#1E2636")
		local screen = makePart(model, "MonitorScreen", Vector3.new(1.92, 1.12, 0.05), Vector3.new(-0.45, 2.75, -0.36), accentHex, Enum.Material.Neon)
		screen.CanCollide = false

		makePart(model, "Keyboard", Vector3.new(1.5, 0.1, 0.55), Vector3.new(-0.45, 1.97, 0.45), "#334155")
		makePart(model, "MousePad", Vector3.new(0.55, 0.03, 0.65), Vector3.new(0.55, 1.94, 0.45), "#0F172A")
		makePart(model, "Mouse", Vector3.new(0.24, 0.1, 0.36), Vector3.new(0.55, 1.99, 0.45), accentHex)

		local towerCF = CFrame.new(1.55, 1.925, -0.10) * CFrame.Angles(0, -math.pi * 0.5, 0)
		local towerModel = PCVisualBuilder.BuildCaseAssembly(customPC.Parts, towerCF, 0.65, false, nil, "CustomPCTower")
		if towerModel then
			towerModel.Parent = model
		end

		attachPCInteraction(model, customPC.Name, workerRoleId, workerBadge)
	elseif itemId == "mini_server" then
		makePart(model, "Base", Vector3.new(3.0, 0.3, 2.6), Vector3.new(0, 0.15, 0), "#1E2636")
		makePart(model, "Chassis", Vector3.new(2.6, 3.2, 2.2), Vector3.new(0, 1.9, 0), "#141923")
		for row = 1, 4 do
			makePart(model, "Blade_" .. row, Vector3.new(2.1, 0.24, 0.12), Vector3.new(0, 0.75 + row * 0.62, 1.12), "#38E8FF", Enum.Material.Neon).CanCollide = false
		end
		local anchor = makePart(model, "PromptAnchor", Vector3.new(0.5, 0.5, 0.5), Vector3.new(0, 2.4, 1.35), "#FFFFFF")
		anchor.Transparency = 1
		anchor.CanCollide = false
		anchor.CanQuery = false
	elseif itemId == "cloud_server" then
		makePart(model, "Base", Vector3.new(3.8, 0.35, 3.0), Vector3.new(0, 0.175, 0), "#273145")
		makePart(model, "TowerL", Vector3.new(1.4, 4.1, 2.4), Vector3.new(-0.95, 2.4, 0), "#141923")
		makePart(model, "TowerR", Vector3.new(1.4, 4.1, 2.4), Vector3.new(0.95, 2.4, 0), "#141923")
		for row = 1, 5 do
			local c = if row % 2 == 0 then "#38E8FF" else "#39FF88"
			makePart(model, "BayL_" .. row, Vector3.new(1.0, 0.22, 0.1), Vector3.new(-0.95, 0.9 + row * 0.65, 1.22), c, Enum.Material.Neon).CanCollide = false
			makePart(model, "BayR_" .. row, Vector3.new(1.0, 0.22, 0.1), Vector3.new(0.95, 0.9 + row * 0.65, 1.22), c, Enum.Material.Neon).CanCollide = false
		end
		local anchor = makePart(model, "PromptAnchor", Vector3.new(0.5, 0.5, 0.5), Vector3.new(0, 2.7, 1.45), "#FFFFFF")
		anchor.Transparency = 1
		anchor.CanCollide = false
		anchor.CanQuery = false
	elseif itemId == "quantum_server" then
		makePart(model, "Base", Vector3.new(4.0, 0.4, 3.4), Vector3.new(0, 0.2, 0), "#141923")
		makePart(model, "Cabinet", Vector3.new(3.4, 5.1, 2.8), Vector3.new(0, 2.95, 0), "#1E2636")
		for row = 1, 5 do
			local c = if row % 2 == 0 then "#FF4FD8" else "#38E8FF"
			makePart(model, "QBlade_" .. row, Vector3.new(2.8, 0.28, 0.12), Vector3.new(0, 0.95 + row * 0.82, 1.42), c, Enum.Material.Neon).CanCollide = false
		end
		makePart(model, "CrownCore", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 6.2, 0), "#FFD147", Enum.Material.Neon).CanCollide = false
		local anchor = makePart(model, "PromptAnchor", Vector3.new(0.5, 0.5, 0.5), Vector3.new(0, 3.2, 1.65), "#FFFFFF")
		anchor.Transparency = 1
		anchor.CanCollide = false
		anchor.CanQuery = false
	elseif WorkerConfig.IsValidRole(itemId) then
		model:Destroy()
		local workerModel = buildWorkerSubModel(itemId, false, workerBadge)
		workerModel.Name = "Item_" .. itemId
		return workerModel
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

function GridService.UpdateWorkerBadge(plot: Model, slotIndex: number, badgeText: string)
	local placedFolder = plot:FindFirstChild("PlacedModels")
	local slotModel = if placedFolder then placedFolder:FindFirstChild("SlotModel_" .. tostring(slotIndex)) else nil
	if not slotModel then
		return
	end
	local badgeGui = slotModel:FindFirstChild("WorkerBadge", true)
	local badgeLabel = if badgeGui then badgeGui:FindFirstChild("BadgeLabel") else nil
	if badgeLabel and badgeLabel:IsA("TextLabel") then
		badgeLabel.Text = badgeText
	end
end

local function setBrokenPartColor(inst: Instance?, isBroken: boolean)
	if not inst or not inst:IsA("BasePart") then
		return
	end
	if isBroken then
		if inst:GetAttribute("OrigColorHex") == nil then
			inst:SetAttribute("OrigColorHex", inst.Color:ToHex())
		end
		inst.Color = Color3.fromHex("#FF3B30")
	else
		local origHex = inst:GetAttribute("OrigColorHex")
		if typeof(origHex) == "string" and #origHex >= 6 then
			inst.Color = Color3.fromHex(origHex)
		end
	end
end

function GridService.SetSlotFaultVisual(
	plot: Model,
	slotIndex: number,
	isBroken: boolean,
	faultLabel: string?,
	actionText: string?,
	holdDuration: number?,
	bannerText: string?
)
	local placedFolder = plot:FindFirstChild("PlacedModels")
	local slotModel = if placedFolder then placedFolder:FindFirstChild("SlotModel_" .. tostring(slotIndex)) else nil
	if not slotModel then
		return
	end

	local existingFX = slotModel:FindFirstChild("FaultFX")
	if existingFX then
		existingFX:Destroy()
	end

	local isServer = (GridConfig.GetSlotType(slotIndex) == "Server")
	local promptAnchor = slotModel:FindFirstChild("PromptAnchor")
	local usePrompt = slotModel:FindFirstChild("UsePCPrompt", true)
	if usePrompt and usePrompt:IsA("ProximityPrompt") then
		usePrompt:SetAttribute("IsBroken", isBroken)
		local workerAttr = tostring(usePrompt:GetAttribute("WorkerId") or "")
		usePrompt.Enabled = (not isBroken) and (workerAttr == "")
	end

	local existingRepair = slotModel:FindFirstChild("RepairPrompt", true)
	if not isBroken then
		if existingRepair then
			existingRepair:Destroy()
		end
		if isServer then
			for _, desc in slotModel:GetDescendants() do
				if desc:IsA("BasePart") and desc.Material == Enum.Material.Neon then
					setBrokenPartColor(desc, false)
				end
			end
		else
			setBrokenPartColor(slotModel:FindFirstChild("MonitorScreen"), false)
			setBrokenPartColor(slotModel:FindFirstChild("DeskAccent"), false)
		end
		return
	end

	if isServer then
		for _, desc in slotModel:GetDescendants() do
			if desc:IsA("BasePart") and desc.Material == Enum.Material.Neon then
				setBrokenPartColor(desc, true)
			end
		end
	else
		setBrokenPartColor(slotModel:FindFirstChild("MonitorScreen"), true)
		setBrokenPartColor(slotModel:FindFirstChild("DeskAccent"), true)
	end

	local fxFolder = Instance.new("Folder")
	fxFolder.Name = "FaultFX"
	fxFolder.Parent = slotModel

	local ownerId = tonumber(slotModel:GetAttribute("OwnerUserId")) or 0
	if promptAnchor and promptAnchor:IsA("BasePart") then
		local baseCF = promptAnchor.CFrame
		local sparkOffsets = if isServer
			then {
				Vector3.new(-0.9, 0.8, 0.2),
				Vector3.new(0.85, 1.4, 0.15),
				Vector3.new(0.1, 2.0, -0.25),
			}
			else {
				Vector3.new(1.4, 0.9, -0.6),
				Vector3.new(1.75, 1.35, -0.45),
				Vector3.new(1.2, 1.55, -0.75),
			}
		for i, offset in sparkOffsets do
			local spark = Instance.new("Part")
			spark.Name = "FaultSpark_" .. tostring(i)
			spark.Size = Vector3.new(0.28, 0.28, 0.28)
			spark.CFrame = baseCF * CFrame.new(offset.X, offset.Y, offset.Z) * CFrame.Angles(0.4 * i, 0.6 * i, 0.3)
			spark.Color = Color3.fromHex(if i % 2 == 0 then "#FF9500" else "#FF3B30")
			spark.Material = Enum.Material.Neon
			spark.Anchored = true
			spark.CanCollide = false
			spark.CanQuery = false
			spark.Parent = fxFolder
		end

		local bb = Instance.new("BillboardGui")
		bb.Name = "FaultBanner"
		bb.Adornee = promptAnchor
		bb.AlwaysOnTop = false
		bb.MaxDistance = 36
		bb.Size = UDim2.fromOffset(146, 32)
		bb.StudsOffset = if isServer then Vector3.new(0, 2.6, 0) else Vector3.new(0, 2.2, 0)
		bb.Parent = fxFolder

		local lbl = Instance.new("TextLabel")
		lbl.Name = "FaultText"
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundColor3 = Color3.fromHex("#141923")
		lbl.BackgroundTransparency = 0.05
		lbl.Font = Enum.Font.GothamBlack
		lbl.Text = bannerText or (if isServer then "SERVER DOWN!" else "VGA BROKEN!")
		lbl.TextColor3 = Color3.fromHex("#FF5A5F")
		lbl.TextScaled = true
		lbl.Parent = bb

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = lbl

		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromHex("#FF3B30")
		stroke.Thickness = 2
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = lbl

		local tc = Instance.new("UITextSizeConstraint")
		tc.MinTextSize = 10
		tc.MaxTextSize = 15
		tc.Parent = lbl

		local rp = if existingRepair and existingRepair:IsA("ProximityPrompt")
			then existingRepair
			else Instance.new("ProximityPrompt")
		rp.Name = "RepairPrompt"
		rp.ActionText = actionText or (if isServer then "Maintain Server" else "Repair GPU")
		rp.ObjectText = faultLabel or (if isServer then "Server Fault" else "Broken VGA")
		rp.KeyboardKeyCode = Enum.KeyCode.E
		rp.HoldDuration = holdDuration or (if isServer then OverclockConfig.PlayerServerMaintainHoldSeconds else OverclockConfig.PlayerRepairHoldSeconds)
		rp.MaxActivationDistance = 12
		rp.RequiresLineOfSight = false
		rp.Enabled = true
		rp:SetAttribute("SlotIndex", slotIndex)
		rp:SetAttribute("OwnerUserId", ownerId)
		rp:SetAttribute("IsBroken", true)
		rp.Parent = promptAnchor
	end
end

function GridService.SpawnItemOnSlot(
	plot: Model,
	slotIndex: number,
	itemId: string,
	workerRoleId: string?,
	ownerUserId: number?,
	workerBadge: string?,
	customPC: PCPartCatalog.CustomPCRecord?,
	isBroken: boolean?
): Model?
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

	local model = GridService.BuildItemModel(itemId, workerRoleId, workerBadge, customPC)
	if not model then
		return nil
	end

	local resolvedOwner = if ownerUserId ~= nil
		then ownerUserId
		else (tonumber(plot:GetAttribute("OwnerUserId")) or 0)

	model.Name = modelName
	model:SetAttribute("SlotIndex", slotIndex)
	model:SetAttribute("ItemId", itemId)
	model:SetAttribute("WorkerId", workerRoleId or "")
	model:SetAttribute("OwnerUserId", resolvedOwner)

	local prompt = model:FindFirstChild("UsePCPrompt", true)
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt:SetAttribute("SlotIndex", slotIndex)
		prompt:SetAttribute("OwnerUserId", resolvedOwner)
		prompt:SetAttribute("WorkerId", workerRoleId or "")
	end

	local slotTopY = slotPart.Position.Y + (slotPart.Size.Y * 0.5)
	model:PivotTo(CFrame.new(slotPart.Position.X, slotTopY, slotPart.Position.Z) * slotPart.CFrame.Rotation)
	model.Parent = placedFolder

	if isBroken then
		GridService.SetSlotFaultVisual(plot, slotIndex, true)
	end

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

function GridService.ComputeProduction(
	gridSlots: { [number]: string },
	slotWorkers: { [number]: string }?,
	workers: { [string]: WorkerConfig.WorkerRecord }?,
	customPCs: { [string]: PCPartCatalog.CustomPCRecord }?,
	overclockMode: OverclockConfig.OverclockMode?,
	brokenSlots: { [any]: boolean }?,
	llmLevel: number?
): (number, number)
	local totalSlopPerSec, maxSlop = GridConfig.ComputeProduction(
		gridSlots,
		slotWorkers,
		workers,
		customPCs,
		overclockMode,
		brokenSlots,
		llmLevel
	)
	return totalSlopPerSec, maxSlop
end

return GridService