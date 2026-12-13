--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemCatalog = require(Shared:WaitForChild("ItemCatalog"))
local PCPartCatalog = require(Shared:WaitForChild("PCPartCatalog"))

local PCBuilderService = {}

local function ensureWorkbench(profile: any): PCPartCatalog.WorkbenchState
	if typeof(profile.WorkbenchPC) ~= "table" then
		profile.WorkbenchPC = {
			EditingPCId = nil,
			EditingName = nil,
			Parts = {},
		}
	end
	if typeof(profile.WorkbenchPC.Parts) ~= "table" then
		profile.WorkbenchPC.Parts = {}
	end
	return profile.WorkbenchPC :: PCPartCatalog.WorkbenchState
end

local function ensurePartInventory(profile: any): { [string]: number }
	if typeof(profile.PartInventory) ~= "table" then
		profile.PartInventory = {}
	end
	return profile.PartInventory
end

local function returnPartToInventory(partInv: { [string]: number }, partId: string?)
	if typeof(partId) == "string" and #partId > 0 then
		partInv[partId] = (partInv[partId] or 0) + 1
	end
end

local function isCustomPCInOffice(profile: any, pcId: string): boolean
	if typeof(profile.GridSlots) ~= "table" then
		return false
	end
	for _, slotItemId in profile.GridSlots do
		if slotItemId == pcId then
			return true
		end
	end
	return false
end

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
	local partInv = ensurePartInventory(profile)
	local currentCount = partInv[def.Id] or 0
	local newCount = currentCount + 1
	partInv[def.Id] = newCount

	return true, nil, def, newCount, nil
end

function PCBuilderService.InstallPart(
	profile: any,
	partId: any
): (boolean, string?, PCPartCatalog.PCPartDef?, string?)
	if typeof(partId) ~= "string" or #partId == 0 or #partId > 40 then
		return false, "INVALID_PART", nil, "Invalid PC part"
	end

	local def = PCPartCatalog.GetPart(partId)
	if not def then
		return false, "UNKNOWN_PART", nil, "Unknown PC part"
	end

	local partInv = ensurePartInventory(profile)
	local owned = partInv[def.Id] or 0
	if owned < 1 then
		return false, "NOT_OWNED", nil, "You do not own this part"
	end

	local wb = ensureWorkbench(profile)
	local partsMap = wb.Parts :: { [string]: any }

	if def.Category ~= "Case" and not partsMap.Case then
		return false, "NEED_CASE", nil, "Install a Case first!"
	end
	if
		(def.Category == "CPU" or def.Category == "VGA" or def.Category == "RAM")
		and not partsMap.Motherboard
	then
		return false, "NEED_MOTHERBOARD", nil, "Install a Motherboard first!"
	end

	if owned - 1 <= 0 then
		partInv[def.Id] = nil
	else
		partInv[def.Id] = owned - 1
	end

	local previousId = partsMap[def.Category]
	if typeof(previousId) == "string" then
		returnPartToInventory(partInv, previousId)
	end
	partsMap[def.Category] = def.Id

	return true, nil, def, nil
end

function PCBuilderService.RemovePart(
	profile: any,
	category: any
): (boolean, string?, { string }?, string?)
	if not PCPartCatalog.IsValidCategory(category) then
		return false, "INVALID_CATEGORY", nil, "Invalid part slot"
	end

	local wb = ensureWorkbench(profile)
	local partsMap = wb.Parts :: { [string]: any }
	if partsMap[category] == nil then
		return false, "SLOT_EMPTY", nil, "Slot is already empty"
	end

	local partInv = ensurePartInventory(profile)
	local removedIds: { string } = {}

	local function popCategory(cat: PCPartCatalog.PartCategory)
		local pid = partsMap[cat]
		if typeof(pid) == "string" then
			returnPartToInventory(partInv, pid)
			table.insert(removedIds, pid)
			partsMap[cat] = nil
		end
	end

	if category == "Case" then
		for _, cat in PCPartCatalog.Categories do
			popCategory(cat)
		end
		wb.EditingPCId = nil
		wb.EditingName = nil
		wb.Parts = {}
	elseif category == "Motherboard" then
		for _, cat in { "Motherboard", "CPU", "VGA", "RAM" } :: { PCPartCatalog.PartCategory } do
			popCategory(cat)
		end
	else
		popCategory(category :: PCPartCatalog.PartCategory)
	end

	return true, nil, removedIds, nil
end

function PCBuilderService.FinishBuild(
	profile: any,
	customName: any,
	userId: number?
): (boolean, string?, PCPartCatalog.CustomPCRecord?, boolean?, string?)
	local wb = ensureWorkbench(profile)
	local ok, errCode, errMsg = PCPartCatalog.ValidateBuild(wb.Parts)
	if not ok then
		return false, errCode, nil, nil, errMsg or "PC build is incomplete"
	end

	if typeof(profile.CustomPCs) ~= "table" then
		profile.CustomPCs = {}
	end
	local customPCs = profile.CustomPCs :: { [string]: PCPartCatalog.CustomPCRecord }

	local isUpdate = typeof(wb.EditingPCId) == "string"
		and #wb.EditingPCId > 0
		and customPCs[wb.EditingPCId] == nil

	local trimmedName = ""
	if typeof(customName) == "string" then
		local noCtrl = string.gsub(customName, "[%c]", "")
		local trimmed = string.gsub(noCtrl, "^%s*(.-)%s*$", "%1")
		trimmed = string.gsub(trimmed, "%s+", " ")
		trimmedName = string.sub(trimmed, 1, 24)
	end

	if not isUpdate and #trimmedName == 0 then
		return false, "NEED_NAME", nil, nil, "Please name your PC before saving!"
	end

	local resolvedName = trimmedName
	if #resolvedName > 0 and typeof(userId) == "number" and userId > 0 then
		local filterOk, filteredOrErr = pcall(function()
			local result = TextService:FilterStringAsync(resolvedName, userId, Enum.TextFilterContext.PublicChat)
			return result:GetNonChatStringForBroadcastAsync()
		end)
		if filterOk and typeof(filteredOrErr) == "string" then
			local cleanFiltered = string.sub(string.gsub(filteredOrErr, "^%s*(.-)%s*$", "%1"), 1, 24)
			if #cleanFiltered > 0 then
				resolvedName = cleanFiltered
			end
		end
	end

	if resolvedName == "" and isUpdate and typeof(wb.EditingName) == "string" and #wb.EditingName > 0 then
		resolvedName = string.sub(wb.EditingName, 1, 24)
	end
	if resolvedName == "" then
		resolvedName = "Custom PC"
	end

	local nextSeq = if typeof(profile.NextPCSeq) == "number" and profile.NextPCSeq >= 1
		then math.floor(profile.NextPCSeq)
		else 1

	local pcId = ""
	if isUpdate and typeof(wb.EditingPCId) == "string" then
		pcId = wb.EditingPCId
	else
		pcId = "pc_" .. tostring(nextSeq)
		while customPCs[pcId] ~= nil do
			nextSeq += 1
			pcId = "pc_" .. tostring(nextSeq)
		end
		nextSeq += 1
		profile.NextPCSeq = nextSeq
	end

	local record: PCPartCatalog.CustomPCRecord = {
		Id = pcId,
		Name = resolvedName,
		Parts = table.clone(wb.Parts) :: PCPartCatalog.PCBuildSlots,
	}
	customPCs[pcId] = record

	profile.WorkbenchPC = {
		EditingPCId = nil,
		EditingName = nil,
		Parts = {},
	}

	return true, nil, record, isUpdate, nil
end

function PCBuilderService.LoadPCForEdit(
	profile: any,
	pcId: any
): (boolean, string?, PCPartCatalog.CustomPCRecord?, string?)
	if typeof(pcId) ~= "string" or #pcId == 0 or #pcId > 40 then
		return false, "INVALID_PC", nil, "Invalid custom PC"
	end
	if typeof(profile.CustomPCs) ~= "table" then
		return false, "UNKNOWN_PC", nil, "Custom PC not found"
	end

	local rec = profile.CustomPCs[pcId] :: PCPartCatalog.CustomPCRecord?
	if not rec then
		return false, "UNKNOWN_PC", nil, "Custom PC not found"
	end
	if isCustomPCInOffice(profile, pcId) then
		return false, "PC_IN_OFFICE", nil, "Store this PC from your office first!"
	end

	local wb = ensureWorkbench(profile)
	if next(wb.Parts :: { [any]: any }) ~= nil then
		return false, "BENCH_OCCUPIED", nil, "Finish or clear your current workbench first!"
	end

	profile.CustomPCs[pcId] = nil
	profile.WorkbenchPC = {
		EditingPCId = rec.Id,
		EditingName = rec.Name,
		Parts = table.clone(rec.Parts) :: PCPartCatalog.PCBuildSlots,
	}

	return true, nil, rec, nil
end

return PCBuilderService
