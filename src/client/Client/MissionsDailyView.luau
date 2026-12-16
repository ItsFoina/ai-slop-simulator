--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local QuestConfig = require(Shared:WaitForChild("QuestConfig"))

local MissionsDailyView = {}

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

local function createProgressBar(parent: Instance, posY: number, widthScale: number, ratio: number, fillHex: string)
	local track = Instance.new("Frame")
	track.Name = "ProgressTrack"
	track.Position = UDim2.fromOffset(0, posY)
	track.Size = UDim2.new(widthScale, 0, 0, 9)
	track.BackgroundColor3 = Color3.fromHex("#141923")
	track.BorderSizePixel = 0
	addCorner(track, 5)
	track.Parent = parent

	local fill = Instance.new("Frame")
	fill.Name = "ProgressFill"
	fill.Size = UDim2.new(math.clamp(ratio, 0, 1), 0, 1, 0)
	fill.BackgroundColor3 = Color3.fromHex(fillHex)
	fill.BorderSizePixel = 0
	addCorner(fill, 5)
	fill.Parent = track
end

local function createStatusPill(parent: Instance, text: string, bgHex: string, textHex: string, strokeHex: string)
	local pill = Instance.new("TextLabel")
	pill.Name = "StatusPill"
	pill.AnchorPoint = Vector2.new(1, 0.5)
	pill.Position = UDim2.new(1, 0, 0.5, 0)
	pill.Size = UDim2.fromOffset(122, 36)
	pill.BackgroundColor3 = Color3.fromHex(bgHex)
	pill.Font = Enum.Font.GothamBold
	pill.Text = text
	pill.TextColor3 = Color3.fromHex(textHex)
	pill.TextScaled = true
	addCorner(pill, 8)
	addStroke(pill, strokeHex, 1.2)
	addTextConstraint(pill, 9, 13)
	pill.Parent = parent
end

local function createClaimButton(parent: Instance, text: string, onActivated: () -> ())
	local btn = Instance.new("TextButton")
	btn.Name = "ClaimButton"
	btn.AnchorPoint = Vector2.new(1, 0.5)
	btn.Position = UDim2.new(1, 0, 0.5, 0)
	btn.Size = UDim2.fromOffset(122, 36)
	btn.BackgroundColor3 = Color3.fromHex("#39FF88")
	btn.AutoButtonColor = false
	btn.Font = Enum.Font.GothamBlack
	btn.Text = text
	btn.TextColor3 = Color3.fromHex("#0F172A")
	btn.TextScaled = true
	addCorner(btn, 8)
	addStroke(btn, "#FFFFFF", 1.2)
	addTextConstraint(btn, 10, 14)
	btn.Parent = parent
	btn.Activated:Connect(onActivated)
end

function MissionsDailyView.Render(
	container: ScrollingFrame,
	dailyData: { [string]: any }?,
	onClaimQuest: (questId: string) -> ()
)
	for _, ch in container:GetChildren() do
		if ch:IsA("Frame") then
			ch:Destroy()
		end
	end

	if not dailyData then
		return
	end

	local completedCount = tonumber(dailyData.CompletedCount) or 0
	local totalCount = math.max(1, tonumber(dailyData.TotalCount) or 3)
	local allClearReady = (dailyData.AllClearReady == true)
	local allClearClaimed = (dailyData.AllClearClaimed == true)

	local bonusCard = Instance.new("Frame")
	bonusCard.Name = "DailyBonusCard"
	bonusCard.LayoutOrder = 0
	bonusCard.Size = UDim2.new(1, 0, 0, 84)
	bonusCard.BackgroundColor3 = if allClearReady then Color3.fromHex("#1F2A3E") else Color3.fromHex("#1A2232")
	addCorner(bonusCard, 12)
	addStroke(
		bonusCard,
		if allClearReady then "#39FF88" elseif allClearClaimed then "#22C55E" else "#FF9F1C",
		if allClearReady then 2 else 1.5
	)
	bonusCard.Parent = container

	local bPad = Instance.new("UIPadding")
	bPad.PaddingTop = UDim.new(0, 8)
	bPad.PaddingBottom = UDim.new(0, 8)
	bPad.PaddingLeft = UDim.new(0, 12)
	bPad.PaddingRight = UDim.new(0, 12)
	bPad.Parent = bonusCard

	local bInfo = Instance.new("Frame")
	bInfo.Name = "Info"
	bInfo.Size = UDim2.new(1, -132, 1, 0)
	bInfo.BackgroundTransparency = 1
	bInfo.Parent = bonusCard

	local bTitle = Instance.new("TextLabel")
	bTitle.Name = "TitleLabel"
	bTitle.Size = UDim2.new(1, 0, 0, 22)
	bTitle.BackgroundTransparency = 1
	bTitle.Font = Enum.Font.GothamBlack
	bTitle.Text = string.format("DAILY ALL-CLEAR BONUS (%d/%d)", completedCount, totalCount)
	bTitle.TextColor3 = Color3.fromHex("#FF9F1C")
	bTitle.TextXAlignment = Enum.TextXAlignment.Left
	bTitle.TextScaled = true
	addTextConstraint(bTitle, 11, 16)
	bTitle.Parent = bInfo

	createProgressBar(
		bInfo,
		26,
		1,
		completedCount / totalCount,
		if completedCount >= totalCount then "#39FF88" else "#FF9F1C"
	)

	local bonusParts: { string } = { tostring(dailyData.AllClearCashText or "+20K Cash") }
	if typeof(dailyData.AllClearPotions) == "table" then
		for _, potTxt in dailyData.AllClearPotions do
			table.insert(bonusParts, tostring(potTxt))
		end
	end

	local bReward = Instance.new("TextLabel")
	bReward.Name = "RewardLabel"
	bReward.Position = UDim2.fromOffset(0, 40)
	bReward.Size = UDim2.new(1, 0, 0, 24)
	bReward.BackgroundTransparency = 1
	bReward.Font = Enum.Font.GothamBold
	bReward.Text = table.concat(bonusParts, "  •  ")
	bReward.TextColor3 = Color3.fromHex("#FFD147")
	bReward.TextXAlignment = Enum.TextXAlignment.Left
	bReward.TextTruncate = Enum.TextTruncate.AtEnd
	bReward.TextScaled = true
	addTextConstraint(bReward, 10, 13)
	bReward.Parent = bInfo

	if allClearReady then
		createClaimButton(bonusCard, "CLAIM BONUS", function()
			onClaimQuest(QuestConfig.AllClearId)
		end)
	elseif allClearClaimed then
		createStatusPill(bonusCard, "CLAIMED", "#17472A", "#39FF88", "#22C55E")
	else
		createStatusPill(bonusCard, string.format("%d/%d DONE", completedCount, totalCount), "#141923", "#94A3B8", "#2B364C")
	end

	local quests = if typeof(dailyData.Quests) == "table" then dailyData.Quests else {}
	for idx, q in quests do
		local qId = tostring(q.Id or ("q_" .. tostring(idx)))
		local prog = tonumber(q.Progress) or 0
		local target = math.max(1, tonumber(q.Target) or 1)
		local canClaim = (q.CanClaim == true)
		local isClaimed = (q.Claimed == true)
		local isCompleted = (q.Completed == true)
		local accentHex = tostring(q.AccentHex or "#38E8FF")

		local card = Instance.new("Frame")
		card.Name = "QuestCard_" .. qId
		card.LayoutOrder = idx
		card.Size = UDim2.new(1, 0, 0, 92)
		card.BackgroundColor3 = if canClaim then Color3.fromHex("#1F2A3E") else Color3.fromHex("#1A2232")
		addCorner(card, 12)
		addStroke(card, if canClaim then "#39FF88" elseif isClaimed then "#22C55E" else accentHex, if canClaim then 2 else 1.2)
		card.Parent = container

		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, 8)
		pad.PaddingBottom = UDim.new(0, 8)
		pad.PaddingLeft = UDim.new(0, 12)
		pad.PaddingRight = UDim.new(0, 12)
		pad.Parent = card

		local info = Instance.new("Frame")
		info.Name = "Info"
		info.Size = UDim2.new(1, -132, 1, 0)
		info.BackgroundTransparency = 1
		info.Parent = card

		local qTitle = Instance.new("TextLabel")
		qTitle.Name = "TitleLabel"
		qTitle.Size = UDim2.new(0.7, 0, 0, 20)
		qTitle.BackgroundTransparency = 1
		qTitle.Font = Enum.Font.GothamBlack
		qTitle.Text = tostring(q.Title or "Daily Quest")
		qTitle.TextColor3 = Color3.fromHex("#FFFFFF")
		qTitle.TextXAlignment = Enum.TextXAlignment.Left
		qTitle.TextTruncate = Enum.TextTruncate.AtEnd
		qTitle.TextScaled = true
		addTextConstraint(qTitle, 11, 16)
		qTitle.Parent = info

		local qCount = Instance.new("TextLabel")
		qCount.Name = "CountLabel"
		qCount.AnchorPoint = Vector2.new(1, 0)
		qCount.Position = UDim2.new(1, 0, 0, 0)
		qCount.Size = UDim2.new(0.28, 0, 0, 20)
		qCount.BackgroundTransparency = 1
		qCount.Font = Enum.Font.GothamBold
		qCount.Text = string.format("%d/%d", prog, target)
		qCount.TextColor3 = if isCompleted then Color3.fromHex("#39FF88") else Color3.fromHex(accentHex)
		qCount.TextXAlignment = Enum.TextXAlignment.Right
		qCount.TextScaled = true
		addTextConstraint(qCount, 10, 14)
		qCount.Parent = info

		local qDesc = Instance.new("TextLabel")
		qDesc.Name = "DescLabel"
		qDesc.Position = UDim2.fromOffset(0, 20)
		qDesc.Size = UDim2.new(1, 0, 0, 18)
		qDesc.BackgroundTransparency = 1
		qDesc.Font = Enum.Font.GothamMedium
		qDesc.Text = tostring(q.Description or "")
		qDesc.TextColor3 = Color3.fromHex("#CBD5E1")
		qDesc.TextXAlignment = Enum.TextXAlignment.Left
		qDesc.TextTruncate = Enum.TextTruncate.AtEnd
		qDesc.TextScaled = true
		addTextConstraint(qDesc, 9, 13)
		qDesc.Parent = info

		createProgressBar(info, 42, 1, prog / target, if isCompleted then "#39FF88" else accentHex)

		local rewardText = tostring(q.ScaledCashText or "+4K Cash")
		if q.PotionText and tostring(q.PotionText) ~= "" then
			rewardText = rewardText .. "  •  " .. tostring(q.PotionText)
		end

		local qReward = Instance.new("TextLabel")
		qReward.Name = "RewardLabel"
		qReward.Position = UDim2.fromOffset(0, 55)
		qReward.Size = UDim2.new(1, 0, 0, 20)
		qReward.BackgroundTransparency = 1
		qReward.Font = Enum.Font.GothamBold
		qReward.Text = rewardText
		qReward.TextColor3 = Color3.fromHex("#FFD147")
		qReward.TextXAlignment = Enum.TextXAlignment.Left
		qReward.TextTruncate = Enum.TextTruncate.AtEnd
		qReward.TextScaled = true
		addTextConstraint(qReward, 9, 12)
		qReward.Parent = info

		if canClaim then
			createClaimButton(card, "CLAIM", function()
				onClaimQuest(qId)
			end)
		elseif isClaimed then
			createStatusPill(card, "CLAIMED", "#17472A", "#39FF88", "#22C55E")
		else
			createStatusPill(card, "IN PROGRESS", "#141923", "#64748B", "#2B364C")
		end
	end
end

return MissionsDailyView
