--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SkillTreeConfig = require(Shared:WaitForChild("SkillTreeConfig"))

local SkillTreeGraphView = {}

type EdgeRef = {
	FromId: string,
	ToId: string,
	Line: Frame,
}

type NodeRef = {
	Def: SkillTreeConfig.SkillNodeDef,
	Button: TextButton,
	Scale: UIScale,
	Stroke: UIStroke,
	IconBadge: TextLabel,
	NameLabel: TextLabel,
	StatusPill: TextLabel,
}

local canvasRef: Frame? = nil
local scrollRef: ScrollingFrame? = nil
local contentRef: Frame? = nil
local edgeRefs: { EdgeRef } = {}
local nodeRefs: { [string]: NodeRef } = {}
local lastState: { [string]: any }? = nil
local lastSelectedId: string = "money_mult"

local GRAPH_CONTENT_HEIGHT = 620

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

local function layoutCanvasElements()
	local content = contentRef
	if not content then
		return
	end
	local size = content.AbsoluteSize
	if size.X <= 10 or size.Y <= 10 then
		return
	end

	local nodeScale = math.clamp(size.X / 350, 0.72, 1.0)
	for _, ref in nodeRefs do
		ref.Scale.Scale = nodeScale
	end

	for _, edge in edgeRefs do
		local fromDef = SkillTreeConfig.GetNode(edge.FromId)
		local toDef = SkillTreeConfig.GetNode(edge.ToId)
		if fromDef and toDef then
			local p1 = Vector2.new(fromDef.PosX * size.X, fromDef.PosY * size.Y)
			local p2 = Vector2.new(toDef.PosX * size.X, toDef.PosY * size.Y)
			local diff = p2 - p1
			local mid = (p1 + p2) * 0.5
			local len = math.max(4, diff.Magnitude)
			local angle = math.deg(math.atan2(diff.Y, diff.X))
			edge.Line.Position = UDim2.fromOffset(mid.X, mid.Y)
			edge.Line.Size = UDim2.fromOffset(len, 3)
			edge.Line.Rotation = angle
		end
	end
end

function SkillTreeGraphView.ResetScroll()
	if scrollRef then
		scrollRef.CanvasPosition = Vector2.zero
	end
end

function SkillTreeGraphView.Create(canvas: Frame, onSelectNode: (nodeId: string) -> ())
	canvasRef = canvas
	table.clear(edgeRefs)
	table.clear(nodeRefs)

	for _, child in canvas:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "GraphScroll"
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = Color3.fromHex("#39FF88")
	scroll.CanvasSize = UDim2.new(0, 0, 0, GRAPH_CONTENT_HEIGHT)
	scroll.Parent = canvas
	scrollRef = scroll

	local content = Instance.new("Frame")
	content.Name = "GraphContent"
	content.Size = UDim2.new(1, -8, 0, GRAPH_CONTENT_HEIGHT)
	content.BackgroundTransparency = 1
	content.Parent = scroll
	contentRef = content

	for _, edge in SkillTreeConfig.Edges do
		local line = Instance.new("Frame")
		line.Name = "Edge_" .. edge.From .. "_" .. edge.To
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Position = UDim2.fromScale(0.5, 0.5)
		line.Size = UDim2.fromOffset(40, 3)
		line.BackgroundColor3 = Color3.fromHex("#2B364C")
		line.BorderSizePixel = 0
		line.ZIndex = 1
		addCorner(line, 2)
		line.Parent = content

		table.insert(edgeRefs, {
			FromId = edge.From,
			ToId = edge.To,
			Line = line,
		})
	end

	for _, nodeId in SkillTreeConfig.NodeOrder do
		local def = SkillTreeConfig.Nodes[nodeId]
		if def then
			local btn = Instance.new("TextButton")
			btn.Name = "Node_" .. def.Id
			btn.AnchorPoint = Vector2.new(0.5, 0.5)
			btn.Position = UDim2.fromScale(def.PosX, def.PosY)
			btn.Size = UDim2.fromOffset(92, 64)
			btn.BackgroundColor3 = Color3.fromHex("#141C2B")
			btn.AutoButtonColor = false
			btn.Text = ""
			btn.ZIndex = 3
			addCorner(btn, 10)
			local stroke = addStroke(btn, "#2B364C", 1.8)
			btn.Parent = content

			local scale = Instance.new("UIScale")
			scale.Scale = 1
			scale.Parent = btn

			local pad = Instance.new("UIPadding")
			pad.PaddingTop = UDim.new(0, 5)
			pad.PaddingBottom = UDim.new(0, 5)
			pad.PaddingLeft = UDim.new(0, 6)
			pad.PaddingRight = UDim.new(0, 6)
			pad.Parent = btn

			local iconBadge = Instance.new("TextLabel")
			iconBadge.Name = "IconBadge"
			iconBadge.Size = UDim2.fromOffset(22, 18)
			iconBadge.BackgroundColor3 = Color3.fromHex(def.AccentHex)
			iconBadge.Font = Enum.Font.GothamBlack
			iconBadge.Text = def.IconText
			iconBadge.TextColor3 = Color3.fromHex("#0F172A")
			iconBadge.TextScaled = true
			iconBadge.ZIndex = 4
			addCorner(iconBadge, 5)
			addTextConstraint(iconBadge, 8, 12)
			iconBadge.Parent = btn

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Name = "ShortName"
			nameLbl.Position = UDim2.fromOffset(0, 21)
			nameLbl.Size = UDim2.new(1, 0, 0, 17)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Font = Enum.Font.GothamBold
			nameLbl.Text = def.ShortName
			nameLbl.TextColor3 = Color3.fromHex("#FFFFFF")
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
			nameLbl.TextScaled = true
			nameLbl.ZIndex = 4
			addTextConstraint(nameLbl, 9, 13)
			nameLbl.Parent = btn

			local statusPill = Instance.new("TextLabel")
			statusPill.Name = "StatusPill"
			statusPill.AnchorPoint = Vector2.new(0, 1)
			statusPill.Position = UDim2.new(0, 0, 1, 0)
			statusPill.Size = UDim2.new(1, 0, 0, 17)
			statusPill.BackgroundColor3 = Color3.fromHex("#0F1520")
			statusPill.Font = Enum.Font.GothamBold
			statusPill.Text = "Lv.0"
			statusPill.TextColor3 = Color3.fromHex("#A9B4C7")
			statusPill.TextScaled = true
			statusPill.ZIndex = 4
			addCorner(statusPill, 5)
			addTextConstraint(statusPill, 8, 11)
			statusPill.Parent = btn

			nodeRefs[def.Id] = {
				Def = def,
				Button = btn,
				Scale = scale,
				Stroke = stroke,
				IconBadge = iconBadge,
				NameLabel = nameLbl,
				StatusPill = statusPill,
			}

			btn.Activated:Connect(function()
				onSelectNode(def.Id)
			end)
		end
	end

	content:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutCanvasElements)
	task.defer(layoutCanvasElements)
end

function SkillTreeGraphView.Update(state: { [string]: any }?, selectedNodeId: string)
	lastState = state
	lastSelectedId = selectedNodeId
	local skillLevels = if state and typeof(state.SkillLevels) == "table" then state.SkillLevels else nil

	for _, edge in edgeRefs do
		local toDef = SkillTreeConfig.GetNode(edge.ToId)
		local fromLevel = SkillTreeConfig.GetLevel(skillLevels, edge.FromId)
		local reqMet = if toDef then SkillTreeConfig.AreRequirementsMet(skillLevels, edge.ToId) else false
		local toLevel = SkillTreeConfig.GetLevel(skillLevels, edge.ToId)

		if toDef and toDef.IsComingSoon then
			edge.Line.BackgroundColor3 = Color3.fromHex("#334155")
			edge.Line.BackgroundTransparency = 0.45
		elseif toLevel > 0 then
			edge.Line.BackgroundColor3 = Color3.fromHex(toDef.AccentHex)
			edge.Line.BackgroundTransparency = 0.05
		elseif reqMet and fromLevel > 0 then
			edge.Line.BackgroundColor3 = Color3.fromHex("#475569")
			edge.Line.BackgroundTransparency = 0.1
		else
			edge.Line.BackgroundColor3 = Color3.fromHex("#1E293B")
			edge.Line.BackgroundTransparency = 0.35
		end
	end

	for nodeId, ref in nodeRefs do
		local def = ref.Def
		local curLvl = SkillTreeConfig.GetLevel(skillLevels, nodeId)
		local reqMet = SkillTreeConfig.AreRequirementsMet(skillLevels, nodeId)
		local isSelected = (nodeId == selectedNodeId)

		if def.IsComingSoon then
			ref.Button.BackgroundColor3 = Color3.fromHex("#121726")
			ref.IconBadge.BackgroundColor3 = Color3.fromHex("#475569")
			ref.IconBadge.TextColor3 = Color3.fromHex("#E2E8F0")
			ref.NameLabel.TextColor3 = Color3.fromHex("#94A3B8")
			ref.StatusPill.Text = def.ComingSoonTag or "SOON"
			ref.StatusPill.BackgroundColor3 = Color3.fromHex("#1F2437")
			ref.StatusPill.TextColor3 = Color3.fromHex(def.AccentHex)
			ref.Stroke.Color = if isSelected then Color3.fromHex("#FFFFFF") else Color3.fromHex("#475569")
			ref.Stroke.Thickness = if isSelected then 2.8 else 1.5
		elseif def.IsRoot then
			ref.Button.BackgroundColor3 = Color3.fromHex("#132A38")
			ref.IconBadge.BackgroundColor3 = Color3.fromHex(def.AccentHex)
			ref.IconBadge.TextColor3 = Color3.fromHex("#0F172A")
			ref.NameLabel.TextColor3 = Color3.fromHex("#FFFFFF")
			ref.StatusPill.Text = "ACTIVE"
			ref.StatusPill.BackgroundColor3 = Color3.fromHex("#0F1E2B")
			ref.StatusPill.TextColor3 = Color3.fromHex("#38E8FF")
			ref.Stroke.Color = if isSelected then Color3.fromHex("#FFFFFF") else Color3.fromHex(def.AccentHex)
			ref.Stroke.Thickness = if isSelected then 2.8 else 2.0
		elseif curLvl >= def.MaxLevel then
			ref.Button.BackgroundColor3 = Color3.fromHex("#182534")
			ref.IconBadge.BackgroundColor3 = Color3.fromHex(def.AccentHex)
			ref.IconBadge.TextColor3 = Color3.fromHex("#0F172A")
			ref.NameLabel.TextColor3 = Color3.fromHex("#FFFFFF")
			ref.StatusPill.Text = string.format("MAX (%d)", def.MaxLevel)
			ref.StatusPill.BackgroundColor3 = Color3.fromHex(def.AccentHex)
			ref.StatusPill.TextColor3 = Color3.fromHex("#0F172A")
			ref.Stroke.Color = if isSelected then Color3.fromHex("#FFFFFF") else Color3.fromHex(def.AccentHex)
			ref.Stroke.Thickness = if isSelected then 2.8 else 2.2
		elseif curLvl > 0 then
			ref.Button.BackgroundColor3 = Color3.fromHex("#182334")
			ref.IconBadge.BackgroundColor3 = Color3.fromHex(def.AccentHex)
			ref.IconBadge.TextColor3 = Color3.fromHex("#0F172A")
			ref.NameLabel.TextColor3 = Color3.fromHex("#FFFFFF")
			ref.StatusPill.Text = string.format("Lv.%d/%d", curLvl, def.MaxLevel)
			ref.StatusPill.BackgroundColor3 = Color3.fromHex("#101826")
			ref.StatusPill.TextColor3 = Color3.fromHex(def.AccentHex)
			ref.Stroke.Color = if isSelected then Color3.fromHex("#FFFFFF") else Color3.fromHex(def.AccentHex)
			ref.Stroke.Thickness = if isSelected then 2.8 else 2.0
		elseif reqMet then
			ref.Button.BackgroundColor3 = Color3.fromHex("#161E2E")
			ref.IconBadge.BackgroundColor3 = Color3.fromHex(def.AccentHex)
			ref.IconBadge.TextColor3 = Color3.fromHex("#0F172A")
			ref.NameLabel.TextColor3 = Color3.fromHex("#FFFFFF")
			ref.StatusPill.Text = string.format("Lv.0/%d", def.MaxLevel)
			ref.StatusPill.BackgroundColor3 = Color3.fromHex("#0F1520")
			ref.StatusPill.TextColor3 = Color3.fromHex("#E2E8F0")
			ref.Stroke.Color = if isSelected then Color3.fromHex("#FFFFFF") else Color3.fromHex("#64748B")
			ref.Stroke.Thickness = if isSelected then 2.8 else 1.8
		else
			ref.Button.BackgroundColor3 = Color3.fromHex("#101521")
			ref.IconBadge.BackgroundColor3 = Color3.fromHex("#334155")
			ref.IconBadge.TextColor3 = Color3.fromHex("#94A3B8")
			ref.NameLabel.TextColor3 = Color3.fromHex("#64748B")
			ref.StatusPill.Text = "LOCKED"
			ref.StatusPill.BackgroundColor3 = Color3.fromHex("#0B1018")
			ref.StatusPill.TextColor3 = Color3.fromHex("#FF5A5F")
			ref.Stroke.Color = if isSelected then Color3.fromHex("#FFFFFF") else Color3.fromHex("#2B364C")
			ref.Stroke.Thickness = if isSelected then 2.8 else 1.5
		end
	end

	task.defer(layoutCanvasElements)
end

return SkillTreeGraphView
