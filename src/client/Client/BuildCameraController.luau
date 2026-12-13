--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local GridConfig = require(Shared:WaitForChild("GridConfig"))
local WorkerConfig = require(Shared:WaitForChild("WorkerConfig"))
local PCPartCatalog = require(Shared:WaitForChild("PCPartCatalog"))
local SkillTreeConfig = require(Shared:WaitForChild("SkillTreeConfig"))

local BuildCameraRig = require(script.Parent:WaitForChild("BuildCameraRig"))

local BuildCameraController = {}

export type BuildCallbacks = {
	OnPlaceItem: (itemId: string, slotIndex: number) -> { [string]: any },
	OnMoveItem: (fromSlot: number, toSlot: number) -> { [string]: any },
	OnStoreItem: (slotIndex: number) -> { [string]: any },
	OnAssignWorker: (workerId: string, slotIndex: number) -> { [string]: any },
	OnUnassignWorker: (slotIndex: number) -> { [string]: any },
	OnCancelAssignWorker: ((workerId: string) -> ())?,
	OnEnter: () -> (),
	OnExit: () -> (),
}

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

local overlayGui: ScreenGui
local statusLabel: TextLabel
local legendLabel: TextLabel
local doneButton: TextButton
local doneStroke: UIStroke
local stripFrame: Frame
local cameraHintPill: Frame
local cameraHintLabel: TextLabel
local invScroll: ScrollingFrame
local emptyBanner: Frame
local slotActionPill: Frame
local moveActionBtn: TextButton
local unassignActionBtn: TextButton
local storeActionBtn: TextButton

local cardFrames: { [string]: { Root: TextButton, Stroke: UIStroke, CountLbl: TextLabel } } = {}

local callbacks: BuildCallbacks? = nil
local currentState: { [string]: any }? = nil
local isActive = false
local busy = false
local assigningWorkerId: string? = nil
local selectedItemId: string? = nil
local movingFromSlot: number? = nil
local inspectedSlot: number? = nil
local savedWalkSpeed = 16
local savedJumpPower = 50
local savedUseJumpPower = true

local function getVisualsFolder(): Folder
	local existing = Workspace:FindFirstChild("ClientSynergyVisuals")
	if existing and existing:IsA("Folder") then
		return existing
	elseif existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "ClientSynergyVisuals"
	folder.Parent = Workspace
	return folder
end

local function clearSynergyVisuals()
	local existing = Workspace:FindFirstChild("ClientSynergyVisuals")
	if existing then
		for _, ch in existing:GetChildren() do
			ch:Destroy()
		end
	end
end

local function addCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function addStroke(parent: Instance, colorHex: string, thickness: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromHex(colorHex)
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function addTextConstraint(label: GuiObject, minSize: number, maxSize: number)
	local tc = Instance.new("UITextSizeConstraint")
	tc.MinTextSize = minSize
	tc.MaxTextSize = maxSize
	tc.Parent = label
end

local function getOwnedPlot(): Model?
	local plots = Workspace:FindFirstChild("Plots")
	if not plots then
		return nil
	end
	for _, plot in plots:GetChildren() do
		if plot:IsA("Model") and plot:GetAttribute("OwnerUserId") == localPlayer.UserId then
			return plot
		end
	end
	return nil
end

local function getSlotItem(slotIndex: number): string?
	if not currentState or typeof(currentState.GridSlots) ~= "table" then
		return nil
	end
	return currentState.GridSlots[tostring(slotIndex)] or currentState.GridSlots[slotIndex]
end

local function getSlotWorker(slotIndex: number): string?
	if not currentState or typeof(currentState.SlotWorkers) ~= "table" then
		return nil
	end
	return currentState.SlotWorkers[tostring(slotIndex)] or currentState.SlotWorkers[slotIndex]
end

local function getWorkerRecord(workerId: string): WorkerConfig.WorkerRecord?
	if not currentState or typeof(currentState.Workers) ~= "table" then
		return nil
	end
	local rec = currentState.Workers[workerId]
	if typeof(rec) == "table" and rec.Id then
		return rec
	end
	return nil
end

local function getCustomPCs(): { [string]: PCPartCatalog.CustomPCRecord }
	if currentState and typeof(currentState.CustomPCs) == "table" then
		return currentState.CustomPCs
	end
	return {}
end

local function isCustomPCPlaced(pcId: string): boolean
	if not currentState or typeof(currentState.GridSlots) ~= "table" then
		return false
	end
	for _, slotItemId in currentState.GridSlots do
		if slotItemId == pcId then
			return true
		end
	end
	return false
end

local function isSlotPC(itemId: string?): boolean
	if typeof(itemId) ~= "string" then
		return false
	end
	return PCPartCatalog.GetCustomPC(getCustomPCs(), itemId) ~= nil
end

local function getUnplacedCustomPCs(): { PCPartCatalog.CustomPCRecord }
	local customPCs = getCustomPCs()
	local list: { PCPartCatalog.CustomPCRecord } = {}
	for pcId, rec in customPCs do
		if typeof(rec) == "table" and typeof(rec.Id) == "string" and not isCustomPCPlaced(pcId) then
			table.insert(list, rec)
		end
	end
	table.sort(list, function(a, b)
		local na = tonumber(string.match(a.Id, "^pc_(%d+)$")) or 0
		local nb = tonumber(string.match(b.Id, "^pc_(%d+)$")) or 0
		if na ~= nb then
			return na < nb
		end
		return a.Id < b.Id
	end)
	return list
end

local function getPlaceableDisplayInfo(itemId: string?): (string, boolean, boolean)
	if typeof(itemId) ~= "string" then
		return "Item", false, false
	end
	local customPC = PCPartCatalog.GetCustomPC(getCustomPCs(), itemId)
	if customPC then
		return tostring(customPC.Name or itemId), true, false
	end
	local def = ItemCatalog.GetItem(itemId)
	if def then
		return def.Name, false, true
	end
	return itemId, false, false
end

local function setCharacterGhost(enabled: boolean)
	local char = localPlayer.Character
	if not char then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		if enabled then
			savedWalkSpeed = hum.WalkSpeed
			savedJumpPower = hum.JumpPower
			savedUseJumpPower = hum.UseJumpPower
			hum.WalkSpeed = 0
			if savedUseJumpPower then
				hum.JumpPower = 0
			else
				hum.JumpHeight = 0
			end
		else
			hum.WalkSpeed = if savedWalkSpeed > 0 then savedWalkSpeed else 16
			if savedUseJumpPower then
				hum.JumpPower = if savedJumpPower > 0 then savedJumpPower else 50
			else
				hum.JumpHeight = 7.2
			end
		end
	end

	local mod = if enabled then 0.7 else 0
	for _, desc in char:GetDescendants() do
		if desc:IsA("BasePart") or desc:IsA("Decal") then
			desc.LocalTransparencyModifier = mod
		end
	end
end

local function hideActionPill()
	inspectedSlot = nil
	if slotActionPill then
		slotActionPill.Visible = false
	end
end

local function updateStatusPrompt()
	if not statusLabel then
		return
	end
	if assigningWorkerId then
		local worker = getWorkerRecord(assigningWorkerId)
		if worker then
			statusLabel.Text = "ASSIGN " .. worker.Name .. " (Lv." .. tostring(worker.Level) .. "): Tap a highlighted PC"
		else
			statusLabel.Text = "ASSIGN WORKER: Tap a highlighted PC"
		end
	elseif movingFromSlot then
		local itemId = getSlotItem(movingFromSlot)
		local name, _, isServer = getPlaceableDisplayInfo(itemId)
		if isServer then
			statusLabel.Text = "MOVE SERVER: Tap a Green center slot for " .. name
		else
			statusLabel.Text = "MOVE PC: Tap a Cyan side-wall slot for " .. name
		end
	elseif selectedItemId then
		local name, isCustom, isServer = getPlaceableDisplayInfo(selectedItemId)
		local gridMap = if currentState then currentState.GridSlots else nil
		if isServer then
			local def = ItemCatalog.GetItem(selectedItemId)
			local statTxt = if def then def.StatLabel else "Buff"
			statusLabel.Text = "PLACE SERVER: Tap a Green center slot (" .. statTxt .. ")"
		elseif isCustom then
			local bonus = GridConfig.GetGlobalSpeedBonus(gridMap)
			if bonus > 0 then
				statusLabel.Text = "PLACE PC: Tap a Cyan side-wall slot (" .. name .. " • +" .. tostring(math.floor(bonus * 100 + 0.5)) .. "% buff)"
			else
				statusLabel.Text = "PLACE PC: Tap a Cyan side-wall slot for " .. name
			end
		else
			statusLabel.Text = "PLACE: Tap a matching Cyan/Green slot for " .. name
		end
	else
		statusLabel.Text = "BUILD: Pick an item or tap a placed tile"
	end
end

local function spawnPreviewTag(folder: Folder, slotPart: BasePart, labelText: string, colorHex: string?)
	local accentHex = colorHex or "#22C55E"
	local bb = Instance.new("BillboardGui")
	bb.Name = "SynergyPreview_" .. slotPart.Name
	bb.Adornee = slotPart
	bb.AlwaysOnTop = true
	bb.MaxDistance = 70
	bb.Size = UDim2.fromOffset(84, 26)
	bb.StudsOffset = Vector3.new(0, 2.2, 0)
	bb.Parent = folder

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromHex("#141923")
	lbl.BackgroundTransparency = 0.08
	lbl.Font = Enum.Font.GothamBold
	lbl.Text = labelText
	lbl.TextColor3 = Color3.fromHex(accentHex)
	lbl.TextScaled = true
	addCorner(lbl, 8)
	addStroke(lbl, accentHex, 2)
	addTextConstraint(lbl, 11, 16)
	lbl.Parent = bb
end

local function spawnSynergyBeam(folder: Folder, slotA: BasePart, slotB: BasePart, labelText: string)
	local pA = slotA.Position + Vector3.new(0, 1.5, 0)
	local pB = slotB.Position + Vector3.new(0, 1.5, 0)
	local dist = (pB - pA).Magnitude
	if dist < 0.1 then
		return
	end

	local beam = Instance.new("Part")
	beam.Name = "SynergyBeam_" .. slotA.Name .. "_" .. slotB.Name
	beam.Size = Vector3.new(0.22, 0.22, dist)
	beam.CFrame = CFrame.lookAt((pA + pB) * 0.5, pB)
	beam.Color = Color3.fromHex("#22C55E")
	beam.Material = Enum.Material.Neon
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.Parent = folder

	local bb = Instance.new("BillboardGui")
	bb.Name = "LinkBadge"
	bb.Adornee = beam
	bb.AlwaysOnTop = true
	bb.MaxDistance = 70
	bb.Size = UDim2.fromOffset(58, 22)
	bb.StudsOffset = Vector3.new(0, 1.0, 0)
	bb.Parent = beam

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromHex("#141923")
	lbl.Font = Enum.Font.GothamBold
	lbl.Text = labelText
	lbl.TextColor3 = Color3.fromHex("#22C55E")
	lbl.TextScaled = true
	addCorner(lbl, 6)
	addStroke(lbl, "#22C55E", 1)
	addTextConstraint(lbl, 10, 14)
	lbl.Parent = bb
end

local function applyRestingTileVisual(slotPart: BasePart, slotIndex: number)
	local isPC = (GridConfig.GetSlotType(slotIndex) == "PC")
	local skillLevels = if currentState and typeof(currentState.SkillLevels) == "table" then currentState.SkillLevels else nil
	local unlocked = (not isPC) or SkillTreeConfig.IsSlotUnlocked(slotIndex, skillLevels)
	slotPart.Color = Color3.fromHex(if not isPC then "#1F3534" elseif unlocked then "#233044" else "#111622")
	local outline = slotPart:FindFirstChild("TileOutline")
	if outline and outline:IsA("SelectionBox") then
		outline.Color3 = Color3.fromHex(if not isPC then "#39FF88" elseif unlocked then "#38E8FF" else "#475569")
		outline.Transparency = if unlocked then 0.45 else 0.55
		outline.LineThickness = 0.04
	end
	if isPC then
		local tagGui = slotPart:FindFirstChild("SlotTag")
		local tagLbl = if tagGui then tagGui:FindFirstChildOfClass("TextLabel") else nil
		if tagLbl and tagLbl:IsA("TextLabel") then
			tagLbl.Text = if unlocked then "PC" else "LOCKED"
			tagLbl.TextColor3 = Color3.fromHex(if unlocked then "#38E8FF" else "#FF5A5F")
		end
	end
end

local function updateTileHighlights()
	clearSynergyVisuals()

	local plot = getOwnedPlot()
	if not plot then
		return
	end
	local gridSlots = plot:FindFirstChild("GridSlots")
	if not gridSlots then
		return
	end

	local activeItemId = if movingFromSlot then getSlotItem(movingFromSlot) else selectedItemId
	local gridMap = if currentState then currentState.GridSlots else nil
	local workerMap = if currentState then currentState.SlotWorkers else nil
	local workersMap = if currentState then currentState.Workers else nil
	local customPCs = getCustomPCs()
	local overclockMode = if currentState then currentState.OverclockMode else nil
	local brokenSlots = if currentState then currentState.BrokenSlots else nil
	local llmLevel = if currentState then currentState.LLMLevel else nil
	local skillLevels = if currentState then currentState.SkillLevels else nil
	local visualsFolder = if isActive then getVisualsFolder() else nil
	local assignWorker = if isActive and assigningWorkerId then getWorkerRecord(assigningWorkerId) else nil

	for idx = 1, GridConfig.TotalSlots do
		local slotPart = gridSlots:FindFirstChild("Slot_" .. tostring(idx))
		if slotPart and slotPart:IsA("BasePart") then
			local outline = slotPart:FindFirstChild("TileOutline")
			if not isActive then
				applyRestingTileVisual(slotPart, idx)
			elseif assignWorker then
				local placedItemId = getSlotItem(idx)
				local existingWorkerId = getSlotWorker(idx)
				if isSlotPC(placedItemId) then
					local previewRate = GridConfig.PreviewWorkerAutoRate(gridMap, idx, assignWorker.RoleId, assignWorker.Level, customPCs, overclockMode, brokenSlots, llmLevel, skillLevels)
					if existingWorkerId == assignWorker.Id then
						slotPart.Color = Color3.fromHex("#19404F")
						if outline and outline:IsA("SelectionBox") then
							outline.Color3 = Color3.fromHex("#38E8FF")
							outline.Transparency = 0
							outline.LineThickness = 0.09
						end
						if visualsFolder then
							spawnPreviewTag(visualsFolder, slotPart, "CURRENT", "#38E8FF")
						end
					elseif existingWorkerId ~= nil then
						slotPart.Color = Color3.fromHex("#3B331A")
						if outline and outline:IsA("SelectionBox") then
							outline.Color3 = Color3.fromHex("#FFD147")
							outline.Transparency = 0
							outline.LineThickness = 0.1
						end
						if visualsFolder then
							spawnPreviewTag(
								visualsFolder,
								slotPart,
								"REPLACE +" .. ItemCatalog.FormatNumber(previewRate) .. "/s",
								"#FFD147"
							)
						end
					else
						slotPart.Color = Color3.fromHex("#17472A")
						if outline and outline:IsA("SelectionBox") then
							outline.Color3 = Color3.fromHex("#22C55E")
							outline.Transparency = 0
							outline.LineThickness = 0.1
						end
						if visualsFolder then
							spawnPreviewTag(
								visualsFolder,
								slotPart,
								"+" .. ItemCatalog.FormatNumber(previewRate) .. "/s",
								"#22C55E"
							)
						end
					end
				else
					slotPart.Color = Color3.fromHex("#1C2330")
					if outline and outline:IsA("SelectionBox") then
						outline.Color3 = Color3.fromHex("#2B364C")
						outline.Transparency = 0.65
						outline.LineThickness = 0.04
					end
				end
			else
				local occupied = getSlotItem(idx) ~= nil
				local unlocked = SkillTreeConfig.IsSlotUnlocked(idx, skillLevels)
				if movingFromSlot == idx then
					slotPart.Color = Color3.fromHex("#3B331A")
					if outline and outline:IsA("SelectionBox") then
						outline.Color3 = Color3.fromHex("#FFD147")
						outline.Transparency = 0
						outline.LineThickness = 0.1
					end
				elseif occupied then
					slotPart.Color = Color3.fromHex("#3F2329")
					if outline and outline:IsA("SelectionBox") then
						outline.Color3 = Color3.fromHex("#FF5A5F")
						outline.Transparency = 0.15
						outline.LineThickness = 0.06
					end
				elseif not unlocked then
					slotPart.Color = Color3.fromHex("#111622")
					if outline and outline:IsA("SelectionBox") then
						outline.Color3 = Color3.fromHex("#475569")
						outline.Transparency = 0.45
						outline.LineThickness = 0.05
					end
					if visualsFolder then
						spawnPreviewTag(visualsFolder, slotPart, "LOCKED (SKILLS)", "#FF5A5F")
					end
				elseif activeItemId ~= nil then
					if GridConfig.CanSlotAcceptItem(idx, activeItemId, customPCs) and unlocked then
						local isServer = ItemCatalog.IsServer(activeItemId)
						slotPart.Color = Color3.fromHex(if isServer then "#17472A" else "#19404F")
						if outline and outline:IsA("SelectionBox") then
							outline.Color3 = Color3.fromHex(if isServer then "#39FF88" else "#38E8FF")
							outline.Transparency = 0
							outline.LineThickness = 0.09
						end
					else
						slotPart.Color = Color3.fromHex("#1C2330")
						if outline and outline:IsA("SelectionBox") then
							outline.Color3 = Color3.fromHex("#2B364C")
							outline.Transparency = 0.65
							outline.LineThickness = 0.04
						end
					end
				else
					local isPC = (GridConfig.GetSlotType(idx) == "PC")
					slotPart.Color = Color3.fromHex(if isPC then "#223447" else "#1D3834")
					if outline and outline:IsA("SelectionBox") then
						outline.Color3 = Color3.fromHex(if isPC then "#38E8FF" else "#39FF88")
						outline.Transparency = 0.45
						outline.LineThickness = 0.05
					end
				end
			end
		end
	end

	if legendLabel then
		if assignWorker then
			legendLabel.Text = "Green: Empty PC  |  Gold: Replace Worker  |  Cyan: Current"
			legendLabel.TextColor3 = Color3.fromHex("#38E8FF")
		else
			local globalBonus = GridConfig.GetGlobalSpeedBonus(gridMap)
			if globalBonus > 0 then
				legendLabel.Text = "All PCs Buff: +" .. tostring(math.floor(globalBonus * 100 + 0.5)) .. "%  |  Cyan: Empty  |  Gold: Move"
				legendLabel.TextColor3 = Color3.fromHex("#39FF88")
			else
				legendLabel.Text = "Green: Server Slot  |  Cyan: PC Slot  |  Gold: Move"
				legendLabel.TextColor3 = Color3.fromHex("#A9B4C7")
			end
		end
	end

	if isActive and not assignWorker and visualsFolder and gridMap then
		local _, _, activeLinks = GridConfig.ComputeProduction(gridMap, workerMap, workersMap, customPCs, overclockMode, brokenSlots)
		for _, link in activeLinks do
			local slotA = gridSlots:FindFirstChild("Slot_" .. tostring(link.FromSlot))
			if slotA and slotA:IsA("BasePart") then
				if link.FromSlot == link.ToSlot then
					spawnPreviewTag(visualsFolder, slotA, link.Label, "#22C55E")
				else
					local slotB = gridSlots:FindFirstChild("Slot_" .. tostring(link.ToSlot))
					if slotB and slotB:IsA("BasePart") then
						spawnSynergyBeam(visualsFolder, slotA, slotB, link.Label)
					end
				end
			end
		end
	end
end

local function rebuildInventoryStrip()
	if not invScroll then
		return
	end
	for _, ch in invScroll:GetChildren() do
		if ch:IsA("TextButton") then
			ch:Destroy()
		end
	end
	table.clear(cardFrames)

	local inv = if currentState and typeof(currentState.Inventory) == "table" then currentState.Inventory else {}
	local customPCs = getCustomPCs()
	local unplacedPCs = getUnplacedCustomPCs()

	-- Clear selectedItemId if item is no longer placeable
	if selectedItemId then
		local validServer = (inv[selectedItemId] or 0) > 0
		local validCustomPC = PCPartCatalog.GetCustomPC(customPCs, selectedItemId) ~= nil and not isCustomPCPlaced(selectedItemId)
		if not validServer and not validCustomPC then
			selectedItemId = nil
		end
	end

	type StripEntry = {
		Id: string,
		Name: string,
		AccentHex: string,
		IconText: string,
		BadgeText: string,
		BadgeHex: string,
	}

	local stripEntries: { StripEntry } = {}
	for _, rec in unplacedPCs do
		local caseDef = PCPartCatalog.GetPart(rec.Parts.Case)
		local stats = PCPartCatalog.ComputePCStats(rec.Parts)
		table.insert(stripEntries, {
			Id = rec.Id,
			Name = tostring(rec.Name or rec.Id),
			AccentHex = if caseDef then caseDef.AccentHex else "#38E8FF",
			IconText = if caseDef then caseDef.IconText else "PC",
			BadgeText = "+" .. ItemCatalog.FormatNumber(stats.SlopPerClick),
			BadgeHex = "#38E8FF",
		})
	end

	for _, catName in ItemCatalog.Categories do
		for _, def in ItemCatalog.GetByCategory(catName) do
			local count = inv[def.Id] or 0
			if count > 0 then
				table.insert(stripEntries, {
					Id = def.Id,
					Name = def.Name,
					AccentHex = def.AccentHex,
					IconText = def.IconText,
					BadgeText = "x" .. tostring(count),
					BadgeHex = "#39FF88",
				})
			end
		end
	end

	local hasItems = #stripEntries > 0
	invScroll.Visible = hasItems
	emptyBanner.Visible = not hasItems

	for idx, entry in stripEntries do
		local isSel = (selectedItemId == entry.Id)

		local card = Instance.new("TextButton")
		card.Name = "Inv_" .. entry.Id
		card.LayoutOrder = idx
		card.Size = UDim2.fromOffset(84, 84)
		card.BackgroundColor3 = Color3.fromHex("#1E2636")
		card.AutoButtonColor = false
		card.Text = ""
		addCorner(card, 10)
		local stroke = addStroke(card, if isSel then "#38E8FF" else "#2B364C", if isSel then 3 else 2)
		card.Parent = invScroll

		local icon = Instance.new("TextLabel")
		icon.Size = UDim2.fromOffset(40, 34)
		icon.Position = UDim2.new(0.5, -20, 0, 8)
		icon.BackgroundColor3 = Color3.fromHex(entry.AccentHex)
		icon.Font = Enum.Font.GothamBold
		icon.Text = entry.IconText
		icon.TextColor3 = Color3.fromHex("#0F172A")
		icon.TextScaled = true
		addCorner(icon, 8)
		addTextConstraint(icon, 11, 16)
		icon.Parent = card

		local countBadge = Instance.new("TextLabel")
		countBadge.Name = "CountBadge"
		countBadge.AnchorPoint = Vector2.new(1, 0)
		countBadge.Position = UDim2.new(1, -4, 0, 4)
		countBadge.Size = UDim2.fromOffset(30, 20)
		countBadge.BackgroundColor3 = Color3.fromHex(entry.BadgeHex)
		countBadge.Font = Enum.Font.GothamBold
		countBadge.Text = entry.BadgeText
		countBadge.TextColor3 = Color3.fromHex("#0F172A")
		countBadge.TextScaled = true
		addCorner(countBadge, 6)
		addTextConstraint(countBadge, 9, 13)
		countBadge.Parent = card

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.new(0, 4, 1, -34)
		nameLbl.Size = UDim2.new(1, -8, 0, 30)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.TextColor3 = Color3.fromHex("#FFFFFF")
		nameLbl.TextWrapped = true
		nameLbl.TextScaled = true
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.Text = entry.Name
		addTextConstraint(nameLbl, 10, 13)
		nameLbl.Parent = card

		cardFrames[entry.Id] = { Root = card, Stroke = stroke, CountLbl = countBadge }

		card.Activated:Connect(function()
			movingFromSlot = nil
			hideActionPill()
			if selectedItemId == entry.Id then
				selectedItemId = nil
			else
				selectedItemId = entry.Id
			end
			for id, refs in cardFrames do
				local active = (id == selectedItemId)
				refs.Stroke.Color = Color3.fromHex(if active then "#38E8FF" else "#2B364C")
				refs.Stroke.Thickness = if active then 3 else 2
			end
			updateStatusPrompt()
			updateTileHighlights()
		end)
	end

	updateStatusPrompt()
	updateTileHighlights()
end

local function updateActionPillPosition()
	if not inspectedSlot or not slotActionPill or not slotActionPill.Visible then
		return
	end
	local plot = getOwnedPlot()
	local cam = Workspace.CurrentCamera
	if not plot or not cam then
		return
	end
	local gridSlots = plot:FindFirstChild("GridSlots")
	local slotPart = if gridSlots then gridSlots:FindFirstChild("Slot_" .. tostring(inspectedSlot)) else nil
	if not slotPart or not slotPart:IsA("BasePart") then
		return
	end

	local hasWorker = getSlotWorker(inspectedSlot) ~= nil
	local halfW = if hasWorker then 145 else 104
	local screenPos = cam:WorldToScreenPoint(slotPart.Position + Vector3.new(0, 3.5, 0))
	local vp = cam.ViewportSize
	local clampedX = math.clamp(screenPos.X, halfW, math.max(halfW, vp.X - halfW))
	local clampedY = math.clamp(screenPos.Y, 120, math.max(120, vp.Y - 148))

	slotActionPill.Position = UDim2.fromOffset(clampedX, clampedY)
end

local function refreshCameraHint()
	if not cameraHintPill or not cameraHintLabel then
		return
	end
	local isDesktop = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	cameraHintLabel.Text = if isDesktop
		then "W/S or Drag: Move Camera  •  Scroll: Zoom"
		else "Drag Up/Down: Move Camera"
	local stripShown = stripFrame ~= nil and stripFrame.Visible
	cameraHintPill.Position = if stripShown
		then UDim2.new(0.5, 0, 1, -126)
		else UDim2.new(0.5, 0, 1, -16)
end

local function showActionPillForSlot(slotIndex: number)
	local plot = getOwnedPlot()
	local cam = Workspace.CurrentCamera
	if not plot or not cam then
		return
	end
	local gridSlots = plot:FindFirstChild("GridSlots")
	local slotPart = if gridSlots then gridSlots:FindFirstChild("Slot_" .. tostring(slotIndex)) else nil
	if not slotPart or not slotPart:IsA("BasePart") then
		return
	end

	inspectedSlot = slotIndex
	local hasWorker = getSlotWorker(slotIndex) ~= nil
	if hasWorker then
		slotActionPill.Size = UDim2.fromOffset(278, 54)
		moveActionBtn.Position = UDim2.fromOffset(6, 5)
		unassignActionBtn.Visible = true
		storeActionBtn.Position = UDim2.fromOffset(190, 5)
	else
		slotActionPill.Size = UDim2.fromOffset(184, 54)
		moveActionBtn.Position = UDim2.fromOffset(6, 5)
		unassignActionBtn.Visible = false
		storeActionBtn.Position = UDim2.fromOffset(96, 5)
	end

	slotActionPill.Visible = true
	updateActionPillPosition()
end

local function resolveSlotFromTap(screenPos: Vector2): number?
	local plot = getOwnedPlot()
	local cam = Workspace.CurrentCamera
	if not plot or not cam then
		return nil
	end
	local gridSlots = plot:FindFirstChild("GridSlots")
	local placedModels = plot:FindFirstChild("PlacedModels")
	if not gridSlots then
		return nil
	end

	local ray = cam:ScreenPointToRay(screenPos.X, screenPos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local targets: { Instance } = { gridSlots }
	if placedModels then
		table.insert(targets, placedModels)
	end
	params.FilterDescendantsInstances = targets

	local result = Workspace:Raycast(ray.Origin, ray.Direction * 200, params)
	if not result or not result.Instance then
		return nil
	end

	local cur: Instance? = result.Instance
	while cur and cur ~= plot do
		local attr = cur:GetAttribute("SlotIndex")
		if typeof(attr) == "number" and GridConfig.IsValidSlot(attr) then
			return attr
		end
		cur = cur.Parent
	end
	return nil
end

local function openTopDownCamera(plot: Model)
	setCharacterGhost(true)
	BuildCameraRig.Start(plot, updateActionPillPosition)
end

local function applyDoneButtonStyle(isAssignMode: boolean)
	if not doneButton then
		return
	end
	if isAssignMode then
		doneButton.Text = "BACK"
		doneButton.BackgroundColor3 = Color3.fromHex("#1E2636")
		doneButton.TextColor3 = Color3.fromHex("#38E8FF")
		if doneStroke then
			doneStroke.Color = Color3.fromHex("#38E8FF")
		end
	else
		doneButton.Text = "DONE"
		doneButton.BackgroundColor3 = Color3.fromHex("#22C55E")
		doneButton.TextColor3 = Color3.fromHex("#0F172A")
		if doneStroke then
			doneStroke.Color = Color3.fromHex("#FFFFFF")
		end
	end
end

function BuildCameraController.IsActive(): boolean
	return isActive
end

function BuildCameraController.ApplyState(state: { [string]: any })
	if not state or state.Ready ~= true then
		return
	end
	currentState = state
	if isActive then
		if assigningWorkerId then
			if not getWorkerRecord(assigningWorkerId) then
				BuildCameraController.Exit(true)
				return
			end
			updateStatusPrompt()
			updateTileHighlights()
		else
			rebuildInventoryStrip()
		end
	end
end

function BuildCameraController.Enter(preselectItemId: string?)
	if isActive then
		if assigningWorkerId then
			assigningWorkerId = nil
			stripFrame.Visible = true
			applyDoneButtonStyle(false)
			refreshCameraHint()
		end
		if preselectItemId then
			selectedItemId = preselectItemId
		end
		rebuildInventoryStrip()
		return
	end

	local plot = getOwnedPlot()
	if not plot then
		return
	end

	isActive = true
	assigningWorkerId = nil
	movingFromSlot = nil
	hideActionPill()
	stripFrame.Visible = true
	applyDoneButtonStyle(false)
	refreshCameraHint()

	local inv = if currentState and typeof(currentState.Inventory) == "table" then currentState.Inventory else {}
	local customPCs = getCustomPCs()
	local unplacedPCs = getUnplacedCustomPCs()
	if preselectItemId and ((inv[preselectItemId] or 0) > 0 or (PCPartCatalog.GetCustomPC(customPCs, preselectItemId) ~= nil and not isCustomPCPlaced(preselectItemId))) then
		selectedItemId = preselectItemId
	else
		selectedItemId = nil
		if #unplacedPCs > 0 then
			selectedItemId = unplacedPCs[1].Id
		else
			for _, catName in ItemCatalog.Categories do
				for _, def in ItemCatalog.GetByCategory(catName) do
					if (inv[def.Id] or 0) > 0 then
						selectedItemId = def.Id
						break
					end
				end
				if selectedItemId then
					break
				end
			end
		end
	end

	openTopDownCamera(plot)
	overlayGui.Enabled = true
	if callbacks then
		callbacks.OnEnter()
	end
	rebuildInventoryStrip()
end

function BuildCameraController.EnterAssignWorker(workerId: string)
	local worker = getWorkerRecord(workerId)
	local plot = getOwnedPlot()
	if not worker or not plot or not Workspace.CurrentCamera then
		return
	end

	isActive = true
	assigningWorkerId = workerId
	selectedItemId = nil
	movingFromSlot = nil
	hideActionPill()
	stripFrame.Visible = false
	applyDoneButtonStyle(true)
	refreshCameraHint()

	openTopDownCamera(plot)
	overlayGui.Enabled = true
	if callbacks then
		callbacks.OnEnter()
	end
	updateStatusPrompt()
	updateTileHighlights()
end

function BuildCameraController.Exit(skipCancelCallback: boolean?)
	if not isActive then
		return
	end
	local wasAssigning = assigningWorkerId
	isActive = false
	assigningWorkerId = nil
	movingFromSlot = nil
	selectedItemId = nil
	hideActionPill()
	stripFrame.Visible = true
	applyDoneButtonStyle(false)

	BuildCameraRig.Stop()

	setCharacterGhost(false)
	updateTileHighlights()
	overlayGui.Enabled = false

	if callbacks then
		callbacks.OnExit()
		if wasAssigning and not skipCancelCallback and callbacks.OnCancelAssignWorker then
			callbacks.OnCancelAssignWorker(wasAssigning)
		end
	end
end

function BuildCameraController.Toggle()
	if isActive then
		BuildCameraController.Exit(true)
	else
		BuildCameraController.Enter()
	end
end

function BuildCameraController.Init(buildCallbacks: BuildCallbacks)
	callbacks = buildCallbacks

	local existing = playerGui:FindFirstChild("AISlopBuildOverlay")
	if existing then
		existing:Destroy()
	end

	overlayGui = Instance.new("ScreenGui")
	overlayGui.Name = "AISlopBuildOverlay"
	overlayGui.DisplayOrder = 8
	overlayGui.IgnoreGuiInset = false
	overlayGui.ResetOnSpawn = false
	overlayGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	overlayGui.Enabled = false
	overlayGui.Parent = playerGui

	-- Top Status Pill
	local statusPill = Instance.new("Frame")
	statusPill.Name = "StatusPill"
	statusPill.AnchorPoint = Vector2.new(0.5, 0)
	statusPill.Position = UDim2.new(0.5, -56, 0, 12)
	statusPill.Size = UDim2.new(0.62, 0, 0, 44)
	statusPill.BackgroundColor3 = Color3.fromHex("#141923")
	statusPill.BackgroundTransparency = 0.06
	addCorner(statusPill, 10)
	addStroke(statusPill, "#38E8FF", 2)
	statusPill.Parent = overlayGui

	local statusCap = Instance.new("UISizeConstraint")
	statusCap.MaxSize = Vector2.new(400, 48)
	statusCap.MinSize = Vector2.new(180, 40)
	statusCap.Parent = statusPill

	statusLabel = Instance.new("TextLabel")
	statusLabel.Size = UDim2.new(1, -16, 1, -8)
	statusLabel.Position = UDim2.fromOffset(8, 4)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = Enum.Font.GothamBold
	statusLabel.TextColor3 = Color3.fromHex("#FFFFFF")
	statusLabel.TextScaled = true
	statusLabel.Text = "BUILD MODE"
	addTextConstraint(statusLabel, 12, 20)
	statusLabel.Parent = statusPill

	-- Legend Pill
	local legendPill = Instance.new("Frame")
	legendPill.Name = "LegendPill"
	legendPill.AnchorPoint = Vector2.new(0.5, 0)
	legendPill.Position = UDim2.new(0.5, -56, 0, 62)
	legendPill.Size = UDim2.fromOffset(340, 26)
	legendPill.BackgroundColor3 = Color3.fromHex("#141923")
	legendPill.BackgroundTransparency = 0.15
	addCorner(legendPill, 8)
	addStroke(legendPill, "#2B364C", 1)
	legendPill.Parent = overlayGui

	legendLabel = Instance.new("TextLabel")
	legendLabel.Name = "LegendLabel"
	legendLabel.Size = UDim2.fromScale(1, 1)
	legendLabel.BackgroundTransparency = 1
	legendLabel.Font = Enum.Font.GothamMedium
	legendLabel.TextColor3 = Color3.fromHex("#A9B4C7")
	legendLabel.TextScaled = true
	legendLabel.Text = "Green: Assign PC  |  Cyan: Empty  |  Gold: Swap/Move"
	addTextConstraint(legendLabel, 10, 14)
	legendLabel.Parent = legendPill

	-- DONE Button (Top-right safe area)
	doneButton = Instance.new("TextButton")
	doneButton.Name = "DoneButton"
	doneButton.AnchorPoint = Vector2.new(1, 0)
	doneButton.Position = UDim2.new(1, -12, 0, 10)
	doneButton.Size = UDim2.fromOffset(110, 48)
	doneButton.BackgroundColor3 = Color3.fromHex("#22C55E")
	doneButton.Font = Enum.Font.GothamBold
	doneButton.TextColor3 = Color3.fromHex("#0F172A")
	doneButton.TextScaled = true
	doneButton.Text = "DONE"
	addCorner(doneButton, 10)
	doneStroke = addStroke(doneButton, "#FFFFFF", 2)
	addTextConstraint(doneButton, 15, 22)
	doneButton.Parent = overlayGui

	-- Bottom Camera Hint Pill
	cameraHintPill = Instance.new("Frame")
	cameraHintPill.Name = "CameraHintPill"
	cameraHintPill.AnchorPoint = Vector2.new(0.5, 1)
	cameraHintPill.Position = UDim2.new(0.5, 0, 1, -126)
	cameraHintPill.Size = UDim2.fromOffset(330, 22)
	cameraHintPill.BackgroundColor3 = Color3.fromHex("#141923")
	cameraHintPill.BackgroundTransparency = 0.2
	addCorner(cameraHintPill, 7)
	addStroke(cameraHintPill, "#2B364C", 1)
	cameraHintPill.Parent = overlayGui

	cameraHintLabel = Instance.new("TextLabel")
	cameraHintLabel.Name = "CameraHintLabel"
	cameraHintLabel.Size = UDim2.new(1, -12, 1, 0)
	cameraHintLabel.Position = UDim2.fromOffset(6, 0)
	cameraHintLabel.BackgroundTransparency = 1
	cameraHintLabel.Font = Enum.Font.GothamMedium
	cameraHintLabel.TextColor3 = Color3.fromHex("#A9B4C7")
	cameraHintLabel.TextScaled = true
	cameraHintLabel.Text = "W/S or Drag: Move Camera  •  Scroll: Zoom"
	addTextConstraint(cameraHintLabel, 9, 13)
	cameraHintLabel.Parent = cameraHintPill

	refreshCameraHint()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshCameraHint)

	-- Bottom Horizontal Inventory Strip
	stripFrame = Instance.new("Frame")
	stripFrame.Name = "InventoryStrip"
	stripFrame.AnchorPoint = Vector2.new(0.5, 1)
	stripFrame.Position = UDim2.new(0.5, 0, 1, -12)
	stripFrame.Size = UDim2.new(0.94, 0, 0, 108)
	stripFrame.BackgroundColor3 = Color3.fromHex("#141923")
	stripFrame.BackgroundTransparency = 0.06
	stripFrame.Active = true
	addCorner(stripFrame, 12)
	addStroke(stripFrame, "#2B364C", 2)
	stripFrame.Parent = overlayGui

	local stripCap = Instance.new("UISizeConstraint")
	stripCap.MaxSize = Vector2.new(680, 112)
	stripCap.Parent = stripFrame

	invScroll = Instance.new("ScrollingFrame")
	invScroll.Name = "ItemsScroll"
	invScroll.Position = UDim2.fromOffset(10, 10)
	invScroll.Size = UDim2.new(1, -20, 1, -20)
	invScroll.BackgroundTransparency = 1
	invScroll.BorderSizePixel = 0
	invScroll.ScrollBarThickness = 5
	invScroll.ScrollingDirection = Enum.ScrollingDirection.X
	invScroll.AutomaticCanvasSize = Enum.AutomaticSize.X
	invScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	invScroll.Parent = stripFrame

	local listLayout = Instance.new("UIListLayout")
	listLayout.FillDirection = Enum.FillDirection.Horizontal
	listLayout.Padding = UDim.new(0, 10)
	listLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	listLayout.Parent = invScroll

	-- Empty Inventory Banner
	emptyBanner = Instance.new("Frame")
	emptyBanner.Name = "EmptyBanner"
	emptyBanner.Size = UDim2.fromScale(1, 1)
	emptyBanner.BackgroundTransparency = 1
	emptyBanner.Visible = false
	emptyBanner.Parent = stripFrame

	local emptyTxt = Instance.new("TextLabel")
	emptyTxt.Position = UDim2.new(0.05, 0, 0.5, -22)
	emptyTxt.Size = UDim2.new(0.9, 0, 0, 44)
	emptyTxt.BackgroundTransparency = 1
	emptyTxt.Font = Enum.Font.GothamBold
	emptyTxt.TextColor3 = Color3.fromHex("#A9B4C7")
	emptyTxt.TextScaled = true
	emptyTxt.TextWrapped = true
	emptyTxt.Text = "Nothing to place — Build PCs in Workstation or buy Servers at Town Hub"
	addTextConstraint(emptyTxt, 13, 20)
	emptyTxt.Parent = emptyBanner

	-- Floating Move / Store Pill for Occupied Tiles
	slotActionPill = Instance.new("Frame")
	slotActionPill.Name = "SlotActionPill"
	slotActionPill.AnchorPoint = Vector2.new(0.5, 0.5)
	slotActionPill.Size = UDim2.fromOffset(184, 54)
	slotActionPill.BackgroundColor3 = Color3.fromHex("#141923")
	slotActionPill.Active = true
	slotActionPill.Visible = false
	addCorner(slotActionPill, 10)
	addStroke(slotActionPill, "#38E8FF", 2)
	slotActionPill.Parent = overlayGui

	moveActionBtn = Instance.new("TextButton")
	moveActionBtn.Name = "MoveButton"
	moveActionBtn.Position = UDim2.fromOffset(6, 5)
	moveActionBtn.Size = UDim2.fromOffset(82, 44)
	moveActionBtn.BackgroundColor3 = Color3.fromHex("#38E8FF")
	moveActionBtn.Font = Enum.Font.GothamBold
	moveActionBtn.TextColor3 = Color3.fromHex("#0F172A")
	moveActionBtn.TextScaled = true
	moveActionBtn.Text = "Move"
	addCorner(moveActionBtn, 8)
	addTextConstraint(moveActionBtn, 14, 18)
	moveActionBtn.Parent = slotActionPill

	unassignActionBtn = Instance.new("TextButton")
	unassignActionBtn.Name = "UnassignButton"
	unassignActionBtn.Position = UDim2.fromOffset(94, 5)
	unassignActionBtn.Size = UDim2.fromOffset(90, 44)
	unassignActionBtn.BackgroundColor3 = Color3.fromHex("#FFD147")
	unassignActionBtn.Font = Enum.Font.GothamBold
	unassignActionBtn.TextColor3 = Color3.fromHex("#0F172A")
	unassignActionBtn.TextScaled = true
	unassignActionBtn.Text = "Unassign"
	unassignActionBtn.Visible = false
	addCorner(unassignActionBtn, 8)
	addTextConstraint(unassignActionBtn, 13, 17)
	unassignActionBtn.Parent = slotActionPill

	storeActionBtn = Instance.new("TextButton")
	storeActionBtn.Name = "StoreButton"
	storeActionBtn.Position = UDim2.fromOffset(96, 5)
	storeActionBtn.Size = UDim2.fromOffset(82, 44)
	storeActionBtn.BackgroundColor3 = Color3.fromHex("#FF5A5F")
	storeActionBtn.Font = Enum.Font.GothamBold
	storeActionBtn.TextColor3 = Color3.fromHex("#FFFFFF")
	storeActionBtn.TextScaled = true
	storeActionBtn.Text = "Store"
	addCorner(storeActionBtn, 8)
	addTextConstraint(storeActionBtn, 14, 18)
	storeActionBtn.Parent = slotActionPill

	doneButton.Activated:Connect(function()
		BuildCameraController.Exit(false)
	end)

	moveActionBtn.Activated:Connect(function()
		if inspectedSlot then
			movingFromSlot = inspectedSlot
			selectedItemId = nil
			hideActionPill()
			rebuildInventoryStrip()
		end
	end)

	storeActionBtn.Activated:Connect(function()
		local targetSlot = inspectedSlot
		if not targetSlot or busy or not callbacks then
			return
		end
		busy = true
		hideActionPill()
		callbacks.OnStoreItem(targetSlot)
		busy = false
	end)

	unassignActionBtn.Activated:Connect(function()
		local targetSlot = inspectedSlot
		if not targetSlot or busy or not callbacks then
			return
		end
		busy = true
		hideActionPill()
		callbacks.OnUnassignWorker(targetSlot)
		busy = false
	end)

	local function handleTileTap(screenPos: Vector2)
		if not isActive or busy then
			return
		end
		local slotIndex = resolveSlotFromTap(screenPos)
		if assigningWorkerId then
			hideActionPill()
			if not slotIndex or not callbacks then
				return
			end
			local targetWorkerId = assigningWorkerId
			local itemId = getSlotItem(slotIndex)
			if not isSlotPC(itemId) or getSlotWorker(slotIndex) == targetWorkerId then
				updateStatusPrompt()
				return
			end
			busy = true
			local res = callbacks.OnAssignWorker(targetWorkerId, slotIndex)
			busy = false
			if res and res.Success then
				BuildCameraController.Exit(true)
			else
				updateStatusPrompt()
				updateTileHighlights()
			end
			return
		end

		if not slotIndex then
			hideActionPill()
			return
		end

		local occupied = getSlotItem(slotIndex) ~= nil

		if movingFromSlot then
			if not occupied and callbacks then
				busy = true
				local src = movingFromSlot
				movingFromSlot = nil
				local res = callbacks.OnMoveItem(src, slotIndex)
				busy = false
				if not res or not res.Success then
					updateStatusPrompt()
					updateTileHighlights()
				end
			elseif slotIndex == movingFromSlot then
				movingFromSlot = nil
				updateStatusPrompt()
				updateTileHighlights()
			else
				movingFromSlot = nil
				showActionPillForSlot(slotIndex)
				updateStatusPrompt()
				updateTileHighlights()
			end
			return
		end

		if occupied then
			selectedItemId = nil
			showActionPillForSlot(slotIndex)
			rebuildInventoryStrip()
			return
		end

		hideActionPill()
		local skillLevels = if currentState and typeof(currentState.SkillLevels) == "table" then currentState.SkillLevels else nil
		if not selectedItemId and not SkillTreeConfig.IsSlotUnlocked(slotIndex, skillLevels) then
			statusLabel.Text = string.format(
				"Slot locked — unlock PC Slots Lv.%d in SKILLS [K]!",
				SkillTreeConfig.GetRequiredPCSlotLevel(slotIndex)
			)
			return
		end
		if selectedItemId and callbacks then
			busy = true
			callbacks.OnPlaceItem(selectedItemId, slotIndex)
			busy = false
		else
			updateStatusPrompt()
		end
	end

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if not isActive or busy then
			return
		end
		BuildCameraRig.HandleInputBegan(input, gameProcessed)
	end)

	UserInputService.InputChanged:Connect(function(input: InputObject, gameProcessed: boolean)
		if not isActive then
			return
		end
		BuildCameraRig.HandleInputChanged(input, gameProcessed)
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if not isActive or busy then
			return
		end
		local isTap, tapPos = BuildCameraRig.HandleInputEnded(input)
		if isTap and tapPos then
			handleTileTap(tapPos)
		end
	end)
end

return BuildCameraController