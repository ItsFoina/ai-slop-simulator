--!strict
local ItemCatalog = {}

ItemCatalog.StarterCash = 100
ItemCatalog.BaseMaxSlop = 150
ItemCatalog.TickInterval = 1
ItemCatalog.Categories = { "Servers" }

export type ItemDefinition = {
	Id: string,
	Name: string,
	Category: "Servers",
	Price: number,
	GlobalSpeedBonus: number?,
	StorageBonus: number?,
	StatLabel: string,
	Order: number,
	AccentHex: string,
	IconText: string,
}

ItemCatalog.Items = {
	mini_server = {
		Id = "mini_server",
		Name = "Mini Server",
		Category = "Servers",
		Price = 650,
		StorageBonus = 400,
		GlobalSpeedBonus = 0.20,
		StatLabel = "+400 Slop | +20% PCs",
		Order = 1,
		AccentHex = "#38E8FF",
		IconText = "SRV",
	},
	cloud_server = {
		Id = "cloud_server",
		Name = "Cloud Server",
		Category = "Servers",
		Price = 4500,
		StorageBonus = 2200,
		GlobalSpeedBonus = 0.45,
		StatLabel = "+2.2K Slop | +45% PCs",
		Order = 2,
		AccentHex = "#39FF88",
		IconText = "CLD",
	},
	quantum_server = {
		Id = "quantum_server",
		Name = "Quantum Server",
		Category = "Servers",
		Price = 28000,
		StorageBonus = 12000,
		GlobalSpeedBonus = 0.85,
		StatLabel = "+12K Slop | +85% PCs",
		Order = 3,
		AccentHex = "#FF4FD8",
		IconText = "QSR",
	},
} :: { [string]: ItemDefinition }

ItemCatalog.LegacyRefundPrices = {
	cooling_fan = 250,
	ssd_storage = 350,
	liquid_cooler = 1200,
	potato_pc = 100,
	gamer_rig = 450,
	quantum_pc = 1800,
} :: { [string]: number }

ItemCatalog.LegacyItemRenames = {
	ai_server_rack = "quantum_pc",
} :: { [string]: string }

function ItemCatalog.GetItem(itemId: string): ItemDefinition?
	return ItemCatalog.Items[itemId]
end

function ItemCatalog.IsPC(itemId: string?): boolean
	return typeof(itemId) == "string" and string.match(itemId, "^pc_%d+$") ~= nil
end

function ItemCatalog.IsServer(itemId: string?): boolean
	if typeof(itemId) ~= "string" then
		return false
	end
	local def = ItemCatalog.Items[itemId]
	return def ~= nil and def.Category == "Servers"
end

function ItemCatalog.GetByCategory(category: string): { ItemDefinition }
	local list: { ItemDefinition } = {}
	for _, def in ItemCatalog.Items do
		if def.Category == category then
			table.insert(list, def)
		end
	end
	table.sort(list, function(a, b)
		return a.Order < b.Order
	end)
	return list
end

function ItemCatalog.CountInventory(inventory: { [string]: number }?): number
	if typeof(inventory) ~= "table" then
		return 0
	end
	local total = 0
	for itemId, count in inventory do
		if ItemCatalog.Items[itemId] and typeof(count) == "number" and count > 0 then
			total += math.floor(count)
		end
	end
	return total
end

function ItemCatalog.FormatNumber(value: number): string
	local absVal = math.abs(value)
	local sign = if value < 0 then "-" else ""

	local suffixes = {
		{ Threshold = 1e12, Suffix = "T" },
		{ Threshold = 1e9, Suffix = "B" },
		{ Threshold = 1e6, Suffix = "M" },
		{ Threshold = 1e3, Suffix = "K" },
	}

	for _, entry in suffixes do
		if absVal >= entry.Threshold then
			local scaled = absVal / entry.Threshold
			local formatted = string.format("%.2f", scaled)
			formatted = (string.gsub(formatted, "%.?0+$", ""))
			return sign .. formatted .. entry.Suffix
		end
	end

	if math.floor(absVal) == absVal then
		return sign .. tostring(math.floor(absVal))
	end
	local formatted = string.format("%.1f", absVal)
	formatted = (string.gsub(formatted, "%.0$", ""))
	return sign .. formatted
end

return ItemCatalog