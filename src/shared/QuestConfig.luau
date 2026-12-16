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
