--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RebirthConfig = require(Shared:WaitForChild("RebirthConfig"))
local LLMConfig = require(Shared:WaitForChild("LLMConfig"))
local PotionConfig = require(Shared:WaitForChild("PotionConfig"))

local QuestConfig = {}

export type PotionReward = {
	Id: string,
	Qty: number,
}

export type LoginDayDef = {
	Day: number,
	Title: string,
	BaseCash: number,
	Potions: { PotionReward },
	AccentHex: string,
}

export type DailyLoginState = {
	LastClaimDay: number,
	StreakDay: number,
}

export type QuestEventType = "Upload" | "BuyHardware" | "UsePotion" | "FinishPC" | "RepairSlot" | "UpgradeTech"

export type DailyQuestDef = {
	Id: string,
	Title: string,
	Description: string,
	Event: QuestEventType,
	Target: number,
	BaseCash: number,
	ScaleMult: number,
	Potion: PotionReward,
	AccentHex: string,
}

export type DailyQuestEntry = {
	Id: string,
	Progress: number,
	Claimed: boolean,
}

export type DailyQuestsState = {
	UtcDay: number,
	Quests: { DailyQuestEntry },
	AllClearClaimed: boolean,
}

QuestConfig.DailyQuestCount = 3
QuestConfig.AllClearId = "__all_clear__"

QuestConfig.AllClearBonus = {
	Title = "Daily All-Clear Bonus",
	Description = "Complete all 3 Daily Quests",
	BaseCash = 20000,
	ScaleMult = 45,
	Potions = {
		{ Id = "potion_cash_2", Qty = 1 },
		{ Id = "potion_luck_1", Qty = 1 },
	} :: { PotionReward },
}

QuestConfig.DailyQuestPool = {
	{
		Id = "dq_upload_3",
		Title = "Slop Shipper",
		Description = "Upload Slop 3 times",
		Event = "Upload",
		Target = 3,
		BaseCash = 4000,
		ScaleMult = 18,
		Potion = { Id = "potion_cash_1", Qty = 1 },
		AccentHex = "#FFD147",
	},
	{
		Id = "dq_buy_parts_2",
		Title = "Hardware Hunter",
		Description = "Buy 2 PC Parts or Servers",
		Event = "BuyHardware",
		Target = 2,
		BaseCash = 5000,
		ScaleMult = 20,
		Potion = { Id = "potion_slop_1", Qty = 1 },
		AccentHex = "#38E8FF",
	},
	{
		Id = "dq_use_potion_1",
		Title = "Lab Chemist",
		Description = "Activate 1 Potion boost",
		Event = "UsePotion",
		Target = 1,
		BaseCash = 4500,
		ScaleMult = 16,
		Potion = { Id = "potion_speed_1", Qty = 1 },
		AccentHex = "#FF4FD8",
	},
	{
		Id = "dq_build_pc_1",
		Title = "Master Builder",
		Description = "Build or update 1 Custom PC",
		Event = "FinishPC",
		Target = 1,
		BaseCash = 6500,
		ScaleMult = 24,
		Potion = { Id = "potion_slop_2", Qty = 1 },
		AccentHex = "#39FF88",
	},
	{
		Id = "dq_repair_1",
		Title = "IT Support",
		Description = "Repair 1 broken PC or Server",
		Event = "RepairSlot",
		Target = 1,
		BaseCash = 5500,
		ScaleMult = 20,
		Potion = { Id = "potion_cash_2", Qty = 1 },
		AccentHex = "#FF9F1C",
	},
	{
		Id = "dq_upgrade_1",
		Title = "Tech Investor",
		Description = "Upgrade 1 Skill or LLM tier",
		Event = "UpgradeTech",
		Target = 1,
		BaseCash = 6000,
		ScaleMult = 22,
		Potion = { Id = "potion_luck_1", Qty = 1 },
		AccentHex = "#A78BFA",
	},
} :: { DailyQuestDef }

local dailyQuestById: { [string]: DailyQuestDef } = {}
for _, def in QuestConfig.DailyQuestPool do
	dailyQuestById[def.Id] = def
end

QuestConfig.LoginDays = {
	{
		Day = 1,
		Title = "Starter Boost",
		BaseCash = 2500,
		Potions = { { Id = "potion_slop_1", Qty = 1 } },
		AccentHex = "#38E8FF",
	},
	{
		Day = 2,
		Title = "Hustle Payday",
		BaseCash = 6000,
		Potions = { { Id = "potion_cash_1", Qty = 1 } },
		AccentHex = "#39FF88",
	},
	{
		Day = 3,
		Title = "Hyper Speed",
		BaseCash = 15000,
		Potions = { { Id = "potion_speed_1", Qty = 1 } },
		AccentHex = "#FFD147",
	},
	{
		Day = 4,
		Title = "Fortune Pack",
		BaseCash = 35000,
		Potions = {
			{ Id = "potion_luck_1", Qty = 1 },
			{ Id = "potion_slop_2", Qty = 1 },
		},
		AccentHex = "#FF4FD8",
	},
	{
		Day = 5,
		Title = "Studio Surge",
		BaseCash = 75000,
		Potions = {
			{ Id = "potion_cash_2", Qty = 1 },
			{ Id = "potion_speed_2", Qty = 1 },
		},
		AccentHex = "#39FF88",
	},
	{
		Day = 6,
		Title = "Megacorp Drop",
		BaseCash = 180000,
		Potions = {
			{ Id = "potion_slop_3", Qty = 1 },
			{ Id = "potion_luck_2", Qty = 1 },
		},
		AccentHex = "#38E8FF",
	},
	{
		Day = 7,
		Title = "Jackpot Bonus",
		BaseCash = 500000,
		Potions = {
			{ Id = "potion_cash_3", Qty = 1 },
			{ Id = "potion_speed_3", Qty = 1 },
			{ Id = "potion_luck_3", Qty = 1 },
		},
		AccentHex = "#FF9F1C",
	},
} :: { LoginDayDef }

local function isFiniteNumber(val: any): boolean
	return typeof(val) == "number" and val == val and val < math.huge and val > -math.huge
end

function QuestConfig.CreateDefaultDailyLogin(): DailyLoginState
	return {
		LastClaimDay = 0,
		StreakDay = 0,
	}
end

function QuestConfig.SanitizeDailyLogin(raw: any): DailyLoginState
	local clean = QuestConfig.CreateDefaultDailyLogin()
	if typeof(raw) ~= "table" then
		return clean
	end
	if isFiniteNumber(raw.LastClaimDay) and raw.LastClaimDay > 0 then
		clean.LastClaimDay = math.floor(raw.LastClaimDay)
	end
	if isFiniteNumber(raw.StreakDay) and raw.StreakDay >= 0 then
		clean.StreakDay = math.clamp(math.floor(raw.StreakDay), 0, 7)
	end
	return clean
end

function QuestConfig.GetLoginDay(day: number): LoginDayDef
	local idx = math.clamp(math.floor(day), 1, #QuestConfig.LoginDays)
	return QuestConfig.LoginDays[idx]
end

function QuestConfig.ComputeScaledLoginCash(day: number, slopPerSec: number, rebirths: number, llmLevel: number): number
	local def = QuestConfig.GetLoginDay(day)
	local mult = RebirthConfig.GetMoneyMultiplier(rebirths) * LLMConfig.GetValueMultiplier(llmLevel)
	local scaled = math.floor(math.max(0, slopPerSec) * mult * (12 + def.Day * 6))
	return math.max(def.BaseCash, scaled)
end

function QuestConfig.GetDailyQuest(questId: string): DailyQuestDef?
	return dailyQuestById[questId]
end

function QuestConfig.CreateDefaultDailyQuests(): DailyQuestsState
	return {
		UtcDay = 0,
		Quests = {},
		AllClearClaimed = false,
	}
end

function QuestConfig.SanitizeDailyQuests(raw: any): DailyQuestsState
	local clean = QuestConfig.CreateDefaultDailyQuests()
	if typeof(raw) ~= "table" then
		return clean
	end
	if isFiniteNumber(raw.UtcDay) and raw.UtcDay > 0 then
		clean.UtcDay = math.floor(raw.UtcDay)
	end
	clean.AllClearClaimed = (raw.AllClearClaimed == true)

	local seen: { [string]: boolean } = {}
	if typeof(raw.Quests) == "table" then
		for _, entry in raw.Quests do
			if #clean.Quests >= QuestConfig.DailyQuestCount then
				break
			end
			if typeof(entry) == "table" and typeof(entry.Id) == "string" and not seen[entry.Id] then
				local def = dailyQuestById[entry.Id]
				if def then
					seen[entry.Id] = true
					local prog = if isFiniteNumber(entry.Progress) and entry.Progress >= 0
						then math.clamp(math.floor(entry.Progress), 0, def.Target)
						else 0
					table.insert(clean.Quests, {
						Id = def.Id,
						Progress = prog,
						Claimed = (entry.Claimed == true),
					})
				end
			end
		end
	end
	return clean
end

function QuestConfig.GenerateDailyQuestsForDay(utcDay: number, userId: number): DailyQuestsState
	local poolCopy: { DailyQuestDef } = table.clone(QuestConfig.DailyQuestPool)
	local seed = math.abs(utcDay * 10007 + math.abs(userId) * 313) % 2147483647
	local rng = Random.new(seed)
	for i = #poolCopy, 2, -1 do
		local j = rng:NextInteger(1, i)
		poolCopy[i], poolCopy[j] = poolCopy[j], poolCopy[i]
	end

	local selected: { DailyQuestEntry } = {}
	local limit = math.min(QuestConfig.DailyQuestCount, #poolCopy)
	for i = 1, limit do
		table.insert(selected, {
			Id = poolCopy[i].Id,
			Progress = 0,
			Claimed = false,
		})
	end

	return {
		UtcDay = utcDay,
		Quests = selected,
		AllClearClaimed = false,
	}
end

function QuestConfig.ComputeScaledQuestCash(
	baseCash: number,
	scaleMult: number,
	slopPerSec: number,
	rebirths: number,
	llmLevel: number
): number
	local mult = RebirthConfig.GetMoneyMultiplier(rebirths) * LLMConfig.GetValueMultiplier(llmLevel)
	local scaled = math.floor(math.max(0, slopPerSec) * mult * scaleMult)
	return math.max(baseCash, scaled)
end

function QuestConfig.FormatPotionReward(reward: PotionReward): string
	local def = PotionConfig.GetPotion(reward.Id)
	local label = if def then def.Name else reward.Id
	return string.format("+%dx %s", reward.Qty, label)
end

function QuestConfig.FormatResetCountdown(seconds: number): string
	local whole = math.max(0, math.floor(seconds))
	local hours = math.floor(whole / 3600)
	local mins = math.floor((whole % 3600) / 60)
	local secs = whole % 60
	return string.format("%02d:%02d:%02d", hours, mins, secs)
end

return QuestConfig
