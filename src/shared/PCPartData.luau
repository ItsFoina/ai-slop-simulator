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
	[1] = { AccentHex = "#94A3B8", ChassisHex = "#273145", HighlightHex = "#38E8FF" },
	[2] = { AccentHex = "#38E8FF", ChassisHex = "#1E293B", HighlightHex = "#0EA5E9" },
	[3] = { AccentHex = "#A855F7", ChassisHex = "#1E1433", HighlightHex = "#EC4899" },
	[4] = { AccentHex = "#60A5FA", ChassisHex = "#172554", HighlightHex = "#3B82F6" },
	[5] = { AccentHex = "#2DD4BF", ChassisHex = "#134E4A", HighlightHex = "#14B8A6" },
	[6] = { AccentHex = "#22D3EE", ChassisHex = "#164E63", HighlightHex = "#06B6D4" },
	[7] = { AccentHex = "#FACC15", ChassisHex = "#3F2E10", HighlightHex = "#EAB308" },
	[8] = { AccentHex = "#FB923C", ChassisHex = "#431407", HighlightHex = "#F97316" },
	[9] = { AccentHex = "#C084FC", ChassisHex = "#2E1065", HighlightHex = "#A855F7" },
	[10] = { AccentHex = "#F472B6", ChassisHex = "#500724", HighlightHex = "#EC4899" },
	[11] = { AccentHex = "#34D399", ChassisHex = "#064E3B", HighlightHex = "#10B981" },
	[12] = { AccentHex = "#818CF8", ChassisHex = "#1E1B4B", HighlightHex = "#6366F1" },
	[13] = { AccentHex = "#FBBF24", ChassisHex = "#451A03", HighlightHex = "#F59E0B" },
	[14] = { AccentHex = "#FF4FD8", ChassisHex = "#4A044E", HighlightHex = "#E879F9" },
	[15] = { AccentHex = "#FFD147", ChassisHex = "#0F172A", HighlightHex = "#FDE047" },
} :: { [number]: TierVisual }

PCPartData.Cases = {
	{ Id = "case_office", Name = "Basic Tower Case", Price = 75, Bonus = 0, Icon = "CAS", CustomStat = "Starter Frame • +0%" },
	{ Id = "case_airflow", Name = "Mesh Airflow Case", Price = 320, Bonus = 0.12, Icon = "AIR" },
	{ Id = "case_quantum", Name = "Quantum Glass Case", Price = 1100, Bonus = 0.22, Icon = "QCS" },
	{ Id = "case_t4", Name = "Cryo Chamber Case", Price = 3100, Bonus = 0.30, Icon = "CRY" },
	{ Id = "case_t5", Name = "Aero Carbon Chassis", Price = 8500, Bonus = 0.38, Icon = "CRB" },
	{ Id = "case_t6", Name = "Liquid-Cooled Vault", Price = 22500, Bonus = 0.46, Icon = "LQD" },
	{ Id = "case_t7", Name = "Sub-Zero Cryo Tower", Price = 60000, Bonus = 0.55, Icon = "SUB" },
	{ Id = "case_t8", Name = "Plasma Containment Frame", Price = 155000, Bonus = 0.64, Icon = "PLS" },
	{ Id = "case_t9", Name = "Dark-Matter Monolith", Price = 400000, Bonus = 0.73, Icon = "DRK" },
	{ Id = "case_t10", Name = "Singularity Glass Rig", Price = 1040000, Bonus = 0.82, Icon = "SNG" },
	{ Id = "case_t11", Name = "Nebula Prism Chassis", Price = 2650000, Bonus = 0.92, Icon = "NEB" },
	{ Id = "case_t12", Name = "Void-Weave Frame", Price = 6750000, Bonus = 1.02, Icon = "VOD" },
	{ Id = "case_t13", Name = "Chronos Gold Vault", Price = 17500000, Bonus = 1.12, Icon = "CHR" },
	{ Id = "case_t14", Name = "Aether Celestial Rig", Price = 45500000, Bonus = 1.24, Icon = "AET" },
	{ Id = "case_t15", Name = "Omega Singularity Case", Price = 117000000, Bonus = 1.38, Icon = "OMG" },
} :: { CaseRow }

PCPartData.Motherboards = {
	{ Id = "mobo_basic", Name = "Micro-ATX Board", Price = 90, Watts = 35, Bonus = 0, Icon = "ATX" },
	{ Id = "mobo_pro", Name = "Pro ATX Z-Board", Price = 380, Watts = 55, Bonus = 0.16, Icon = "PRO" },
	{ Id = "mobo_quantum", Name = "Quantum AI E-ATX", Price = 1350, Watts = 80, Bonus = 0.28, Icon = "QMB" },
	{ Id = "mobo_t4", Name = "Neural Bus Z-Board", Price = 3800, Watts = 100, Bonus = 0.38, Icon = "NMB" },
	{ Id = "mobo_t5", Name = "HyperLink AI Matrix", Price = 10500, Watts = 120, Bonus = 0.48, Icon = "HYP" },
	{ Id = "mobo_t6", Name = "Photonic Trace Board", Price = 28000, Watts = 140, Bonus = 0.58, Icon = "PHT" },
	{ Id = "mobo_t7", Name = "OpticCore Backplane", Price = 74000, Watts = 165, Bonus = 0.68, Icon = "OPT" },
	{ Id = "mobo_t8", Name = "Fusion Bus Mainboard", Price = 190000, Watts = 190, Bonus = 0.78, Icon = "FUS" },
	{ Id = "mobo_t9", Name = "Qubit Lattice Board", Price = 500000, Watts = 220, Bonus = 0.88, Icon = "QUB" },
	{ Id = "mobo_t10", Name = "Singularity Spine", Price = 1280000, Watts = 250, Bonus = 0.98, Icon = "SPN" },
	{ Id = "mobo_t11", Name = "Tachyon Interconnect", Price = 3300000, Watts = 290, Bonus = 1.08, Icon = "TCH" },
	{ Id = "mobo_t12", Name = "Void-Circuit Matrix", Price = 8350000, Watts = 340, Bonus = 1.18, Icon = "VCM" },
	{ Id = "mobo_t13", Name = "Temporal Logic Board", Price = 21500000, Watts = 400, Bonus = 1.28, Icon = "TMP" },
	{ Id = "mobo_t14", Name = "Aether Neural Crown", Price = 56000000, Watts = 480, Bonus = 1.40, Icon = "ANC" },
	{ Id = "mobo_t15", Name = "Omega Omniverse Board", Price = 144000000, Watts = 560, Bonus = 1.54, Icon = "OMV" },
} :: { MoboRow }

PCPartData.CPUs = {
	{ Id = "cpu_dual", Name = "DualCore 2100", Price = 120, Watts = 65, Click = 4, Auto = 4, Icon = "CPU" },
	{ Id = "cpu_hexa", Name = "HexaCore X600", Price = 520, Watts = 125, Click = 10, Auto = 10, Icon = "X6" },
	{ Id = "cpu_thread", Name = "SlopRipper 64-Core", Price = 1850, Watts = 240, Click = 22, Auto = 22, Icon = "64C" },
	{ Id = "cpu_t4", Name = "NeuralCore 128-Core", Price = 5200, Watts = 300, Click = 42, Auto = 45, Icon = "128C" },
	{ Id = "cpu_t5", Name = "TensorCore 256-Core", Price = 14000, Watts = 360, Click = 82, Auto = 90, Icon = "256C" },
	{ Id = "cpu_t6", Name = "PhotonCore 512-Core", Price = 38000, Watts = 440, Click = 160, Auto = 175, Icon = "512C" },
	{ Id = "cpu_t7", Name = "OptiThread 1K-Core", Price = 100000, Watts = 520, Click = 310, Auto = 340, Icon = "1KC" },
	{ Id = "cpu_t8", Name = "FusionCore 2K-Core", Price = 260000, Watts = 620, Click = 590, Auto = 650, Icon = "2KC" },
	{ Id = "cpu_t9", Name = "QubitProcessor X9", Price = 670000, Watts = 740, Click = 1150, Auto = 1250, Icon = "Q9" },
	{ Id = "cpu_t10", Name = "Singularity Die 10K", Price = 1720000, Watts = 880, Click = 2200, Auto = 2400, Icon = "10K" },
	{ Id = "cpu_t11", Name = "TachyonCore 32K", Price = 4400000, Watts = 1050, Click = 4200, Auto = 4600, Icon = "32K" },
	{ Id = "cpu_t12", Name = "VoidRipper 64K-Core", Price = 11200000, Watts = 1250, Click = 8000, Auto = 8800, Icon = "64K" },
	{ Id = "cpu_t13", Name = "Chronos Engine 128K", Price = 29000000, Watts = 1500, Click = 15200, Auto = 16800, Icon = "128K" },
	{ Id = "cpu_t14", Name = "AetherMind 512K", Price = 75500000, Watts = 1800, Click = 29000, Auto = 32000, Icon = "512K" },
	{ Id = "cpu_t15", Name = "OmegaCore 1M-Thread", Price = 194000000, Watts = 2200, Click = 56000, Auto = 62000, Icon = "1MC" },
} :: { ComputeRow }

PCPartData.VGAs = {
	{ Id = "vga_budget", Name = "GT 710 Slop", Price = 130, Watts = 75, Click = 3, Auto = 5, Icon = "VGA" },
	{ Id = "vga_rtx", Name = "RTX 4060 Turbo", Price = 640, Watts = 200, Click = 9, Auto = 14, Icon = "RTX" },
	{ Id = "vga_ai", Name = "RTX 5090 AI Titan", Price = 2300, Watts = 450, Click = 20, Auto = 32, Icon = "5090" },
	{ Id = "vga_t4", Name = "H100 Slop Accelerator", Price = 6500, Watts = 550, Click = 38, Auto = 68, Icon = "H100" },
	{ Id = "vga_t5", Name = "B200 Tensor GPU", Price = 17500, Watts = 680, Click = 74, Auto = 135, Icon = "B200" },
	{ Id = "vga_t6", Name = "RTX 6090 Ultra Slop", Price = 47500, Watts = 820, Click = 145, Auto = 265, Icon = "6090" },
	{ Id = "vga_t7", Name = "PhotonX AI Render", Price = 125000, Watts = 980, Click = 280, Auto = 510, Icon = "PHX" },
	{ Id = "vga_t8", Name = "NovaCore Ray Titan", Price = 330000, Watts = 1150, Click = 540, Auto = 980, Icon = "NOV" },
	{ Id = "vga_t9", Name = "Q-Tensor Warp GPU", Price = 840000, Watts = 1350, Click = 1020, Auto = 1880, Icon = "QTW" },
	{ Id = "vga_t10", Name = "EventHorizon GPU", Price = 2180000, Watts = 1600, Click = 1950, Auto = 3600, Icon = "EVH" },
	{ Id = "vga_t11", Name = "StarForge AI GPU", Price = 5600000, Watts = 1900, Click = 3700, Auto = 6900, Icon = "STF" },
	{ Id = "vga_t12", Name = "Abyssal Slop Titan", Price = 14200000, Watts = 2250, Click = 7100, Auto = 13200, Icon = "ABY" },
	{ Id = "vga_t13", Name = "TimeWarp RTX Infini", Price = 37000000, Watts = 2700, Click = 13500, Auto = 25200, Icon = "TWR" },
	{ Id = "vga_t14", Name = "Celestial Slop Apex", Price = 95500000, Watts = 3200, Click = 26000, Auto = 48000, Icon = "CEL" },
	{ Id = "vga_t15", Name = "SlopGod Omega GPU", Price = 245000000, Watts = 3800, Click = 50000, Auto = 93000, Icon = "GOD" },
} :: { ComputeRow }

PCPartData.RAMs = {
	{ Id = "ram_8gb", Name = "8GB DDR4 Stick", Price = 65, Watts = 15, Bonus = 0.10, Icon = "8G" },
	{ Id = "ram_32gb", Name = "32GB DDR5 Kit", Price = 280, Watts = 25, Bonus = 0.20, Icon = "32G" },
	{ Id = "ram_128gb", Name = "128GB ECC HyperRAM", Price = 1000, Watts = 40, Bonus = 0.35, Icon = "128G" },
	{ Id = "ram_t4", Name = "256GB HBM2 Array", Price = 2800, Watts = 50, Bonus = 0.47, Icon = "256G" },
	{ Id = "ram_t5", Name = "512GB HBM3 Stack", Price = 7500, Watts = 60, Bonus = 0.59, Icon = "512G" },
	{ Id = "ram_t6", Name = "1TB DDR6 Quantum", Price = 20500, Watts = 75, Bonus = 0.71, Icon = "1TB" },
	{ Id = "ram_t7", Name = "2TB Optical RAM", Price = 53000, Watts = 90, Bonus = 0.82, Icon = "2TB" },
	{ Id = "ram_t8", Name = "4TB HBM4 CryoRAM", Price = 140000, Watts = 110, Bonus = 0.93, Icon = "4TB" },
	{ Id = "ram_t9", Name = "8TB Qubit Memory", Price = 360000, Watts = 130, Bonus = 1.04, Icon = "8TB" },
	{ Id = "ram_t10", Name = "16TB Zero-Latency RAM", Price = 930000, Watts = 150, Bonus = 1.15, Icon = "16T" },
	{ Id = "ram_t11", Name = "32TB Tachyon Cache", Price = 2400000, Watts = 180, Bonus = 1.25, Icon = "32T" },
	{ Id = "ram_t12", Name = "64TB VoidBuffer", Price = 6050000, Watts = 210, Bonus = 1.35, Icon = "64T" },
	{ Id = "ram_t13", Name = "128TB ChronoRAM", Price = 15800000, Watts = 250, Bonus = 1.45, Icon = "128T" },
	{ Id = "ram_t14", Name = "256TB Aether Memory", Price = 41000000, Watts = 300, Bonus = 1.56, Icon = "256T" },
	{ Id = "ram_t15", Name = "1PB Infinity Memory", Price = 105000000, Watts = 360, Bonus = 1.68, Icon = "1PB" },
} :: { RamRow }

PCPartData.PSUs = {
	{ Id = "psu_350w", Name = "350W Bronze PSU", Price = 70, Cap = 350, Icon = "350W" },
	{ Id = "psu_650w", Name = "650W Gold PSU", Price = 260, Cap = 650, Icon = "650W" },
	{ Id = "psu_1200w", Name = "1200W Platinum PSU", Price = 900, Cap = 1200, Icon = "1.2K" },
	{ Id = "psu_t4", Name = "1600W Titanium PSU", Price = 2600, Cap = 1600, Icon = "1.6K" },
	{ Id = "psu_t5", Name = "2000W Server PSU", Price = 7000, Cap = 2000, Icon = "2.0K" },
	{ Id = "psu_t6", Name = "2500W Cryo PSU", Price = 18500, Cap = 2500, Icon = "2.5K" },
	{ Id = "psu_t7", Name = "3200W Plasma PSU", Price = 48000, Cap = 3200, Icon = "3.2K" },
	{ Id = "psu_t8", Name = "4000W Fusion PSU", Price = 125000, Cap = 4000, Icon = "4.0K" },
	{ Id = "psu_t9", Name = "5000W Reactor PSU", Price = 330000, Cap = 5000, Icon = "5.0K" },
	{ Id = "psu_t10", Name = "6500W Antimatter PSU", Price = 850000, Cap = 6500, Icon = "6.5K" },
	{ Id = "psu_t11", Name = "8000W Pulsar PSU", Price = 2150000, Cap = 8000, Icon = "8.0K" },
	{ Id = "psu_t12", Name = "10KW VoidCore PSU", Price = 5450000, Cap = 10000, Icon = "10K" },
	{ Id = "psu_t13", Name = "12.5KW Chronos PSU", Price = 14200000, Cap = 12500, Icon = "12K" },
	{ Id = "psu_t14", Name = "16KW Celestial PSU", Price = 36500000, Cap = 16000, Icon = "16K" },
	{ Id = "psu_t15", Name = "20KW Omega Zero-Point", Price = 95000000, Cap = 20000, Icon = "20K" },
} :: { PsuRow }

return PCPartData
