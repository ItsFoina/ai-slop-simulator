--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local PotionConfig = require(Shared:WaitForChild("PotionConfig"))
local QuestConfig = require(Shared:WaitForChild("QuestConfig"))
local AchievementConfig = require(Shared:WaitForChild("AchievementConfig"))

local QuestService = {}

function QuestService.GetUtcDay(nowSecOpt: number?): number
	local nowSec = nowSecOpt or os.time()
	return math.floor(nowSec / 86400)
end

function QuestService.GetSecondsUntilNextUtcDay(nowSecOpt: number?): number
	local nowSec = nowSecOpt or os.time()
	local rem = nowSec % 86400
	return if rem == 0 then 86400 else (86400 - rem)
end

function QuestService.CanClaimDailyLogin(profile: any, nowSecOpt: number?): boolean
	if typeof(profile) ~= "table" or typeof(profile.DailyLogin) ~= "table" then
		return false
	end
	return QuestService.GetUtcDay(nowSecOpt) > (profile.DailyLogin.LastClaimDay or 0)
end

local function awardPotions(profile: any, rewards: { QuestConfig.PotionReward })
	if typeof(profile.PotionInventory) ~= "table" then
		profile.PotionInventory = {}
	end
	for _, reward in rewards do
		if PotionConfig.GetPotion(reward.Id) and reward.Qty > 0 then
			profile.PotionInventory[reward.Id] = (profile.PotionInventory[reward.Id] or 0) + reward.Qty
		end
	end
end

function QuestService.EnsureDailyQuestsFresh(profile: any, userId: number, nowSecOpt: number?): boolean
	if typeof(profile) ~= "table" then
		return false
	end
	local utcDay = QuestService.GetUtcDay(nowSecOpt)
	local dq = profile.DailyQuests
	if typeof(dq) ~= "table" or dq.UtcDay ~= utcDay or typeof(dq.Quests) ~= "table" or #dq.Quests ~= QuestConfig.DailyQuestCount then
		profile.DailyQuests = QuestConfig.GenerateDailyQuestsForDay(utcDay, userId)
		return true
	end
	return false
end

function QuestService.RecordEvent(
	profile: any,
	userId: number,
	eventType: QuestConfig.QuestEventType,
	amountOpt: number?
): (boolean, { QuestConfig.DailyQuestDef })
	local changed = QuestService.EnsureDailyQuestsFresh(profile, userId)
	local newlyCompleted: { QuestConfig.DailyQuestDef } = {}
	local dq = profile.DailyQuests
	if typeof(dq) ~= "table" or typeof(dq.Quests) ~= "table" then
		return changed, newlyCompleted
	end

	local inc = math.max(1, math.floor(amountOpt or 1))
	for _, entry in dq.Quests do
		local def = QuestConfig.GetDailyQuest(entry.Id)
		if def and def.Event == eventType and not entry.Claimed and entry.Progress < def.Target then
			entry.Progress = math.min(def.Target, entry.Progress + inc)
			changed = true
			if entry.Progress >= def.Target then
				table.insert(newlyCompleted, def)
			end
		end
	end
	return changed, newlyCompleted
end

function QuestService.ClaimDailyLogin(
	profile: any,
	nowSecOpt: number?
): (boolean, string?, QuestConfig.LoginDayDef?, number?, string?)
	if not QuestService.CanClaimDailyLogin(profile, nowSecOpt) then
		return false, "ALREADY_CLAIMED", nil, nil, "Today's login reward already claimed!"
	end

	local utcDay = QuestService.GetUtcDay(nowSecOpt)
	local currentStreak = profile.DailyLogin.StreakDay or 0
	local nextDay = (currentStreak % 7) + 1
	local def = QuestConfig.GetLoginDay(nextDay)

	local cashAward = QuestConfig.ComputeScaledLoginCash(
		nextDay,
		profile.SlopPerSecond or 0,
		profile.Rebirths or 0,
		profile.LLMLevel or 1
	)
	profile.Cash += cashAward
	awardPotions(profile, def.Potions)

	profile.DailyLogin.LastClaimDay = utcDay
	profile.DailyLogin.StreakDay = nextDay

	return true, nil, def, cashAward, nil
end

function QuestService.ClaimDailyQuest(
	profile: any,
	userId: number,
	questId: string,
	nowSecOpt: number?
): (boolean, string?, string?, number?, string?)
	QuestService.EnsureDailyQuestsFresh(profile, userId, nowSecOpt)
	local dq = profile.DailyQuests
	local slopPerSec = profile.SlopPerSecond or 0
	local rebirths = profile.Rebirths or 0
	local llmLevel = profile.LLMLevel or 1

	if questId == QuestConfig.AllClearId then
		local allDone = (#dq.Quests == QuestConfig.DailyQuestCount)
		if allDone then
			for _, entry in dq.Quests do
				local def = QuestConfig.GetDailyQuest(entry.Id)
				if not def or entry.Progress < def.Target then
					allDone = false
					break
				end
			end
		end
		if not allDone then
			return false, "INCOMPLETE", nil, nil, "Complete all 3 Daily Quests first!"
		end
		if dq.AllClearClaimed then
			return false, "ALREADY_CLAIMED", nil, nil, "Daily Bonus already claimed!"
		end

		local bonus = QuestConfig.AllClearBonus
		local cashAward = QuestConfig.ComputeScaledQuestCash(
			bonus.BaseCash,
			bonus.ScaleMult,
			slopPerSec,
			rebirths,
			llmLevel
		)
		profile.Cash += cashAward
		awardPotions(profile, bonus.Potions)
		dq.AllClearClaimed = true
		return true, nil, bonus.Title, cashAward, nil
	end

	local targetEntry: QuestConfig.DailyQuestEntry? = nil
	for _, entry in dq.Quests do
		if entry.Id == questId then
			targetEntry = entry
			break
		end
	end
	if not targetEntry then
		return false, "NOT_FOUND", nil, nil, "Quest not active today"
	end
	local def = QuestConfig.GetDailyQuest(targetEntry.Id)
	if not def then
		return false, "NOT_FOUND", nil, nil, "Unknown daily quest"
	end
	if targetEntry.Claimed then
		return false, "ALREADY_CLAIMED", nil, nil, "Quest reward already claimed!"
	end
	if targetEntry.Progress < def.Target then
		return false, "INCOMPLETE", nil, nil, "Quest is not completed yet!"
	end

	local cashAward = QuestConfig.ComputeScaledQuestCash(def.BaseCash, def.ScaleMult, slopPerSec, rebirths, llmLevel)
	profile.Cash += cashAward
	awardPotions(profile, { def.Potion })
	targetEntry.Claimed = true

	return true, nil, def.Title, cashAward, nil
end

function QuestService.BuildSnapshot(profile: any, serverNow: number, userIdOpt: number?): { [string]: any }
	local nowUnix = os.time()
	local utcDay = QuestService.GetUtcDay(nowUnix)
	local secsLeft = QuestService.GetSecondsUntilNextUtcDay(nowUnix)
	local uid = userIdOpt or (profile.UserId or 0)
	QuestService.EnsureDailyQuestsFresh(profile, uid, nowUnix)

	local dl = if typeof(profile.DailyLogin) == "table"
		then profile.DailyLogin
		else QuestConfig.CreateDefaultDailyLogin()
	local streakDay = math.clamp(math.floor(dl.StreakDay or 0), 0, 7)
	local canClaim = QuestService.CanClaimDailyLogin(profile, nowUnix)
	local nextDay = (streakDay % 7) + 1
	local freshCycle = (streakDay == 7 and canClaim)

	local slopPerSec = profile.SlopPerSecond or 0
	local rebirths = profile.Rebirths or 0
	local llmLevel = profile.LLMLevel or 1

	local days: { { [string]: any } } = {}
	for _, def in QuestConfig.LoginDays do
		local status: string
		if freshCycle then
			status = if def.Day == 1 then "Available" else "Locked"
		elseif def.Day <= streakDay then
			status = "Claimed"
		elseif def.Day == nextDay and canClaim then
			status = "Available"
		else
			status = "Locked"
		end

		local potionEntries: { { [string]: any } } = {}
		for _, reward in def.Potions do
			local potDef = PotionConfig.GetPotion(reward.Id)
			table.insert(potionEntries, {
				Id = reward.Id,
				Name = if potDef then potDef.Name else reward.Id,
				Qty = reward.Qty,
				Text = QuestConfig.FormatPotionReward(reward),
			})
		end

		local scaledCash = QuestConfig.ComputeScaledLoginCash(def.Day, slopPerSec, rebirths, llmLevel)
		table.insert(days, {
			Day = def.Day,
			Title = def.Title,
			ScaledCash = scaledCash,
			ScaledCashText = "+" .. ItemCatalog.FormatNumber(scaledCash) .. " Cash",
			Potions = potionEntries,
			AccentHex = def.AccentHex,
			Status = status,
		})
	end

	local dq = profile.DailyQuests :: QuestConfig.DailyQuestsState
	local questsSnapshot: { { [string]: any } } = {}
	local completedCount = 0
	local claimedCount = 0
	local hasClaimableQuest = false

	for _, entry in dq.Quests do
		local qDef = QuestConfig.GetDailyQuest(entry.Id)
		if qDef then
			local prog = math.clamp(entry.Progress, 0, qDef.Target)
			local isCompleted = prog >= qDef.Target
			local isClaimed = entry.Claimed == true
			local canClaimQuest = isCompleted and not isClaimed
			if isCompleted then
				completedCount += 1
			end
			if isClaimed then
				claimedCount += 1
			end
			if canClaimQuest then
				hasClaimableQuest = true
			end

			local scaledCash = QuestConfig.ComputeScaledQuestCash(
				qDef.BaseCash,
				qDef.ScaleMult,
				slopPerSec,
				rebirths,
				llmLevel
			)
			table.insert(questsSnapshot, {
				Id = qDef.Id,
				Title = qDef.Title,
				Description = qDef.Description,
				Event = qDef.Event,
				Progress = prog,
				Target = qDef.Target,
				Completed = isCompleted,
				Claimed = isClaimed,
				CanClaim = canClaimQuest,
				ScaledCash = scaledCash,
				ScaledCashText = "+" .. ItemCatalog.FormatNumber(scaledCash) .. " Cash",
				PotionText = QuestConfig.FormatPotionReward(qDef.Potion),
				AccentHex = qDef.AccentHex,
			})
		end
	end

	local bonus = QuestConfig.AllClearBonus
	local allClearClaimed = (dq.AllClearClaimed == true)
	local allClearReady = (#questsSnapshot == QuestConfig.DailyQuestCount and completedCount >= QuestConfig.DailyQuestCount and not allClearClaimed)
	local allClearCash = QuestConfig.ComputeScaledQuestCash(bonus.BaseCash, bonus.ScaleMult, slopPerSec, rebirths, llmLevel)
	local allClearPotions: { string } = {}
	for _, p in bonus.Potions do
		table.insert(allClearPotions, QuestConfig.FormatPotionReward(p))
	end
	local dailyClaimable = hasClaimableQuest or allClearReady

	local achState = if typeof(profile.Achievements) == "table"
		then profile.Achievements :: AchievementConfig.AchievementsState
		else AchievementConfig.CreateDefaultState()
	local achItems: { { [string]: any } } = {}
	local totalAchClaimed = 0
	local hasClaimableAch = false

	for _, aDef in AchievementConfig.List do
		local rawClaimed = if typeof(achState.ClaimedTiers) == "table" then achState.ClaimedTiers[aDef.Id] else nil
		local claimedTier = if typeof(rawClaimed) == "number"
			then math.clamp(math.floor(rawClaimed), 0, #aDef.Tiers)
			else 0
		totalAchClaimed += claimedTier

		local isMaxed = (claimedTier >= #aDef.Tiers)
		local nextTierIdx = if isMaxed then #aDef.Tiers else (claimedTier + 1)
		local nextTier = aDef.Tiers[nextTierIdx]
		local curVal = AchievementConfig.GetStatValue(profile, aDef.Stat)
		local canClaimAch = (not isMaxed and curVal >= nextTier.Target)
		if canClaimAch then
			hasClaimableAch = true
		end

		local scaledCash = QuestConfig.ComputeScaledQuestCash(
			nextTier.BaseCash,
			nextTier.ScaleMult,
			slopPerSec,
			rebirths,
			llmLevel
		)
		table.insert(achItems, {
			Id = aDef.Id,
			Title = aDef.Title,
			Description = aDef.Description,
			AccentHex = aDef.AccentHex,
			CurrentValue = curVal,
			ClaimedTier = claimedTier,
			NextTierIndex = nextTierIdx,
			NextTierLabel = nextTier.Label,
			NextTierColorHex = nextTier.ColorHex,
			NextTarget = nextTier.Target,
			IsMaxed = isMaxed,
			CanClaim = canClaimAch,
			NextCashBonusPct = math.floor(nextTier.CashBonus * 100 + 0.5),
			ScaledCashText = "+" .. ItemCatalog.FormatNumber(scaledCash) .. " Cash",
			PotionText = QuestConfig.FormatPotionReward(nextTier.Potion),
		})
	end

	local achCashMult = AchievementConfig.GetCashMultiplier(achState)

	return {
		UtcDay = utcDay,
		NextResetAt = serverNow + secsLeft,
		LoginClaimable = canClaim,
		DailyClaimable = dailyClaimable,
		AchievementsClaimable = hasClaimableAch,
		HasAnyClaimable = canClaim or dailyClaimable or hasClaimableAch,
		DailyLogin = {
			LastClaimDay = dl.LastClaimDay or 0,
			StreakDay = streakDay,
			NextDay = nextDay,
			CanClaim = canClaim,
			Days = days,
		},
		DailyQuests = {
			UtcDay = dq.UtcDay,
			CompletedCount = completedCount,
			ClaimedCount = claimedCount,
			TotalCount = #questsSnapshot,
			AllClearReady = allClearReady,
			AllClearClaimed = allClearClaimed,
			AllClearCash = allClearCash,
			AllClearCashText = "+" .. ItemCatalog.FormatNumber(allClearCash) .. " Cash",
			AllClearPotions = allClearPotions,
			Quests = questsSnapshot,
		},
		Achievements = {
			CashMultiplier = achCashMult,
			BonusPercent = math.floor((achCashMult - 1) * 100 + 0.5),
			ClaimedCount = totalAchClaimed,
			TotalTiers = AchievementConfig.GetTotalTierCount(),
			Items = achItems,
		},
	}
end

function QuestService.RecordAchievementStat(
	profile: any,
	statKey: AchievementConfig.AchievementStatKey,
	deltaOpt: number?
): boolean
	if typeof(profile) ~= "table" then
		return false
	end
	if typeof(profile.Achievements) ~= "table" then
		profile.Achievements = AchievementConfig.CreateDefaultState()
	end
	if typeof(profile.Achievements.Stats) ~= "table" then
		profile.Achievements.Stats = {}
	end
	local inc = math.max(1, math.floor(deltaOpt or 1))
	profile.Achievements.Stats[statKey] = (profile.Achievements.Stats[statKey] or 0) + inc
	return true
end

function QuestService.ClaimAchievement(
	profile: any,
	achId: string
): (boolean, string?, AchievementConfig.AchievementDef?, AchievementConfig.AchievementTierDef?, number?, number?, string?)
	local def = AchievementConfig.GetAchievement(achId)
	if not def then
		return false, "NOT_FOUND", nil, nil, nil, nil, "Unknown achievement"
	end
	if typeof(profile.Achievements) ~= "table" then
		profile.Achievements = AchievementConfig.CreateDefaultState()
	end
	if typeof(profile.Achievements.ClaimedTiers) ~= "table" then
		profile.Achievements.ClaimedTiers = {}
	end

	local currentTier = profile.Achievements.ClaimedTiers[achId] or 0
	if currentTier >= #def.Tiers then
		return false, "MAX_TIER", nil, nil, nil, nil, "Achievement already maxed!"
	end

	local nextTier = currentTier + 1
	local tierDef = def.Tiers[nextTier]
	local curVal = AchievementConfig.GetStatValue(profile, def.Stat)
	if curVal < tierDef.Target then
		return false, "INCOMPLETE", nil, nil, nil, nil, "Achievement target not reached yet!"
	end

	local cashAward = QuestConfig.ComputeScaledQuestCash(
		tierDef.BaseCash,
		tierDef.ScaleMult,
		profile.SlopPerSecond or 0,
		profile.Rebirths or 0,
		profile.LLMLevel or 1
	)
	profile.Cash += cashAward
	awardPotions(profile, { tierDef.Potion })
	profile.Achievements.ClaimedTiers[achId] = nextTier

	local newCashMult = AchievementConfig.GetCashMultiplier(profile.Achievements)
	return true, nil, def, tierDef, cashAward, newCashMult, nil
end

return QuestService
