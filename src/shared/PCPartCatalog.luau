--!strict
local PCPartCatalog = {}

export type PartCategory = "Case" | "Motherboard" | "CPU" | "VGA" | "RAM" | "PSU"

export type PCPartDef = {
	Id: string,
	Name: string,
	Category: PartCategory,
	Tier: number,
	Price: number,
	Watts: number,
	SlopPerClick: number?,
	AutoBaseSlopPerSecond: number?,
	SpeedBonus: number?,
	MoboBonus: number?,
	CaseBonus: number?,
	WattCapacity: number?,
	StatLabel: string,
	AccentHex: string,
	VisualColorHex: string,
	IconText: string,
}

export type PCBuildSlots = {
	Case: string?,
	Motherboard: string?,
	CPU: string?,
	VGA: string?,
	RAM: string?,
	PSU: string?,
}

export type CustomPCRecord = {
	Id: string,
	Name: string,
	Parts: PCBuildSlots,
}

export type WorkbenchState = {
	EditingPCId: string?,
	EditingName: string?,
	Parts: PCBuildSlots,
}

export type ComputedPCStats = {
	BaseClick: number,
	BaseAuto: number,
	BonusMultiplier: number,
	SlopPerClick: number,
	AutoBaseSlopPerSecond: number,
	TotalWatts: number,
	WattCapacity: number,
	MissingCategories: { PartCategory },
	IsPowerValid: boolean,
	IsComplete: boolean,
}

PCPartCatalog.Categories = {
	"Case",
	"Motherboard",
	"CPU",
	"VGA",
	"RAM",
	"PSU",
} :: { PartCategory }

PCPartCatalog.CategoryLabels = {
	Case = "Case",
	Motherboard = "Mobo",
	CPU = "CPU",
	VGA = "VGA",
	RAM = "RAM",
	PSU = "PSU",
} :: { [PartCategory]: string }

PCPartCatalog.Parts = {
	-- Case (3 tiers)
	case_office = {
		Id = "case_office",
		Name = "Basic Tower Case",
		Category = "Case",
		Tier = 1,
		Price = 75,
		Watts = 0,
		CaseBonus = 0,
		StatLabel = "Starter Frame • +0%",
		AccentHex = "#94A3B8",
		VisualColorHex = "#273145",
		IconText = "CAS",
	},
	case_airflow = {
		Id = "case_airflow",
		Name = "Mesh Airflow Case",
		Category = "Case",
		Tier = 2,
		Price = 650,
		Watts = 0,
		CaseBonus = 0.12,
		StatLabel = "Airflow +12% Output",
		AccentHex = "#38E8FF",
		VisualColorHex = "#1E293B",
		IconText = "AIR",
	},
	case_quantum = {
		Id = "case_quantum",
		Name = "Quantum Glass Case",
		Category = "Case",
		Tier = 3,
		Price = 5000,
		Watts = 0,
		CaseBonus = 0.25,
		StatLabel = "Quantum +25% Output",
		AccentHex = "#A855F7",
		VisualColorHex = "#1E1433",
		IconText = "QCS",
	},

	-- Motherboard (3 tiers)
	mobo_basic = {
		Id = "mobo_basic",
		Name = "Micro-ATX Board",
		Category = "Motherboard",
		Tier = 1,
		Price = 90,
		Watts = 35,
		MoboBonus = 0,
		StatLabel = "Base Board • 35W",
		AccentHex = "#39FF88",
		VisualColorHex = "#1E3A2F",
		IconText = "ATX",
	},
	mobo_pro = {
		Id = "mobo_pro",
		Name = "Pro ATX Z-Board",
		Category = "Motherboard",
		Tier = 2,
		Price = 850,
		Watts = 55,
		MoboBonus = 0.18,
		StatLabel = "+18% Output • 55W",
		AccentHex = "#38E8FF",
		VisualColorHex = "#1E3A5F",
		IconText = "PRO",
	},
	mobo_quantum = {
		Id = "mobo_quantum",
		Name = "Quantum AI E-ATX",
		Category = "Motherboard",
		Tier = 3,
		Price = 6500,
		Watts = 80,
		MoboBonus = 0.32,
		StatLabel = "+32% Output • 80W",
		AccentHex = "#A855F7",
		VisualColorHex = "#3B175E",
		IconText = "QMB",
	},

	-- CPU (3 tiers)
	cpu_dual = {
		Id = "cpu_dual",
		Name = "DualCore 2100",
		Category = "CPU",
		Tier = 1,
		Price = 120,
		Watts = 65,
		SlopPerClick = 4,
		AutoBaseSlopPerSecond = 4,
		StatLabel = "+4 Clk / 4s • 65W",
		AccentHex = "#38E8FF",
		VisualColorHex = "#38E8FF",
		IconText = "CPU",
	},
	cpu_hexa = {
		Id = "cpu_hexa",
		Name = "HexaCore X600",
		Category = "CPU",
		Tier = 2,
		Price = 1250,
		Watts = 125,
		SlopPerClick = 12,
		AutoBaseSlopPerSecond = 12,
		StatLabel = "+12 Clk / 12s • 125W",
		AccentHex = "#39FF88",
		VisualColorHex = "#39FF88",
		IconText = "X6",
	},
	cpu_thread = {
		Id = "cpu_thread",
		Name = "SlopRipper 64-Core",
		Category = "CPU",
		Tier = 3,
		Price = 10500,
		Watts = 240,
		SlopPerClick = 32,
		AutoBaseSlopPerSecond = 36,
		StatLabel = "+32 Clk / 36s • 240W",
		AccentHex = "#FF4FD8",
		VisualColorHex = "#A855F7",
		IconText = "64C",
	},

	-- VGA (3 tiers)
	vga_budget = {
		Id = "vga_budget",
		Name = "GT 710 Slop",
		Category = "VGA",
		Tier = 1,
		Price = 130,
		Watts = 75,
		SlopPerClick = 3,
		AutoBaseSlopPerSecond = 5,
		StatLabel = "+3 Clk / 5s • 75W",
		AccentHex = "#FF4FD8",
		VisualColorHex = "#334155",
		IconText = "VGA",
	},
	vga_rtx = {
		Id = "vga_rtx",
		Name = "RTX 4060 Turbo",
		Category = "VGA",
		Tier = 2,
		Price = 1550,
		Watts = 200,
		SlopPerClick = 10,
		AutoBaseSlopPerSecond = 16,
		StatLabel = "+10 Clk / 16s • 200W",
		AccentHex = "#FF4FD8",
		VisualColorHex = "#0EA5E9",
		IconText = "RTX",
	},
	vga_ai = {
		Id = "vga_ai",
		Name = "RTX 5090 AI Titan",
		Category = "VGA",
		Tier = 3,
		Price = 13500,
		Watts = 450,
		SlopPerClick = 28,
		AutoBaseSlopPerSecond = 48,
		StatLabel = "+28 Clk / 48s • 450W",
		AccentHex = "#FF4FD8",
		VisualColorHex = "#EC4899",
		IconText = "5090",
	},

	-- RAM (3 tiers)
	ram_8gb = {
		Id = "ram_8gb",
		Name = "8GB DDR4 Stick",
		Category = "RAM",
		Tier = 1,
		Price = 65,
		Watts = 15,
		SpeedBonus = 0.10,
		StatLabel = "+10% Speed • 15W",
		AccentHex = "#FFD147",
		VisualColorHex = "#22C55E",
		IconText = "8G",
	},
	ram_32gb = {
		Id = "ram_32gb",
		Name = "32GB DDR5 Kit",
		Category = "RAM",
		Tier = 2,
		Price = 650,
		Watts = 25,
		SpeedBonus = 0.22,
		StatLabel = "+22% Speed • 25W",
		AccentHex = "#FFD147",
		VisualColorHex = "#38E8FF",
		IconText = "32G",
	},
	ram_128gb = {
		Id = "ram_128gb",
		Name = "128GB ECC HyperRAM",
		Category = "RAM",
		Tier = 3,
		Price = 5000,
		Watts = 40,
		SpeedBonus = 0.40,
		StatLabel = "+40% Speed • 40W",
		AccentHex = "#FFD147",
		VisualColorHex = "#F59E0B",
		IconText = "128G",
	},

	-- PSU (3 tiers)
	psu_350w = {
		Id = "psu_350w",
		Name = "350W Bronze PSU",
		Category = "PSU",
		Tier = 1,
		Price = 70,
		Watts = 0,
		WattCapacity = 350,
		StatLabel = "350W Power Supply",
		AccentHex = "#F59E0B",
		VisualColorHex = "#1E293B",
		IconText = "350W",
	},
	psu_650w = {
		Id = "psu_650w",
		Name = "650W Gold PSU",
		Category = "PSU",
		Tier = 2,
		Price = 650,
		Watts = 0,
		WattCapacity = 650,
		StatLabel = "650W Power Supply",
		AccentHex = "#FFD147",
		VisualColorHex = "#334155",
		IconText = "650W",
	},
	psu_1200w = {
		Id = "psu_1200w",
		Name = "1200W Platinum PSU",
		Category = "PSU",
		Tier = 3,
		Price = 4500,
		Watts = 0,
		WattCapacity = 1200,
		StatLabel = "1200W Power Supply",
		AccentHex = "#39FF88",
		VisualColorHex = "#0F172A",
		IconText = "1.2K",
	},
} :: { [string]: PCPartDef }

local VALID_CATEGORIES: { [string]: boolean } = {}
for _, cat in PCPartCatalog.Categories do
	VALID_CATEGORIES[cat] = true
end

local function round2(value: number): number
	return math.floor(value * 100 + 0.5) / 100
end

function PCPartCatalog.GetPart(partId: any): PCPartDef?
	if typeof(partId) ~= "string" then
		return nil
	end
	return PCPartCatalog.Parts[partId]
end

function PCPartCatalog.IsValidCategory(category: any): boolean
	return typeof(category) == "string" and VALID_CATEGORIES[category] == true
end

function PCPartCatalog.IsPartInCategory(partId: any, category: PartCategory): boolean
	local def = PCPartCatalog.GetPart(partId)
	return def ~= nil and def.Category == category
end

function PCPartCatalog.GetByCategory(category: PartCategory): { PCPartDef }
	local list: { PCPartDef } = {}
	for _, def in PCPartCatalog.Parts do
		if def.Category == category then
			table.insert(list, def)
		end
	end
	table.sort(list, function(a, b)
		if a.Tier ~= b.Tier then
			return a.Tier < b.Tier
		end
		return a.Price < b.Price
	end)
	return list
end

function PCPartCatalog.ComputePCStats(parts: PCBuildSlots?): ComputedPCStats
	local clean = if typeof(parts) == "table" then parts else ({} :: PCBuildSlots)
	local baseClick = 0
	local baseAuto = 0
	local caseBonus = 0
	local moboBonus = 0
	local ramBonus = 0
	local totalWatts = 0
	local wattCapacity = 0
	local missing: { PartCategory } = {}

	for _, category in PCPartCatalog.Categories do
		local partId = (clean :: { [string]: any })[category]
		local def = PCPartCatalog.GetPart(partId)
		if not def or def.Category ~= category then
			table.insert(missing, category)
		else
			totalWatts += def.Watts or 0
			baseClick += def.SlopPerClick or 0
			baseAuto += def.AutoBaseSlopPerSecond or 0
			caseBonus += def.CaseBonus or 0
			moboBonus += def.MoboBonus or 0
			ramBonus += def.SpeedBonus or 0
			if def.WattCapacity and def.WattCapacity > wattCapacity then
				wattCapacity = def.WattCapacity
			end
		end
	end

	local bonusMultiplier = round2(1 + caseBonus + moboBonus + ramBonus)
	local slopPerClick = round2(baseClick * bonusMultiplier)
	local autoPerSec = round2(baseAuto * bonusMultiplier)
	local isPowerValid = (wattCapacity > 0 and totalWatts <= wattCapacity)
	local isComplete = (#missing == 0 and isPowerValid)

	return {
		BaseClick = baseClick,
		BaseAuto = baseAuto,
		BonusMultiplier = bonusMultiplier,
		SlopPerClick = slopPerClick,
		AutoBaseSlopPerSecond = autoPerSec,
		TotalWatts = totalWatts,
		WattCapacity = wattCapacity,
		MissingCategories = missing,
		IsPowerValid = isPowerValid,
		IsComplete = isComplete,
	}
end

function PCPartCatalog.IsCustomPCId(itemId: any): boolean
	return typeof(itemId) == "string" and string.match(itemId, "^pc_%d+$") ~= nil
end

function PCPartCatalog.GetCustomPC(
	customPCs: { [string]: CustomPCRecord }?,
	pcId: any
): CustomPCRecord?
	if typeof(customPCs) ~= "table" or typeof(pcId) ~= "string" then
		return nil
	end
	local rec = customPCs[pcId]
	if typeof(rec) == "table" and typeof(rec.Parts) == "table" then
		return rec
	end
	return nil
end

function PCPartCatalog.ValidateBuild(parts: PCBuildSlots?): (boolean, string?, string?)
	local stats = PCPartCatalog.ComputePCStats(parts)
	if #stats.MissingCategories > 0 then
		local names: { string } = {}
		for _, cat in stats.MissingCategories do
			table.insert(names, PCPartCatalog.CategoryLabels[cat] or cat)
		end
		return false, "INCOMPLETE_PARTS", "Missing: " .. table.concat(names, ", ")
	end
	if not stats.IsPowerValid then
		return false,
			"INSUFFICIENT_POWER",
			string.format("Needs %dW, PSU provides %dW", stats.TotalWatts, stats.WattCapacity)
	end
	return true, nil, nil
end

return PCPartCatalog
