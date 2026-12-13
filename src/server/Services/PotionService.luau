--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local PotionConfig = require(Shared:WaitForChild("PotionConfig"))

local PotionService = {}

function PotionService.BuyPotion(profile: any, potionId: any): (boolean, string?, PotionConfig.PotionDef?, string?)
	local def = PotionConfig.GetPotion(potionId)
	if not def then
		return false, "UNKNOWN_POTION", nil, "Unknown potion"
	end

	if profile.Cash < def.Price then
		local missing = def.Price - profile.Cash
		return false, "INSUFFICIENT_CASH", nil, "Need " .. ItemCatalog.FormatNumber(missing) .. " more Cash"
	end

	profile.Cash -= def.Price
	if typeof(profile.PotionInventory) ~= "table" then
		profile.PotionInventory = {}
	end
	profile.PotionInventory[def.Id] = (profile.PotionInventory[def.Id] or 0) + 1
	return true, nil, def, nil
end

function PotionService.UsePotion(profile: any, potionId: any): (boolean, string?, PotionConfig.PotionDef?, string?)
	local def = PotionConfig.GetPotion(potionId)
	if not def then
		return false, "UNKNOWN_POTION", nil, "Unknown potion"
	end

	if typeof(profile.PotionInventory) ~= "table" then
		profile.PotionInventory = {}
	end
	local owned = profile.PotionInventory[def.Id] or 0
	if owned < 1 then
		return false, "NOT_OWNED", nil, "You do not have this potion"
	end

	if typeof(profile.ActivePotions) ~= "table" then
		profile.ActivePotions = {}
	end
	local existing = profile.ActivePotions[def.BoostType]
	if typeof(existing) == "table" and existing.RemainingSeconds > 0 and existing.Multiplier > def.Multiplier then
		return false,
			"HIGHER_BOOST_ACTIVE",
			nil,
			"A stronger " .. PotionConfig.GetShortBoostLabel(def.BoostType) .. " boost is already active!"
	end

	local nextQty = math.floor(owned) - 1
	if nextQty <= 0 then
		profile.PotionInventory[def.Id] = nil
	else
		profile.PotionInventory[def.Id] = nextQty
	end

	local prevRemaining = if typeof(existing) == "table" and existing.RemainingSeconds > 0
		then existing.RemainingSeconds
		else 0
	local newRemaining = math.min(PotionConfig.MaxDurationSeconds, prevRemaining + def.DurationSeconds)

	profile.ActivePotions[def.BoostType] = {
		PotionId = def.Id,
		BoostType = def.BoostType,
		Multiplier = def.Multiplier,
		WalkSpeedMult = def.WalkSpeedMult,
		RemainingSeconds = newRemaining,
	}

	return true, nil, def, nil
end

function PotionService.TickActivePotions(profile: any, dtSeconds: number): (boolean, { string }, boolean)
	if typeof(profile.ActivePotions) ~= "table" or dtSeconds <= 0 then
		return false, {}, false
	end

	local expiredTypes: { string } = {}
	local anyExpired = false
	local anyActive = false

	for boostType, entry in profile.ActivePotions do
		if typeof(entry) == "table" and typeof(entry.RemainingSeconds) == "number" then
			local nextRemaining = entry.RemainingSeconds - dtSeconds
			if nextRemaining <= 0 then
				profile.ActivePotions[boostType] = nil
				anyExpired = true
				table.insert(expiredTypes, tostring(boostType))
			else
				entry.RemainingSeconds = nextRemaining
				anyActive = true
			end
		else
			profile.ActivePotions[boostType] = nil
			anyExpired = true
		end
	end

	return anyExpired, expiredTypes, anyActive
end

function PotionService.SerializeActivePotionsForClient(profile: any, serverNow: number): { [string]: { [string]: any } }
	local out: { [string]: { [string]: any } } = {}
	if typeof(profile.ActivePotions) ~= "table" then
		return out
	end

	for boostType, entry in profile.ActivePotions do
		if typeof(entry) == "table" and typeof(entry.RemainingSeconds) == "number" and entry.RemainingSeconds > 0 then
			local def = PotionConfig.GetPotion(entry.PotionId)
			local safeType = if def then def.BoostType else (boostType :: PotionConfig.BoostType)
			local remaining = math.max(0, entry.RemainingSeconds)
			out[tostring(safeType)] = {
				PotionId = entry.PotionId,
				Name = if def then def.Name else tostring(entry.PotionId),
				BoostType = safeType,
				Multiplier = entry.Multiplier,
				WalkSpeedMult = entry.WalkSpeedMult,
				AccentHex = if def then def.AccentHex else PotionConfig.GetAccentHex(safeType),
				IconText = if def then def.IconText else "POT",
				RemainingSeconds = remaining,
				EndsAt = serverNow + remaining,
			}
		end
	end

	return out
end

return PotionService
