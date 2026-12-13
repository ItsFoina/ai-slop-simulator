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
	SecondaryHex: string?,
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
		SecondaryHex = "#0EA5E9",
		IconText = "SRV",
	},
	cloud_server = {
		Id = "cloud_server",
		Name = "Cloud Server",
		Category = "Servers",
		Price = 2400,
		StorageBonus = 1800,
		GlobalSpeedBonus = 0.40,
		StatLabel = "+1.8K Slop | +40% PCs",
		Order = 2,
		AccentHex = "#39FF88",
		SecondaryHex = "#38E8FF",
		IconText = "CLD",
	},
	quantum_server = {
		Id = "quantum_server",
		Name = "Quantum Server",
		Category = "Servers",
		Price = 8500,
		StorageBonus = 8000,
		GlobalSpeedBonus = 0.65,
		StatLabel = "+8K Slop | +65% PCs",
		Order = 3,
		AccentHex = "#FF4FD8",
		SecondaryHex = "#38E8FF",
		IconText = "QSR",
	},
	neural_server = {
		Id = "neural_server",
		Name = "Neural Cluster",
		Category = "Servers",
		Price = 28000,
		StorageBonus = 30000,
		GlobalSpeedBonus = 0.90,
		StatLabel = "+30K Slop | +90% PCs",
		Order = 4,
		AccentHex = "#60A5FA",
		SecondaryHex = "#38E8FF",
		IconText = "NRL",
	},
	hyper_server = {
		Id = "hyper_server",
		Name = "HyperScale Rack",
		Category = "Servers",
		Price = 85000,
		StorageBonus = 100000,
		GlobalSpeedBonus = 1.15,
		StatLabel = "+100K Slop | +115% PCs",
		Order = 5,
		AccentHex = "#2DD4BF",
		SecondaryHex = "#39FF88",
		IconText = "HYP",
	},
	cryo_server = {
		Id = "cryo_server",
		Name = "Cryo-Core Array",
		Category = "Servers",
		Price = 250000,
		StorageBonus = 320000,
		GlobalSpeedBonus = 1.40,
		StatLabel = "+320K Slop | +140% PCs",
		Order = 6,
		AccentHex = "#22D3EE",
		SecondaryHex = "#A5F3FC",
		IconText = "CRY",
	},
	photonic_server = {
		Id = "photonic_server",
		Name = "Photonic Mainframe",
		Category = "Servers",
		Price = 720000,
		StorageBonus = 1000000,
		GlobalSpeedBonus = 1.70,
		StatLabel = "+1M Slop | +170% PCs",
		Order = 7,
		AccentHex = "#FACC15",
		SecondaryHex = "#38E8FF",
		IconText = "PHT",
	},
	fusion_server = {
		Id = "fusion_server",
		Name = "Fusion Compute Node",
		Category = "Servers",
		Price = 2100000,
		StorageBonus = 3000000,
		GlobalSpeedBonus = 2.00,
		StatLabel = "+3M Slop | +200% PCs",
		Order = 8,
		AccentHex = "#FB923C",
		SecondaryHex = "#FACC15",
		IconText = "FUS",
	},
	singularity_server = {
		Id = "singularity_server",
		Name = "Singularity Rack",
		Category = "Servers",
		Price = 6000000,
		StorageBonus = 9000000,
		GlobalSpeedBonus = 2.30,
		StatLabel = "+9M Slop | +230% PCs",
		Order = 9,
		AccentHex = "#A855F7",
		SecondaryHex = "#EC4899",
		IconText = "SNG",
	},
	nebula_server = {
		Id = "nebula_server",
		Name = "Nebula Data Spire",
		Category = "Servers",
		Price = 17000000,
		StorageBonus = 25000000,
		GlobalSpeedBonus = 2.60,
		StatLabel = "+25M Slop | +260% PCs",
		Order = 10,
		AccentHex = "#EC4899",
		SecondaryHex = "#A855F7",
		IconText = "NEB",
	},
	tachyon_server = {
		Id = "tachyon_server",
		Name = "Tachyon Relay Core",
		Category = "Servers",
		Price = 48000000,
		StorageBonus = 65000000,
		GlobalSpeedBonus = 2.90,
		StatLabel = "+65M Slop | +290% PCs",
		Order = 11,
		AccentHex = "#34D399",
		SecondaryHex = "#38E8FF",
		IconText = "TCH",
	},
	void_server = {
		Id = "void_server",
		Name = "Void Matrix Vault",
		Category = "Servers",
		Price = 135000000,
		StorageBonus = 160000000,
		GlobalSpeedBonus = 3.20,
		StatLabel = "+160M Slop | +320% PCs",
		Order = 12,
		AccentHex = "#818CF8",
		SecondaryHex = "#C084FC",
		IconText = "VOD",
	},
	chronos_server = {
		Id = "chronos_server",
		Name = "Chronos Time-Server",
		Category = "Servers",
		Price = 380000000,
		StorageBonus = 400000000,
		GlobalSpeedBonus = 3.50,
		StatLabel = "+400M Slop | +350% PCs",
		Order = 13,
		AccentHex = "#FBBF24",
		SecondaryHex = "#FDE047",
		IconText = "CHR",
	},
	aether_server = {
		Id = "aether_server",
		Name = "Aether Cloud Citadel",
		Category = "Servers",
		Price = 1100000000,
		StorageBonus = 1000000000,
		GlobalSpeedBonus = 3.85,
		StatLabel = "+1B Slop | +385% PCs",
		Order = 14,
		AccentHex = "#F472B6",
		SecondaryHex = "#38E8FF",
		IconText = "AET",
	},
	omega_server = {
		Id = "omega_server",
		Name = "Omega Slop Monolith",
		Category = "Servers",
		Price = 3200000000,
		StorageBonus = 2500000000,
		GlobalSpeedBonus = 4.20,
		StatLabel = "+2.5B Slop | +420% PCs",
		Order = 15,
		AccentHex = "#FFD147",
		SecondaryHex = "#FF4FD8",
		IconText = "OMG",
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
		{ Threshold = 1e15, Suffix = "Q" },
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