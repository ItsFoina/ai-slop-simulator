--!strict
local MissionsAchievementsView = {}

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

local function createProgressBar(parent: Instance, posY: number, ratio: number, fillHex: string)
	local track = Instance.new("Frame")
	track.Name = "ProgressTrack"
	track.Position = UDim2.fromOffset(0, posY)
	track.Size = UDim2.new(1, 0, 0, 9)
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

local function createClaimButton(parent: Instance, onActivated: () -> ())
	local btn = Instance.new("TextButton")
	btn.Name = "ClaimButton"
	btn.AnchorPoint = Vector2.new(1, 0.5)
	btn.Position = UDim2.new(1, 0, 0.5, 0)
	btn.Size = UDim2.fromOffset(122, 36)
	btn.BackgroundColor3 = Color3.fromHex("#39FF88")
	btn.AutoButtonColor = false
	btn.Font = Enum.Font.GothamBlack
	btn.Text = "CLAIM"
	btn.TextColor3 = Color3.fromHex("#0F172A")
	btn.TextScaled = true
	addCorner(btn, 8)
	addStroke(btn, "#FFFFFF", 1.2)
	addTextConstraint(btn, 10, 14)
	btn.Parent = parent
	btn.Activated:Connect(onActivated)
end

function MissionsAchievementsView.Render(
	container: ScrollingFrame,
	achData: { [string]: any }?,
	onClaimAchievement: (achId: string) -> ()
)
	for _, ch in container:GetChildren() do
		if ch:IsA("Frame") then
			ch:Destroy()
		end
	end

	if not achData then
		return
	end

	local cashMult = tonumber(achData.CashMultiplier) or 1
	local bonusPct = tonumber(achData.BonusPercent) or 0
	local claimedCount = tonumber(achData.ClaimedCount) or 0
	local totalTiers = math.max(1, tonumber(achData.TotalTiers) or 18)

	local summaryCard = Instance.new("Frame")
	summaryCard.Name = "AchievementsSummaryCard"
	summaryCard.LayoutOrder = 0
	summaryCard.Size = UDim2.new(1, 0, 0, 70)
	summaryCard.BackgroundColor3 = Color3.fromHex("#1A2232")
	addCorner(summaryCard, 12)
	addStroke(summaryCard, "#39FF88", 1.5)
	summaryCard.Parent = container

	local sPad = Instance.new("UIPadding")
	sPad.PaddingTop = UDim.new(0, 8)
	sPad.PaddingBottom = UDim.new(0, 8)
	sPad.PaddingLeft = UDim.new(0, 12)
	sPad.PaddingRight = UDim.new(0, 12)
	sPad.Parent = summaryCard

	local sTitle = Instance.new("TextLabel")
	sTitle.Name = "SummaryTitle"
	sTitle.Size = UDim2.new(1, 0, 0, 26)
	sTitle.BackgroundTransparency = 1
	sTitle.Font = Enum.Font.GothamBlack
	sTitle.Text = string.format("PERMANENT CASH BONUS: +%d%% (x%.2f)", bonusPct, cashMult)
	sTitle.TextColor3 = Color3.fromHex("#39FF88")
	sTitle.TextXAlignment = Enum.TextXAlignment.Left
	sTitle.TextScaled = true
	addTextConstraint(sTitle, 12, 18)
	sTitle.Parent = summaryCard

	local sSub = Instance.new("TextLabel")
	sSub.Name = "SummarySub"
	sSub.Position = UDim2.fromOffset(0, 28)
	sSub.Size = UDim2.new(1, 0, 0, 22)
	sSub.BackgroundTransparency = 1
	sSub.Font = Enum.Font.GothamMedium
	sSub.Text = string.format("Claimed Tiers: %d / %d  •  Permanent across Rebirths", claimedCount, totalTiers)
	sSub.TextColor3 = Color3.fromHex("#CBD5E1")
	sSub.TextXAlignment = Enum.TextXAlignment.Left
	sSub.TextScaled = true
	addTextConstraint(sSub, 10, 13)
	sSub.Parent = summaryCard

	local items = if typeof(achData.Items) == "table" then achData.Items else {}
	for idx, item in items do
		local achId = tostring(item.Id or ("ach_" .. tostring(idx)))
		local curVal = tonumber(item.CurrentValue) or 0
		local target = math.max(1, tonumber(item.NextTarget) or 1)
		local isMaxed = (item.IsMaxed == true)
		local canClaim = (item.CanClaim == true)
		local accentHex = tostring(item.AccentHex or "#39FF88")
		local tierLabel = tostring(item.NextTierLabel or "Bronze")
		local tierColorHex = tostring(item.NextTierColorHex or "#CD7F32")

		local card = Instance.new("Frame")
		card.Name = "AchCard_" .. achId
		card.LayoutOrder = idx
		card.Size = UDim2.new(1, 0, 0, 94)
		card.BackgroundColor3 = if canClaim then Color3.fromHex("#1F2A3E") else Color3.fromHex("#1A2232")
		addCorner(card, 12)
		addStroke(card, if canClaim then "#39FF88" elseif isMaxed then "#22C55E" else accentHex, if canClaim then 2 else 1.2)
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

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Name = "TitleLabel"
		titleLbl.Size = UDim2.new(0.46, 0, 0, 21)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = Enum.Font.GothamBlack
		titleLbl.Text = tostring(item.Title or "Achievement")
		titleLbl.TextColor3 = Color3.fromHex("#FFFFFF")
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
		titleLbl.TextScaled = true
		addTextConstraint(titleLbl, 11, 15)
		titleLbl.Parent = info

		local tierPill = Instance.new("TextLabel")
		tierPill.Name = "TierBadge"
		tierPill.Position = UDim2.new(0.48, 0, 0, 1)
		tierPill.Size = UDim2.new(0.24, 0, 0, 19)
		tierPill.BackgroundColor3 = Color3.fromHex("#141923")
		tierPill.Font = Enum.Font.GothamBold
		tierPill.Text = string.upper(tierLabel) .. (if isMaxed then " MAX" else "")
		tierPill.TextColor3 = Color3.fromHex(tierColorHex)
		tierPill.TextScaled = true
		addCorner(tierPill, 6)
		addStroke(tierPill, tierColorHex, 1)
		addTextConstraint(tierPill, 8, 11)
		tierPill.Parent = info

		local countLbl = Instance.new("TextLabel")
		countLbl.Name = "CountLabel"
		countLbl.AnchorPoint = Vector2.new(1, 0)
		countLbl.Position = UDim2.new(1, 0, 0, 0)
		countLbl.Size = UDim2.new(0.26, 0, 0, 21)
		countLbl.BackgroundTransparency = 1
		countLbl.Font = Enum.Font.GothamBold
		countLbl.Text = string.format("%d/%d", curVal, target)
		countLbl.TextColor3 = if curVal >= target or isMaxed then Color3.fromHex("#39FF88") else Color3.fromHex(accentHex)
		countLbl.TextXAlignment = Enum.TextXAlignment.Right
		countLbl.TextScaled = true
		addTextConstraint(countLbl, 10, 13)
		countLbl.Parent = info

		local descLbl = Instance.new("TextLabel")
		descLbl.Name = "DescLabel"
		descLbl.Position = UDim2.fromOffset(0, 21)
		descLbl.Size = UDim2.new(1, 0, 0, 18)
		descLbl.BackgroundTransparency = 1
		descLbl.Font = Enum.Font.GothamMedium
		descLbl.Text = tostring(item.Description or "")
		descLbl.TextColor3 = Color3.fromHex("#CBD5E1")
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextTruncate = Enum.TextTruncate.AtEnd
		descLbl.TextScaled = true
		addTextConstraint(descLbl, 9, 12)
		descLbl.Parent = info

		createProgressBar(info, 43, curVal / target, if curVal >= target or isMaxed then "#39FF88" else accentHex)

		local rewardLbl = Instance.new("TextLabel")
		rewardLbl.Name = "RewardLabel"
		rewardLbl.Position = UDim2.fromOffset(0, 56)
		rewardLbl.Size = UDim2.new(1, 0, 0, 20)
		rewardLbl.BackgroundTransparency = 1
		rewardLbl.Font = Enum.Font.GothamBold
		if isMaxed then
			rewardLbl.Text = "All tiers claimed! Permanent bonus active"
			rewardLbl.TextColor3 = Color3.fromHex("#39FF88")
		else
			local bonusPctItem = tonumber(item.NextCashBonusPct) or 3
			rewardLbl.Text = string.format(
				"%s  •  %s  •  +%d%% Cash",
				tostring(item.ScaledCashText or "+5K Cash"),
				tostring(item.PotionText or "+1x Potion"),
				bonusPctItem
			)
			rewardLbl.TextColor3 = Color3.fromHex("#FFD147")
		end
		rewardLbl.TextXAlignment = Enum.TextXAlignment.Left
		rewardLbl.TextTruncate = Enum.TextTruncate.AtEnd
		rewardLbl.TextScaled = true
		addTextConstraint(rewardLbl, 9, 12)
		rewardLbl.Parent = info

		if canClaim then
			createClaimButton(card, function()
				onClaimAchievement(achId)
			end)
		elseif isMaxed then
			createStatusPill(card, "MAXED", "#17472A", "#39FF88", "#22C55E")
		else
			createStatusPill(card, "IN PROGRESS", "#141923", "#64748B", "#2B364C")
		end
	end
end

return MissionsAchievementsView
