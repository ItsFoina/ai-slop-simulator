--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local PotionConfig = require(Shared:WaitForChild("PotionConfig"))
local QuestConfig = require(Shared:WaitForChild("QuestConfig"))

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

	if typeof(profile.PotionInventory) ~= "table" then
		profile.PotionInventory = {}
	end
	for _, reward in def.Potions do
		if PotionConfig.GetPotion(reward.Id) and reward.Qty > 0 then
			profile.PotionInventory[reward.Id] = (profile.PotionInventory[reward.Id] or 0) + reward.Qty
		end
	end

	profile.DailyLogin.LastClaimDay = utcDay
	profile.DailyLogin.StreakDay = nextDay

	return true, nil, def, cashAward, nil
end

function QuestService.BuildSnapshot(profile: any, serverNow: number): { [string]: any }
	local nowUnix = os.time()
	local utcDay = QuestService.GetUtcDay(nowUnix)
	local secsLeft = QuestService.GetSecondsUntilNextUtcDay(nowUnix)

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

	return {
		UtcDay = utcDay,
		NextResetAt = serverNow + secsLeft,
		HasAnyClaimable = canClaim,
		DailyLogin = {
			LastClaimDay = dl.LastClaimDay or 0,
			StreakDay = streakDay,
			NextDay = nextDay,
			CanClaim = canClaim,
			Days = days,
		},
	}
end

return QuestService
