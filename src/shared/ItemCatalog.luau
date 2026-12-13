--!strict
local ItemCatalog = {}

ItemCatalog.StarterCash = 100
ItemCatalog.BaseMaxSlop = 100
ItemCatalog.TickInterval = 1
ItemCatalog.Categories = { "PCs", "Servers" }

export type ItemDefinition = {
	Id: string,
	Name: string,
	Category: "PCs" | "Servers",
	Price: number,
	SlopPerClick: number?,
	AutoBaseSlopPerSecond: number?,
	GlobalSpeedBonus: number?,
	StorageBonus: number?,
	StatLabel: string,
	Order: number,
	AccentHex: string,
	IconText: string,
}

ItemCatalog.Items = {
	potato_pc = {
		Id = "potato_pc",
		Name = "Potato PC",
		Category = "PCs",
		Price = 100,
		SlopPerClick = 5,
		AutoBaseSlopPerSecond = 5,
		StatLabel = "+5/click | Auto 5/s",
		Order = 1,
		AccentHex = "#39FF88",
		IconText = "PC",
	},
	gamer_rig = {
		Id = "gamer_rig",
		Name = "Gamer Rig",
		Category = "PCs",
		Price = 450,
		SlopPerClick = 20,
		AutoBaseSlopPerSecond = 20,
		StatLabel = "+20/click | Auto 20/s",
		Order = 2,
		AccentHex = "#38E8FF",
		IconText = "RIG",
	},
	quantum_pc = {
		Id = "quantum_pc",
		Name = "Quantum PC",
		Category = "PCs",
		Price = 1800,
		SlopPerClick = 75,
		AutoBaseSlopPerSecond = 75,
		StatLabel = "+75/click | Auto 75/s",
		Order = 3,
		AccentHex = "#FF4FD8",
		IconText = "QPC",
	},
	mini_server = {
		Id = "mini_server",
		Name = "Mini Server",
		Category = "Servers",
		Price = 300,
		StorageBonus = 150,
		GlobalSpeedBonus = 0.25,
		StatLabel = "+150 Slop | +25% PCs",
		Order = 1,
		AccentHex = "#38E8FF",
		IconText = "SRV",
	},
	cloud_server = {
		Id = "cloud_server",
		Name = "Cloud Server",
		Category = "Servers",
		Price = 950,
		StorageBonus = 400,
		GlobalSpeedBonus = 0.60,
		StatLabel = "+400 Slop | +60% PCs",
		Order = 2,
		AccentHex = "#39FF88",
		IconText = "CLD",
	},
	quantum_server = {
		Id = "quantum_server",
		Name = "Quantum Server",
		Category = "Servers",
		Price = 2800,
		StorageBonus = 1000,
		GlobalSpeedBonus = 1.25,
		StatLabel = "+1K Slop | +125% PCs",
		Order = 3,
		AccentHex = "#FF4FD8",
		IconText = "QSR",
	},
} :: { [string]: ItemDefinition }

ItemCatalog.LegacyRefundPrices = {
	cooling_fan = 250,
	ssd_storage = 350,
	liquid_cooler = 1200,
} :: { [string]: number }

ItemCatalog.LegacyItemRenames = {
	ai_server_rack = "quantum_pc",
} :: { [string]: string }

function ItemCatalog.GetItem(itemId: string): ItemDefinition?
	return ItemCatalog.Items[itemId]
end

function ItemCatalog.IsPC(itemId: string?): boolean
	if typeof(itemId) ~= "string" then
		return false
	end
	local def = ItemCatalog.Items[itemId]
	return def ~= nil and def.Category == "PCs"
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