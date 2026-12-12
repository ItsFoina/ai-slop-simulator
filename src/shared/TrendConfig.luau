--!strict
export type TrendDef = {
	Id: string,
	Name: string,
	Multiplier: number,
	Tagline: string,
}

local TrendConfig = {}

TrendConfig.RotationSeconds = 120

TrendConfig.Trends = {
	{
		Id = "low_effort",
		Name = "Low Effort Posts",
		Multiplier = 1.0,
		Tagline = "Baseline market payout",
	},
	{
		Id = "six_finger_art",
		Name = "6-Finger Art",
		Multiplier = 1.5,
		Tagline = "Weird hands are trending!",
	},
	{
		Id = "cat_memes",
		Name = "Cat Memes",
		Multiplier = 2.0,
		Tagline = "Feline slop is booming!",
	},
	{
		Id = "ai_drama",
		Name = "AI Influencer Drama",
		Multiplier = 2.5,
		Tagline = "Synthetic tea sells fast!",
	},
	{
		Id = "viral_brainrot",
		Name = "Viral Brainrot",
		Multiplier = 3.0,
		Tagline = "MAX HYPE! Upload now!",
	},
} :: { TrendDef }

function TrendConfig.GetById(trendId: string): TrendDef?
	for _, trend in TrendConfig.Trends do
		if trend.Id == trendId then
			return trend
		end
	end
	return nil
end

function TrendConfig.FormatMultiplier(multiplier: number): string
	return string.format("x%.1f", multiplier)
end

function TrendConfig.FormatCountdown(secondsRemaining: number): string
	local clamped = math.max(0, math.ceil(secondsRemaining))
	local minutes = math.floor(clamped / 60)
	local seconds = clamped % 60
	return string.format("%02d:%02d", minutes, seconds)
end

return TrendConfig