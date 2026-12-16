--!strict
local PCPartData = {}

export type TierVisual = {
	AccentHex: string,
	ChassisHex: string,
	HighlightHex: string,
}

export type CaseRow = {
	Id: string,
	Name: string,
	Price: number,
	Bonus: number,
	Icon: string,
	CustomStat: string?,
}

export type MoboRow = {
	Id: string,
	Name: string,
	Price: number,
	Watts: number,
	Bonus: number,
	Icon: string,
}

export type ComputeRow = {
	Id: string,
	Name: string,
	Price: number,
	Watts: number,
	Click: number,
	Auto: number,
	Icon: string,
}

export type RamRow = {
	Id: string,
	Name: string,
	Price: number,
	Watts: number,
	Bonus: number,
	Icon: string,
}

export type PsuRow = {
	Id: string,
	Name: string,
	Price: number,
	Cap: number,
	Icon: string,
}

PCPartData.TierPalette = {
	[1] = { AccentHex = "#94A3B8", ChassisHex = "#334155", HighlightHex = "#CBD5E1" },
	[2] = { AccentHex = "#94A3B8", ChassisHex = "#273145", HighlightHex = "#CBD5E1" },
	[3] = { AccentHex = "#CBD5E1", ChassisHex = "#334155", HighlightHex = "#94A3B8" },
	[4] = { AccentHex = "#38BDF8", ChassisHex = "#1E293B", HighlightHex = "#60A5FA" },
	[5] = { AccentHex = "#38E8FF", ChassisHex = "#162A45", HighlightHex = "#0EA5E9" },
	[6] = { AccentHex = "#22D3EE", ChassisHex = "#14263C", HighlightHex = "#38E8FF" },
	[7] = { AccentHex = "#A855F7", ChassisHex = "#1E1B3A", HighlightHex = "#38E8FF" },
	[8] = { AccentHex = "#C084FC", ChassisHex = "#221842", HighlightHex = "#38E8FF" },
	[9] = { AccentHex = "#A855F7", ChassisHex = "#2E1065", HighlightHex = "#EC4899" },
	[10] = { AccentHex = "#FACC15", ChassisHex = "#1E2636", HighlightHex = "#FFD147" },
	[11] = { AccentHex = "#FFD147", ChassisHex = "#172536", HighlightHex = "#38E8FF" },
	[12] = { AccentHex = "#FBBF24", ChassisHex = "#141923", HighlightHex = "#38BDF8" },
	[13] = { AccentHex = "#F97316", ChassisHex = "#2B1610", HighlightHex = "#EF4444" },
	[14] = { AccentHex = "#FF4FD8", ChassisHex = "#2A123C", HighlightHex = "#38E8FF" },
	[15] = { AccentHex = "#FFD147", ChassisHex = "#0F172A", HighlightHex = "#FF4FD8" },
} :: { [number]: TierVisual }

PCPartData.Cases = {
	{ Id = "case_office", Name = "Cardboard Box Rig", Price = 75, Bonus = 0, Icon = "BOX", CustomStat = "Starter Frame • +0%" },
	{ Id = "case_airflow", Name = "Rusty Warnet Tower", Price = 320, Bonus = 0.12, Icon = "WRN" },
	{ Id = "case_quantum", Name = "Office Beige Box 99", Price = 1100, Bonus = 0.22, Icon = "B99" },
	{ Id = "case_t4", Name = "Budget Mesh Case", Price = 3100, Bonus = 0.30, Icon = "MSH" },
	{ Id = "case_t5", Name = "AirFlow S100", Price = 8500, Bonus = 0.38, Icon = "S100" },
	{ Id = "case_t6", Name = "Tempered Slop Mid-Tower", Price = 22500, Bonus = 0.46, Icon = "TMP" },
	{ Id = "case_t7", Name = "NZX-Slop H7 RGB", Price = 60000, Bonus = 0.55, Icon = "NZX" },
	{ Id = "case_t8", Name = "Lian-Slop O11 FishTank", Price = 155000, Bonus = 0.64, Icon = "O11" },
	{ Id = "case_t9", Name = "Corslair Crystal 5000X", Price = 400000, Bonus = 0.73, Icon = "5000X" },
	{ Id = "case_t10", Name = "Sultan Gold Vault", Price = 1040000, Bonus = 0.82, Icon = "GLD" },
	{ Id = "case_t11", Name = "Cryo-Air Tower", Price = 2650000, Bonus = 0.92, Icon = "CRY" },
	{ Id = "case_t12", Name = "Apex Megacorp Frame", Price = 6750000, Bonus = 1.02, Icon = "APX" },
	{ Id = "case_t13", Name = "Plasma Containment Rig", Price = 17500000, Bonus = 1.12, Icon = "PLS" },
	{ Id = "case_t14", Name = "Void-Prism Monolith", Price = 45500000, Bonus = 1.24, Icon = "VOD" },
	{ Id = "case_t15", Name = "Celestial RGB Case", Price = 117000000, Bonus = 1.38, Icon = "CEL" },
} :: { CaseRow }

PCPartData.Motherboards = {
	{ Id = "mobo_basic", Name = "Green Scrap PCB", Price = 90, Watts = 35, Bonus = 0, Icon = "PCB" },
	{ Id = "mobo_pro", Name = "Biostop H61 Micro", Price = 380, Watts = 55, Bonus = 0.16, Icon = "H61" },
	{ Id = "mobo_quantum", Name = "Asrocky B450 Basic", Price = 1350, Watts = 80, Bonus = 0.28, Icon = "B450" },
	{ Id = "mobo_t4", Name = "MS-Slop B550 Pro", Price = 3800, Watts = 100, Bonus = 0.38, Icon = "B550" },
	{ Id = "mobo_t5", Name = "GigaSlop Z590 Gaming", Price = 10500, Watts = 120, Bonus = 0.48, Icon = "Z590" },
	{ Id = "mobo_t6", Name = "ASlop TUF B650", Price = 28000, Watts = 140, Bonus = 0.58, Icon = "B650" },
	{ Id = "mobo_t7", Name = "ASlop ROG Sloprix Z790", Price = 74000, Watts = 165, Bonus = 0.68, Icon = "Z790" },
	{ Id = "mobo_t8", Name = "MS-Slop Megacorp ACE", Price = 190000, Watts = 190, Bonus = 0.78, Icon = "ACE" },
	{ Id = "mobo_t9", Name = "Aoruslop Master X", Price = 500000, Watts = 220, Bonus = 0.88, Icon = "AOR" },
	{ Id = "mobo_t10", Name = "SlopGod Z890 Golden", Price = 1280000, Watts = 250, Bonus = 0.98, Icon = "Z890" },
	{ Id = "mobo_t11", Name = "Workstation E-ATX Pro", Price = 3300000, Watts = 290, Bonus = 1.08, Icon = "EATX" },
	{ Id = "mobo_t12", Name = "NeuralBus Matrix Board", Price = 8350000, Watts = 340, Bonus = 1.18, Icon = "NRL" },
	{ Id = "mobo_t13", Name = "FusionCore Backplane", Price = 21500000, Watts = 400, Bonus = 1.28, Icon = "FUS" },
	{ Id = "mobo_t14", Name = "Qubit Lattice Mainboard", Price = 56000000, Watts = 480, Bonus = 1.40, Icon = "QUB" },
	{ Id = "mobo_t15", Name = "Omniverse Celestial Board", Price = 144000000, Watts = 560, Bonus = 1.54, Icon = "OMV" },
} :: { MoboRow }

PCPartData.CPUs = {
	{ Id = "cpu_dual", Name = "Celerot Inside 1-Core", Price = 120, Watts = 65, Click = 4, Auto = 4, Icon = "1C" },
	{ Id = "cpu_hexa", Name = "Pentium Slop Dual", Price = 520, Watts = 125, Click = 10, Auto = 10, Icon = "2C" },
	{ Id = "cpu_thread", Name = "InTelor Core i3-2100", Price = 1850, Watts = 240, Click = 22, Auto = 22, Icon = "i3" },
	{ Id = "cpu_t4", Name = "RySlop 3 3200G", Price = 5200, Watts = 300, Click = 42, Auto = 45, Icon = "R3" },
	{ Id = "cpu_t5", Name = "InTelor Core i5-10400F", Price = 14000, Watts = 360, Click = 82, Auto = 90, Icon = "i5" },
	{ Id = "cpu_t6", Name = "RySlop 5 5600X", Price = 38000, Watts = 440, Click = 160, Auto = 175, Icon = "R5" },
	{ Id = "cpu_t7", Name = "InTelor Core i7-12700K", Price = 100000, Watts = 520, Click = 310, Auto = 340, Icon = "i7" },
	{ Id = "cpu_t8", Name = "RySlop 7 7800X3D", Price = 260000, Watts = 620, Click = 590, Auto = 650, Icon = "R7" },
	{ Id = "cpu_t9", Name = "InTelor Core i9-14900KS", Price = 670000, Watts = 740, Click = 1150, Auto = 1250, Icon = "i9" },
	{ Id = "cpu_t10", Name = "SlopRipper 64-Core Gold", Price = 1720000, Watts = 880, Click = 2200, Auto = 2400, Icon = "64C" },
	{ Id = "cpu_t11", Name = "XeSlop Platinum 128C", Price = 4400000, Watts = 1050, Click = 4200, Auto = 4600, Icon = "128C" },
	{ Id = "cpu_t12", Name = "NeuralCore 512-Thread", Price = 11200000, Watts = 1250, Click = 8000, Auto = 8800, Icon = "512T" },
	{ Id = "cpu_t13", Name = "PlasmaCore X-9000", Price = 29000000, Watts = 1500, Click = 15200, Auto = 16800, Icon = "X9K" },
	{ Id = "cpu_t14", Name = "QubitMind Zero-K", Price = 75500000, Watts = 1800, Click = 29000, Auto = 32000, Icon = "QZK" },
	{ Id = "cpu_t15", Name = "OmegaSlop ∞ Singularity", Price = 194000000, Watts = 2200, Click = 56000, Auto = 62000, Icon = "OMG" },
} :: { ComputeRow }

PCPartData.VGAs = {
	{ Id = "vga_budget", Name = "TrashGPU Refurbished", Price = 130, Watts = 75, Click = 3, Auto = 5, Icon = "TRSH" },
	{ Id = "vga_rtx", Name = "SlopForce GT 730D", Price = 640, Watts = 200, Click = 9, Auto = 14, Icon = "730D" },
	{ Id = "vga_ai", Name = "GigaSlop GTX 750 Ti-ny", Price = 2300, Watts = 450, Click = 20, Auto = 32, Icon = "750T" },
	{ Id = "vga_t4", Name = "SlopForce GTX 1050 Lite", Price = 6500, Watts = 550, Click = 38, Auto = 68, Icon = "1050" },
	{ Id = "vga_t5", Name = "RadeSlop RX 580 Burner", Price = 17500, Watts = 680, Click = 74, Auto = 135, Icon = "580" },
	{ Id = "vga_t6", Name = "SlopForce GTX 1660 Super", Price = 47500, Watts = 820, Click = 145, Auto = 265, Icon = "1660" },
	{ Id = "vga_t7", Name = "SlopTX 3050 Budget", Price = 125000, Watts = 980, Click = 280, Auto = 510, Icon = "3050" },
	{ Id = "vga_t8", Name = "SlopTX 3070 Ti-tanic", Price = 330000, Watts = 1150, Click = 540, Auto = 980, Icon = "3070" },
	{ Id = "vga_t9", Name = "RadeSlop RX 7900 XTX-tra", Price = 840000, Watts = 1350, Click = 1020, Auto = 1880, Icon = "7900" },
	{ Id = "vga_t10", Name = "SlopTX 4090 Founders Gold", Price = 2180000, Watts = 1600, Click = 1950, Auto = 3600, Icon = "4090" },
	{ Id = "vga_t11", Name = "SlopTX 5090 AI Monster", Price = 5600000, Watts = 1900, Click = 3700, Auto = 6900, Icon = "5090" },
	{ Id = "vga_t12", Name = "NvidiSlop H100 Tensor", Price = 14200000, Watts = 2250, Click = 7100, Auto = 13200, Icon = "H100" },
	{ Id = "vga_t13", Name = "SlopCore B200 Inferno", Price = 37000000, Watts = 2700, Click = 13500, Auto = 25200, Icon = "B200" },
	{ Id = "vga_t14", Name = "QuantumX 9090 Overdrive", Price = 95500000, Watts = 3200, Click = 26000, Auto = 48000, Icon = "9090" },
	{ Id = "vga_t15", Name = "SlopGod RTX ∞ Celestial", Price = 245000000, Watts = 3800, Click = 50000, Auto = 93000, Icon = "GOD" },
} :: { ComputeRow }

PCPartData.RAMs = {
	{ Id = "ram_8gb", Name = "2GB Green Stick", Price = 65, Watts = 15, Bonus = 0.10, Icon = "2G" },
	{ Id = "ram_32gb", Name = "4GB DDR3 Value", Price = 280, Watts = 25, Bonus = 0.20, Icon = "4G" },
	{ Id = "ram_128gb", Name = "8GB DDR4 Barebones", Price = 1000, Watts = 40, Bonus = 0.35, Icon = "8G" },
	{ Id = "ram_t4", Name = "16GB RipSlop DDR4", Price = 2800, Watts = 50, Bonus = 0.47, Icon = "16G" },
	{ Id = "ram_t5", Name = "32GB VengeSlop Blue", Price = 7500, Watts = 60, Bonus = 0.59, Icon = "32G" },
	{ Id = "ram_t6", Name = "64GB HyperSlop Fury", Price = 20500, Watts = 75, Bonus = 0.71, Icon = "64G" },
	{ Id = "ram_t7", Name = "128GB TridentSlop RGB", Price = 53000, Watts = 90, Bonus = 0.82, Icon = "128G" },
	{ Id = "ram_t8", Name = "256GB Dominator Slop", Price = 140000, Watts = 110, Bonus = 0.93, Icon = "256G" },
	{ Id = "ram_t9", Name = "512GB ECC AI-Stack", Price = 360000, Watts = 130, Bonus = 1.04, Icon = "512G" },
	{ Id = "ram_t10", Name = "1TB Royal Gold RAM", Price = 930000, Watts = 150, Bonus = 1.15, Icon = "1TB" },
	{ Id = "ram_t11", Name = "2TB HBM3 HyperArray", Price = 2400000, Watts = 180, Bonus = 1.25, Icon = "2TB" },
	{ Id = "ram_t12", Name = "4TB Optical CryoRAM", Price = 6050000, Watts = 210, Bonus = 1.35, Icon = "4TB" },
	{ Id = "ram_t13", Name = "16TB Plasma Buffer", Price = 15800000, Watts = 250, Bonus = 1.45, Icon = "16T" },
	{ Id = "ram_t14", Name = "64TB Qubit Memory", Price = 41000000, Watts = 300, Bonus = 1.56, Icon = "64T" },
	{ Id = "ram_t15", Name = "1PB Rainbow Infinity RAM", Price = 105000000, Watts = 360, Bonus = 1.68, Icon = "1PB" },
} :: { RamRow }

PCPartData.PSUs = {
	{ Id = "psu_350w", Name = "200W Bomb PSU", Price = 70, Cap = 350, Icon = "200W" },
	{ Id = "psu_650w", Name = "350W Generic FireHazard", Price = 260, Cap = 650, Icon = "350W" },
	{ Id = "psu_1200w", Name = "450W Bronze Basic", Price = 900, Cap = 1200, Icon = "450W" },
	{ Id = "psu_t4", Name = "550W SlopPower 80+", Price = 2600, Cap = 1600, Icon = "550W" },
	{ Id = "psu_t5", Name = "650W Semi-Modular", Price = 7000, Cap = 2000, Icon = "650W" },
	{ Id = "psu_t6", Name = "750W Gold Modular", Price = 18500, Cap = 2500, Icon = "750W" },
	{ Id = "psu_t7", Name = "850W ThorSlop RGB", Price = 48000, Cap = 3200, Icon = "850W" },
	{ Id = "psu_t8", Name = "1000W Platinum Vault", Price = 125000, Cap = 4000, Icon = "1.0K" },
	{ Id = "psu_t9", Name = "1200W Titanium Pro", Price = 330000, Cap = 5000, Icon = "1.2K" },
	{ Id = "psu_t10", Name = "1600W Sultan Gold PSU", Price = 850000, Cap = 6500, Icon = "1.6K" },
	{ Id = "psu_t11", Name = "2500W DataCenter Brick", Price = 2150000, Cap = 8000, Icon = "2.5K" },
	{ Id = "psu_t12", Name = "4000W Cryo-Generator", Price = 5450000, Cap = 10000, Icon = "4.0K" },
	{ Id = "psu_t13", Name = "8000W Plasma Reactor", Price = 14200000, Cap = 12500, Icon = "8.0K" },
	{ Id = "psu_t14", Name = "15KW Antimatter Core", Price = 36500000, Cap = 16000, Icon = "15KW" },
	{ Id = "psu_t15", Name = "99KW Zero-Point Celestial", Price = 95000000, Cap = 20000, Icon = "99KW" },
} :: { PsuRow }

return PCPartData
