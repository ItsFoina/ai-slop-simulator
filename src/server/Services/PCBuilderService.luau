--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local PCPartCatalog = require(Shared:WaitForChild("PCPartCatalog"))

local PCBuilderService = {}

function PCBuilderService.BuyPart(
	profile: any,
	partId: any
): (boolean, string?, PCPartCatalog.PCPartDef?, number?, string?)
	if typeof(partId) ~= "string" or #partId == 0 or #partId > 40 then
		return false, "INVALID_PART", nil, nil, "Invalid PC part"
	end

	local def = PCPartCatalog.GetPart(partId)
	if not def or typeof(def.Price) ~= "number" or def.Price <= 0 then
		return false, "UNKNOWN_PART", nil, nil, "Unknown PC part"
	end

	local cash = if typeof(profile.Cash) == "number" then profile.Cash else 0
	if cash < def.Price then
		local missing = def.Price - cash
		return false,
			"INSUFFICIENT_CASH",
			nil,
			nil,
			"Need " .. ItemCatalog.FormatNumber(missing) .. " more Cash"
	end

	profile.Cash = cash - def.Price
	if typeof(profile.PartInventory) ~= "table" then
		profile.PartInventory = {}
	end
	local currentCount = profile.PartInventory[def.Id] or 0
	local newCount = currentCount + 1
	profile.PartInventory[def.Id] = newCount

	return true, nil, def, newCount, nil
end

return PCBuilderService
