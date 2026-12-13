--!strict
local ItemCatalog = {}

ItemCatalog.StarterCash = 100
ItemCatalog.BaseMaxSlop = 100
ItemCatalog.TickInterval = 1
ItemCatalog.Categories = { "PCs", "Parts", "Workers" }

export type ItemDefinition = {
	Id: string,
	Name: string,
	Category: "PCs" | "Parts" | "Workers",
	Price: number,
	SlopPerClick: number?,
	AutoBaseSlopPerSecond: number?,
	AdjacentSpeedBonus: number?,
	StorageBonus: number?,
	WorkerAutoMultiplier: number?,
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
	ai_server_rack = {
		Id = "ai_server_rack",
		Name = "AI Server Rack",
		Category = "PCs",
		Price = 1800,
		SlopPerClick = 75,
		AutoBaseSlopPerSecond = 75,
		StatLabel = "+75/click | Auto 75/s",
		Order = 3,
		AccentHex = "#FF4FD8",
		IconText = "AI",
	},
	cooling_fan = {
		Id = "cooling_fan",
		Name = "Cooling Fan",
		Category = "Parts",
		Price = 250,
		AdjacentSpeedBonus = 0.5,
		StatLabel = "Adj. PC +50%",
		Order = 1,
		AccentHex = "#38E8FF",
		IconText = "FAN",
	},
	ssd_storage = {
		Id = "ssd_storage",
		Name = "SSD Storage",
		Category = "Parts",
		Price = 350,
		StorageBonus = 150,
		StatLabel = "+150 Max Slop",
		Order = 2,
		AccentHex = "#39FF88",
		IconText = "SSD",
	},
	liquid_cooler = {
		Id = "liquid_cooler",
		Name = "Liquid Cooler",
		Category = "Parts",
		Price = 1200,
		AdjacentSpeedBonus = 1.0,
		StatLabel = "Adj. PC +100%",
		Order = 3,
		AccentHex = "#38E8FF",
		IconText = "LIQ",
	},
	intern = {
		Id = "intern",
		Name = "Intern",
		Category = "Workers",
		Price = 300,
		WorkerAutoMultiplier = 1.0,
		StatLabel = "Auto PC x1.0",
		Order = 1,
		AccentHex = "#FFD147",
		IconText = "INT",
	},
	prompt_engineer = {
		Id = "prompt_engineer",
		Name = "Prompt Engineer",
		Category = "Workers",
		Price = 1100,
		WorkerAutoMultiplier = 2.0,
		StatLabel = "Auto PC x2.0",
		Order = 2,
		AccentHex = "#FFD147",
		IconText = "PRO",
	},
	ai_architect = {
		Id = "ai_architect",
		Name = "AI Architect",
		Category = "Workers",
		Price = 3500,
		WorkerAutoMultiplier = 3.5,
		StatLabel = "Auto PC x3.5",
		Order = 3,
		AccentHex = "#FF4FD8",
		IconText = "ARC",
	},
} :: { [string]: ItemDefinition }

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

function ItemCatalog.IsPart(itemId: string?): boolean
	if typeof(itemId) ~= "string" then
		return false
	end
	local def = ItemCatalog.Items[itemId]
	return def ~= nil and def.Category == "Parts"
end

function ItemCatalog.IsWorker(itemId: string?): boolean
	if typeof(itemId) ~= "string" then
		return false
	end
	local def = ItemCatalog.Items[itemId]
	return def ~= nil and def.Category == "Workers"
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