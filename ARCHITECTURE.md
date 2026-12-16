# ARCHITECTURE.md — AI Slop Simulator

> **Status Sinkronisasi:** Seluruh **54 script `.luau`** telah disinkronkan antara workspace lokal `src/` (via Rojo `v7.7.1`, [default.project.json](file:///d:/roblox/default.project.json) dengan `$ignoreUnknownInstances: true`) dan Roblox Studio Cloud (**v87**). File lokal di `src/` merupakan **Source of Truth** kode.

---

## 1. Struktur Folder Rojo (`default.project.json`)

```text
d:\roblox\
├── default.project.json        # Mapping src/ -> DataModel Roblox ($ignoreUnknownInstances: true)
├── aftman.toml                 # Pinning Rojo v7.7.1
├── AGENTS.md                   # Aturan kerja Rojo + MCP + GitHub & standar Luau
├── ARCHITECTURE.md             # Dokumen arsitektur ini
├── PROGRESS.md                 # Checklist progres, known bugs, next steps
├── ROADMAP.md                  # Indeks Vertical Slices MVP
├── design/                     # DESIGN.md & UI brief mvp-core-ui
├── roadmap/                    # PRD.md & spesifikasi slice 01..07
└── src/                        # Kode .luau lokal (Source of Truth — 54 file)
    ├── shared/                 -> ReplicatedStorage.Shared
    │   ├── ItemCatalog.luau    # Katalog 15 tier Servers (BaseMaxSlop 150; T1..T15 mini_server..omega_server: +400..+2.5B Slop, +20%..+420%, suffix Q)
    │   ├── PCPartData.luau     # Data tabel ringkas 90 PC Parts (6 kategori × 15 tier) & 15 palet warna visual TierPalette
    │   ├── PCPartCatalog.luau  # Generator katalog 90 PC Parts (T1 550..T15 900M), Watt, stat rakitan & helper CustomPC
    │   ├── PCVisualBuilder.luau# Pembangun model 3D Case mid-tower berskala Tier 1..15 (rail, underglow, apex crest, AIO ring, emblem VGA + override MeshPart AssetTemplates)
    │   ├── ServerVisualBuilder.luau # Pembangun model 3D 15 Server lintas 5 siluet tier + PromptAnchor & Neon untuk fault visual
    │   ├── ShopShowcaseBuilder.luau # Pembangun pedestal & model preview 3D (6 kategori PC Parts incl. override AssetTemplates, Servers berskala, 5 figurin Worker, & 3 tier Potion)
    │   ├── WorkerConfig.luau   # 5 role Worker (Intern 500 / Prompt Eng 5.5K / AI Architect 28K + PC Tech 12K & Server Eng 22K), roster max 15, XP kuadratik Lv.1..20
    │   ├── GridConfig.luau     # Grid 15 slot (1..5 PC kiri, 6..10 PC kanan, 11..15 Server tengah), validasi tipe, stat CustomPC, Overclock, BrokenSlots, LLM StorageMultiplier & SkillTreeConfig (Click/Worker/Slop/Storage)
    │   ├── OverclockConfig.luau# 3 mode Overclock (Off +0%, Turbo +40%, Extreme +85%), peluang rusak PC/Server (0.007 base), & durasi/jarak Operator Desk & Repair
    │   ├── LLMConfig.luau      # 15 tier Model LLM (SlopGPT-0.5 Lv.1..SlopGPT-Infinity Lv.15): ValueMultiplier (x1.00..x18.00), SlopBonus (+0%..+400%), StorageMultiplier (x1.00..x40.00)
    │   ├── SkillTreeConfig.luau# Graf Skill Tree permanen 14 node (57 level aktif): Cash (mult/surge/apex), Slop, Click, MaxSlop, Staff Output, Break Shield, Fast Repair, Speed, PC/Worker Slots, future_branch
    │   ├── PotionConfig.luau   # 12 Potion (3 tier × 4 tipe: Cash 2x/3x/5x, Slop 2x/3x/5x, SpeedMaker 1.5x/2x/3x + WalkSpeed, Luck 1.5x/2x/3x reserved), MaxDuration 3600s, sanitizer & formatter
    │   ├── TrendConfig.luau    # 5 Global Trends (x1.0..x3.0), RotationSeconds = 120, formatter
    │   ├── RebirthConfig.luau  # Kurva biaya Rebirth (25K * 1.48^R), Money Multiplier (+0.4/R), & tier Building kelipatan 5/10
    │   ├── QuestConfig.luau    # Katalog & helper Daily Login 7 hari + 6-quest DailyQuestPool & AllClearBonus (UTC day, scaled Cash, Potion, sanitizer & countdown)
    │   ├── AchievementConfig.luau # 6 trek Achievements permanen (18 tier Bronze/Silver/Gold, multiplier Cash permanen +3%/+5%/+10%, sanitizer & stat reader)
    │   └── Remotes.luau        # Resolver aman 36 RemoteEvent & RemoteFunction dari ReplicatedStorage.Remotes
    ├── server/                 -> ServerScriptService
    │   ├── ServerMain.server.luau # Lifecycle player join/respawn (termasuk ApplyPlayerSkillSpeed)
    │   └── Services/
    │       ├── DataService.luau     # Load/Save Profile (v15), SessionLock, starter PartInventory, PotionInventory, ActivePotions, DailyLogin, DailyQuests, Achievements, CustomPCs/WorkbenchPC, OverclockMode, LLMLevel, SkillLevels + migrasi aman slot/worker, RTBF
    │       ├── PlotService.luau     # Assign/Release Plot_1..6 (+ bersihkan RoamingStaff), Building Upgrade tiers 0..4, Workstation, TeleportPlayerToBase/Lobby & RooftopSign
    │       ├── GridService.luau     # Meja kantor + PCVisualBuilder CustomPC 3D & ServerVisualBuilder 15 tier Servers (ber-PromptAnchor), ComputeProduction (+skillLevels), FaultFX, WorkSeat
    │       ├── PCBuilderService.luau# Beli PC Parts, Install/Swap/Remove (cascade), FinishBuild (wajib nama saat rakit baru + filter), LoadPCForEdit
    │       ├── PCWorkService.luau   # Otoritas sesi duduk Use PC CustomPC (+click_mastery SkillLevels & PotionCombinedSlopMultiplier), blokir slot rusak, validasi jarak/slot, click cooldown 0.09s, exit
    │       ├── PotionService.luau   # Beli Potion, aktivasi/stacking durasi & guard higher-tier boost, tick timer per detik & serialisasi EndsAt untuk client
    │       ├── QuestService.luau    # Otoritas Daily Login Rewards, Daily Quests, & Achievements (UTC day tracking, stat tracker, anti-double-claim, scaled Cash + PotionInventory, BuildSnapshot untuk modal Missions)
    │       ├── TrendService.luau    # Rotasi Global Trend 120s tanpa pengulangan berurutan
    │       ├── WorkerService.luau   # Hire (batas kapasitas SkillTreeConfig.GetMaxWorkers)/Assign (blokir ROAMING_WORKER)/Unassign/Fire roster Worker & tick XP + level-up
    │       ├── RoamingStaffService.luau # Spawn model 3D PC Technician & Server Engineer, patroli lorong, auto-repair slot (diskon durasi quick_repair) + XP
    │       └── EconomyService.luau  # Player lock, BuyPCPart, BuyPotion, UsePotion, HandleClaimDailyLogin, HandleClaimDailyQuest, HandleClaimAchievement, recordQuestEvent, HandleTeleport, Workbench, Place/Move/Store, UploadPad (+PotionCash & AchievementCashMultiplier), Rebirth, Overclock, UpgradeLLM, UpgradeSkill, tick timer Potion & WalkSpeed
    └── client/                 -> StarterPlayer.StarterPlayerScripts
        ├── ClientMain.client.luau
        └── Client/
            ├── HUDController.luau                 # Top strip (Cash/Slop/Trend), TeleportBar (BASE & LOBBY), ActiveBoostsBar (timer pill Cash/Slop/Speed/Luck), tombol BAG [I] (+BagBadge), MISSIONS [M] (+MissionsReadyBadge), SKILLS [K] (+badge !), REBIRTH [T] (+badge !), WORKERS [R], BUILD [B] (+badge), objektif, toasts
            ├── InventoryController.luau           # Modal AISlopInventoryModal (BAG [I]): 4 tab (Potions USE/EXTEND/UPGRADE, Parts + 7 filter kategori, Servers, PCs), status IN OFFICE vs tombol PLACE
            ├── MissionsController.luau            # Modal AISlopMissionsModal (MISSIONS [M]): tab LOGIN (grid 7 hari + countdown UTC), DAILY (render via MissionsDailyView), & ACHIEVEMENTS (render via MissionsAchievementsView)
            ├── MissionsDailyView.luau             # Renderer tab DAILY modal MISSIONS [M]: DailyBonusCard (3/3 All-Clear) + 3 kartu Quest harian dengan progress bar & tombol CLAIM
            ├── MissionsAchievementsView.luau      # Renderer tab ACHIEVEMENTS modal MISSIONS [M]: AchievementsSummaryCard (+% Perm Cash) + 6 kartu Achievements Bronze/Silver/Gold
            ├── PotionShopController.luau          # Modal AISlopPotionShopModal (POTION LAB legacy/fallback): 5 tab filter, 12 kartu potion
            ├── ShopShowcaseCamera.luau            # Kamera zoom-in showcase 4 counter Town Hub tanpa avatar lokal, turntable auto-spin/drag, & toggle properti statis
            ├── ShopShowcaseUI.luau                # Showroom UI AISlopShopShowcase: menu kategori kiri, panah < / > + [A]/[D], & ItemDock (BUY/HIRE/PLACE)
            ├── SkillTreeController.luau           # Modal AISlopSkillTreeModal: header summary pill (Cash/Slop mult + PC/Staff cap), inspector node kanan, & upgrade berbasis Cash
            ├── SkillTreeGraphView.luau            # Canvas graf interaktif scrollable vertikal 620px (14 node & garis penghubung 6 baris × 3 kolom) pada sisi kiri modal
            ├── RebirthController.luau             # Modal AISlopRebirthModal: multiplier saat ini->berikutnya, progres milestone 5/10, CTA Rebirth
            ├── ShopController.luau                # Modal stasiun Town Hub ("PC PARTS STORE" / "SERVER STORE" 15 tier terurut LayoutOrder / "HIRE STAFF" incl. batas Worker)
            ├── WorkerManagerController.luau       # Modal AISlopWorkerModal: My Team (roster/MaxWorkers Skill Tree, baris selektif, badge PATROL & split layout)
            ├── WorkerProfilePanel.luau            # Panel profil pekerja kiri (portrait, Lv/XP, Assign PC/Auto-Patrol Active & Fire 2-tap)
            ├── TownHubController.luau             # Integrasi ProximityPrompt Town Shop Hub ("PCParts"/"Servers"/"Workers"/"Potions"), auto-close, & UploadPad (+PotionCashMultiplier)
            ├── OperatorConsoleController.luau     # Modal AISlopOperatorUI (tab OVERCLOCK & LLM MODEL), status PC/Server rusak, & auto-close jarak
            ├── OperatorLLMTab.luau              # Konten tab LLM MODEL di Operator Console (kartu model aktif + CTA upgrade & daftar 6 tier model LLM)
            ├── BuildCameraRig.luau              # Rig kamera Build Mode (maju/mundur W/S atau drag ter-clamp dalam batas plot & scroll zoom)
            ├── BuildCameraController.luau         # Kamera Top-Down 15 slot (Slot_13 center): strip CustomPC/Server, visual tile LOCKED, & Assign Worker ke PC
            ├── WorkstationCameraController.luau   # Kamera orbit meja PC Builder Lab (SIDE/3/4/TOP + drag/zoom), sembunyikan avatar lokal, Esc intercept modal nama
            ├── WorkstationBuilderController.luau  # UI perakitan kiri/kanan (Build Slots, My PCs Edit, Owned Parts, Power/Output, Finish) & 3D assembly sync
            ├── PCNameModal.luau                   # Modal input nama Custom PC wajib saat simpan rakitan baru pertama kali (validasi nama kosong)
            ├── PCWorkController.luau              # Overlay Work Mode (WORK / STORAGE FULL — USE UPLOAD PAD / EXIT), desktop click & Esc
            └── WorldSignifierController.luau      # FloatingFeedbackPool, UsePCPrompt, RepairPrompt, OperatorPrompt & StatusMonitor (+LLM), WorkstationPrompt, label LOCKED slot PC, sync replikasi plot
```

---

## 2. Pembagian Domain (Server / Client / Shared) & Aset Studio

### A. Pembagian Tanggung Jawab Kode
- **Shared (`ReplicatedStorage.Shared`):** Tabel statis, data katalog 15 tier (`PCPartData`, `ItemCatalog`, `LLMConfig`), builder 3D (`PCVisualBuilder`, `ServerVisualBuilder`, `ShopShowcaseBuilder`) & fungsi murni deterministik (`PCPartCatalog`, `WorkerConfig`, `GridConfig.ComputeProduction`, `OverclockConfig`, `SkillTreeConfig`, `PotionConfig`, `TrendConfig`, `RebirthConfig`, `QuestConfig`, `AchievementConfig`) agar kalkulasi server dan preview UI/3D klien selalu identik tanpa duplikasi rumus.
- **Server (`ServerScriptService`):** Satu-satunya otoritas ekonomi, penempatan grid, pembelian & perakitan PC (`PCBuilderService`), roster/XP Worker (`WorkerService`), pegawai keliling & auto-repair PC/Server (`RoamingStaffService`), sistem Potion & timer aktif (`PotionService`), Daily Login Rewards 7 hari, Daily Quests, & Achievements permanen (`QuestService`), progresi Rebirth & multiplier (`EconomyService`), Skill Tree permanen & `WalkSpeed` karakter (`SkillTreeConfig` + `SpeedMaker` potion), mode Overclock, upgrade model LLM perusahaan, & kerusakan/perbaikan PC/Server (`OverclockConfig`, `LLMConfig`, `GridService`), status onboarding, kepemilikan plot (`ownerUserId ~= 0`), upgrade tier visual bangunan (`PlotService`), dan jadwal Trend Global. Mengirim snapshot state ke klien melalui `StateSync` dan hasil `RemoteFunction`.
- **Client (`StarterPlayerScripts`):** Murni input, transisi kamera Build Mode & Workstation Builder (`WorkstationCameraController`, `WorkstationBuilderController`), 3D Showroom Toko Town Hub & Potion Lab (`ShopShowcaseCamera` + `ShopShowcaseUI`), Inventory terpadu (`InventoryController`), modal `MISSIONS [M]` (`MissionsController`, `MissionsDailyView`, `MissionsAchievementsView`), Worker Manager, Operator Console (`OperatorConsoleController` & `OperatorLLMTab`), Skill Tree (`SkillTreeController` & `SkillTreeGraphView`), & Rebirth (`RebirthController`), animasi HUD/popup pool + `TeleportBar` + strip timer `ActiveBoostsBar`, pembaruan teks `StreetBillboard` & layar `OperatorDesk`, serta pengiriman request aksi ke server. Dilarang menghitung atau menyimpan saldo/inventory secara lokal sebagai sumber kebenaran.

### B. Objek & Aset Non-Rojo di Studio (Dikelola via MCP)
- **`Workspace.Plots.Plot_1..Plot_6`** (`ModelStreamingMode = Persistent`): 6 plot berjarak luas mengelilingi kota (Utara, Selatan, Barat, Timur) mengarah ke Hub. Masing-masing memiliki **15 slot terkategori** di `GridSlots`: `Slot_1..5` (`PC` di sisi tembok kiri menghadap ke dalam), `Slot_6..10` (`PC` di sisi tembok kanan menghadap ke dalam), dan `Slot_11..15` (`Server` berjejer di tengah, label `SlotTag` `SERVER`). Saat kosong tampil sebagai **baseplate hitam (`#111418`)**; saat ditempati memunculkan model **`Building`**, folder dinamis **`RoamingStaff`** (untuk teknisi keliling), dekorasi `Building.UpgradeDecor` Tier `0..4` (`Starter Office` R0, `Neon Studio HQ` R5, `Executive Gold Tower` R10, `Cyber Megacorp` R15, `Quantum Empire HQ` R20+), papan `"@Name • R#"`, dan gedung **`Workstation`** di sebelah kanan (`floor.CFrame * CFrame.new(33, 0, 4)`).
- **`ServerStorage.Templates.OfficeBuilding`** (`ModelStreamingMode = Atomic`): Template kantor + `UploadPad` (`CFrame` `(-8.5, 0.675, 17.5)` + `UploadStatusGui`/`PadOutline`) + `OperatorDesk` (`CFrame` `(8.5, 0.5, 17.5)`, `CenterMonitor` `StatusScreenFront`/`StatusScreenBack`, `OverheadSign`, `PromptAnchor.OperatorPrompt` `[E]`) + `RooftopSign` + `HeaderSign` (`PivotAnchor`), dilengkapi celah pintu samping `7` stud antara `RightGlassWall` dan `RightGlassWallFront` menuju `Workstation`.
- **`ServerStorage.Templates.WorkstationBuilding`** (`ModelStreamingMode = Atomic`): Gedung kecil `WORKSTATION / PC BUILDER LAB` (`18x12x22`) + `WalkwayConnector` flush ke pintu samping kantor utama + `BuildDesk` (`CaseBuildPad` `"PC BUILD ZONE"`, `CaseAnchor`, lampu meja overhead, dan `PromptAnchor.WorkstationPrompt` `[E]`).
- **`Workspace.WorldBlockout` (`CentralHub` + kota):** `CentralHub` memuat `ShopBuildingShell` (`"TOWN SHOP HUB"`, `ModelStreamingMode = Persistent`) dengan **3 counter toko fisik** (`PCShopCounter` → `"PC PARTS STORE"` / `ShopStation = "PCParts"`, `ServerShopCounter` → `"SERVER STORE"`, `WorkerHireCounter` → `"HIRE STAFF"`), ditambah kios eksterior **`PotionShopCounter`** (`POTION LAB` di `EastKioskPad` `(32, 0.2, 10)` dengan 4 props botol neon & `ShopPrompt` `ShopStation = "Potions"`), `Roads`, `TownBlocks`, dan `Mountains`.
- **`Workspace.StreetBillboard`:** Billboard Global Trend 2-sisi di sisi Selatan Central Hub `(0, 16.5, 38)`.
- **`ReplicatedStorage.AssetTemplates` (`VGA`: `vga_budget`, `vga_t7`, `vga_t15`):** Template `MeshPart` 3D low-poly hasil `bpy` (`Anchored`, non-collidable, `RenderFidelity = Automatic`) yang dipakai otomatis oleh `PCVisualBuilder` & `ShopShowcaseBuilder`.
- **`ReplicatedStorage.Remotes` (`36` instance):** Folder instance Remote standar (dikelola di Studio).

---

## 3. Daftar Remote (`ReplicatedStorage.Remotes` — `36` Remote)

| Nama Remote | Tipe | Arah | Fungsi & Validasi |
| :--- | :--- | :--- | :--- |
| `RequestState` | `RemoteFunction` | C → S | Ambil snapshot awal profil + grid + `Workers` + `SlotWorkers` + `PartInventory` + `CustomPCs` + `WorkbenchPC` + `Rebirths` + `OverclockMode` + `LLMLevel` + `SkillLevels` (`SkillMoneyMultiplier`/`SkillSpeedMultiplier`/`MaxPCSlots`/`MaxWorkers`) + `BrokenSlots` + `Missions` (`AchievementCashMultiplier`) + `UploadCooldownEndsAt` |
| `RequestTrend` | `RemoteFunction` | C → S | Ambil Global Trend aktif & `EndsAt` (`workspace:GetServerTimeNow()`) saat join |
| `RequestStarterPlace` | `RemoteFunction` | C → S | *Deprecated* (`DEPRECATED_STARTER`, diarahkan ke Workstation); dipertahankan demi kompatibilitas signature |
| `RequestUpload` | `RemoteFunction` | C → S | Konversi `Slop` menjadi `math.floor(Slop * TrendMultiplier * RebirthMultiplier * LLMValueMultiplier * SkillMoneyMultiplier * PotionCashMultiplier * AchievementCashMultiplier) Cash`; wajib berdiri di `UploadPad` (`NOT_ON_PAD`) & cooldown server **2.0 detik** (`COOLDOWN`) |
| `RequestRebirth` | `RemoteFunction` | C → S | Eksekusi Rebirth bila `Cash >= NextRebirthCost`: reset hanya `Cash` & `Slop` ke `0` (PC/Server/Inventory/Worker tetap utuh), tambah `Rebirths`, naikkan `RebirthMultiplier` (`+0.4x`/Rebirth), catat milestone `5/10`, & terapkan tier bangunan `PlotService.ApplyBuildingTier` |
| `RequestBuyItem` | `RemoteFunction` | C → S | Beli `Servers` ke `Inventory`; wajib di dekat `ServerShopCounter` (`TOO_FAR`); pembelian PC beli-jadi lama ditolak (`DEPRECATED_PC`) |
| `RequestBuyPCPart` | `RemoteFunction` | C → S | Beli komponen PC (`Case`/`Motherboard`/`CPU`/`VGA`/`RAM`/`PSU`) ke `PartInventory`; wajib di dekat `PCShopCounter` (`TOO_FAR`) & validasi `Cash` |
| `RequestBuyPotion` | `RemoteFunction` | C → S | Beli Potion (`Cash`, `Slop`, `SpeedMaker`, `Luck`) ke `PotionInventory`; wajib di dekat `PotionShopCounter` (`TOO_FAR`) & validasi `Cash` |
| `RequestUsePotion` | `RemoteFunction` | C → S | Konsumsi 1 potion dari `PotionInventory` untuk mengaktifkan/memperpanjang boost hingga `3600s` (blokir downgrade `HIGHER_BOOST_ACTIVE`); refresh `SlopPerSecond`, `WalkSpeed`, & `StateSync` |
| `RequestWorkbenchInstall` | `RemoteFunction` | C → S | Pasang/tukar part dari `PartInventory` ke `WorkbenchPC.Parts`; wajib di dekat Workstation sendiri (`<= 26` stud) & cek urutan (`NEED_CASE`, `NEED_MOTHERBOARD`) |
| `RequestWorkbenchRemove` | `RemoteFunction` | C → S | Lepas part dari `WorkbenchPC.Parts` kembali ke `PartInventory` (cascade hapus anak part bila Case/Mobo dilepas) |
| `RequestWorkbenchFinish` | `RemoteFunction` | C → S | Validasi kelengkapan 6 part, PSU Wattage (`INCOMPLETE_PARTS`, `INSUFFICIENT_POWER`), & nama wajib saat rakit baru (`NEED_NAME`, filter `TextService` hingga `24` karakter), lalu simpan ke `CustomPCs[pcId]` |
| `RequestWorkbenchLoadPC` | `RemoteFunction` | C → S | Pindahkan PC dari `CustomPCs` ke `WorkbenchPC` (anti-dupe, blokir jika terpasang di kantor `PC_IN_OFFICE` atau meja terisi `BENCH_OCCUPIED`) |
| `RequestPlaceItem` | `RemoteFunction` | C → S | Taruh `CustomPC` tak terpasang atau `Server` dari `Inventory` ke `Slot_1..15`; anti-dupe (`ALREADY_PLACED`), validasi tipe (`WRONG_SLOT_TYPE`), & cek unlock slot PC (`SLOT_LOCKED`) |
| `RequestMoveItem` | `RemoteFunction` | C → S | Pindah `CustomPC`/`Server` antar slot kosong `Slot_1..15` sesuai tipe (`WRONG_SLOT_TYPE`) & cek unlock slot PC tujuan (`SLOT_LOCKED`); ikut memindahkan `workerId` & status `BrokenSlots` |
| `RequestStoreItem` | `RemoteFunction` | C → S | Lepas `CustomPC` dari slot (ditolak jika rusak `PC_BROKEN`; jika sehat tetap di `CustomPCs`) atau kembalikan `Server` ke `Inventory` (ditolak jika rusak `SERVER_BROKEN`); Worker otomatis dilepas idle |
| `RequestHireWorker` | `RemoteFunction` | C → S | Rekrut Worker baru ke `Workers` (hingga `MaxWorkers` dari Skill Tree, maks `15`, `ROSTER_FULL`); wajib berada di dekat `WorkerHireCounter` Town Shop Hub (`TOO_FAR`) & bayar 1x `HirePrice` |
| `RequestAssignWorker` | `RemoteFunction` | C → S | Tugaskan `workerId` dari roster ke PC di `Slot_1..10` (blokir `ROAMING_WORKER`, pindah dari slot lama bila sedang aktif); nonaktifkan `UsePCPrompt` |
| `RequestUnassignWorker` | `RemoteFunction` | C → S | Lepas Worker dari PC di `Slot_1..10` kembali idle di `Workers`; aktifkan lagi `UsePCPrompt` |
| `RequestFireWorker` | `RemoteFunction` | C → S | Pecat/hapus Worker permanen dari `Workers` (lepas slot PC bila sedang bekerja atau despawn dari `RoamingStaff`) |
| `RequestSetOverclock` | `RemoteFunction` | C → S | Ubah mode Overclock (`"Off"`/`"Turbo"`/`"Extreme"`): wajib di dekat `OperatorDesk` (`<= 18` stud, `TOO_FAR`), hitung ulang `SlopPerSecond` & sesi kerja aktif |
| `RequestUpgradeLLM` | `RemoteFunction` | C → S | Upgrade model LLM perusahaan ke tier berikutnya (`Lv.1..15`): wajib di dekat `OperatorDesk` (`<= 18` stud, `TOO_FAR`), validasi `MAX_LEVEL`/`INSUFFICIENT_CASH`, naikkan `LLMValueMultiplier`, `LLMSlopMultiplier` & `MaxSlop` |
| `RequestUpgradeSkill` | `RemoteFunction` | C → S | Unlock/upgrade node Skill Tree berbasis `Cash` (`12` node aktif: Ekonomi, Produksi, Ekspansi, Mobilitas, Operasi); validasi `COMING_SOON`, `MAX_LEVEL`, `REQUIREMENTS_NOT_MET`, & `INSUFFICIENT_CASH`; permanen lintas Rebirth |
| `RequestTeleport` | `RemoteFunction` | C → S | Teleport cepat ke `"Base"` (`PlotSpawn`) atau `"Lobby"` (`SpawnLocation` / `HubCenterPad`): paksa keluar sesi `Use PC`, cooldown server `1.5` detik (`COOLDOWN`), & validasi target (`INVALID_TARGET`) |
| `RequestClaimDailyLogin` | `RemoteFunction` | C → S | Klaim hadiah Daily Login hari ini (`Day 1..7`): cek hari UTC server (`ALREADY_CLAIMED`), hitung `ScaledCash` dari produksi + `PotionInventory` |
| `RequestClaimDailyQuest` | `RemoteFunction` | C → S | Klaim hadiah Daily Quest aktif atau `__all_clear__` (3/3): cek hari UTC, validasi `NOT_FOUND` / `INCOMPLETE` / `ALREADY_CLAIMED`, beri `ScaledCash` + `PotionInventory` |
| `RequestClaimAchievement` | `RemoteFunction` | C → S | Klaim tier berikutnya Achievement permanen (`Bronze`/`Silver`/`Gold` di 6 trek): validasi `NOT_FOUND` / `MAX_TIER` / `INCOMPLETE`, beri `ScaledCash`, `PotionInventory`, & `+3%/+5%/+10%` `AchievementCashMultiplier` |
| `RequestRepairSlot` | `RemoteFunction` | C → S | Perbaiki VGA PC rusak (`Slot_1..10`) atau maintain Server down (`Slot_11..15`): wajib di dekat slot (`<= 16` stud, `TOO_FAR`), bersihkan `BrokenSlots[slot]` & visual fault, pulihkan produksi |
| `RequestPCClick` | `RemoteEvent` | C → S | Trigger klik kerja manual saat duduk di PC tanpa Worker & sehat; cooldown server `0.09s` |
| `RequestExitPC` | `RemoteEvent` | C → S | Keluar dari sesi duduk `Use PC` dan berdiri dari `WorkSeat` |
| `WorkSessionChanged` | `RemoteEvent` | S → C | Sinkronisasi status sesi `Use PC` aktif/nonaktif beserta `SlopPerClick` terbaru ke klien |
| `StateSync` | `RemoteEvent` | S → C | Sinkronisasi snapshot profil lengkap ke pemilik (`Ready`, `Cash`, `Slop`, `Workers`, `GridSlots`, `SlotWorkers`, `PartInventory`, `PotionInventory`, `ActivePotions`, `PotionCashMultiplier`/`PotionSlopMultiplier`/`PotionSpeedMultiplier`/`PotionLuckMultiplier`, `AchievementCashMultiplier`, `CustomPCs`, `NextPCSeq`, `WorkbenchPC`, `Rebirths`, `RebirthMultiplier`, `NextRebirthCost`, `ClaimedMilestones`, `OverclockMode`, `LLMLevel`, `LLMName`, `LLMValueMultiplier`, `LLMSlopMultiplier`, `SkillLevels`, `SkillMoneyMultiplier`, `SkillSlopMultiplier`, `SkillClickMultiplier`, `SkillStorageMultiplier`, `SkillSpeedMultiplier`, `MaxPCSlots`, `MaxWorkers`, `BrokenSlots`, `Missions`, `UploadCooldownEndsAt`) |
| `FeedbackEvent` | `RemoteEvent` | S → C | Kirim event efek visual (`Toast` incl. Worker level-up & alert PC/Server rusak, `SlopTick`, `ManualWork`, `WorkFull`, `Upload` + `AtUploadPad`, `Rebirth`, `Repaired` incl. `SlotType`/`ByWorker`, `LLMUpgrade`, `SkillUpgrade`) |
| `TrendUpdated` | `RemoteEvent` | S → All | Broadcast rotasi Global Trend baru setiap `120` detik |
| `PlotUpdated` | `RemoteEvent` | S → All | Broadcast status klaim/cash/Rebirths/kosong plot agar `SyncPlotInteractions` & `UsePCPrompt` di semua klien segar |
| `CompleteShopOnboarding` | `RemoteEvent` | C → S | Majukan `OnboardingStep` dari `3 → 4` sekali saat player membuka stasiun di `TOWN SHOP HUB` |

---

## 4. Skema DataStore (`DataService` — `PlayerProfile_v1`)

- **DataStore:** `DataStoreService:GetDataStore("PlayerProfile_v1")`
- **Key Format:** `"User_" .. tostring(userId)` · **RTBF UserIds:** `{ userId }` jika `userId > 0`, selain itu `{}`
- **Keamanan & Locking:** `UpdateAsync` dengan `SessionLock = { JobId, Timestamp }` (`TTL = 120s`), `3x` retry backoff (`0.5s`, `1.0s`, `2.0s`), autosave tiap `60s` untuk profil `dirty`, `BindToClose`, fallback *read-only* (`CanSave = false`), migrasi **v1–v14 → v15**: refund `Cash` penuh atas legacy pre-built PCs di `Inventory`/`GridSlots`, membebaskan Worker yang terpasang padanya, membekali starter Part Tier 1, menjaga sanitasi `CustomPCs` & `WorkbenchPC`, `PotionInventory` & `ActivePotions` (clamp sisa durasi maks `3600s`), `DailyLogin` (`LastClaimDay`, `StreakDay` `0..7`), `DailyQuests` (`UtcDay`, 3 `Quests`, `AllClearClaimed`), `Achievements` (`Stats`, `ClaimedTiers` `0..3`), memvalidasi `OverclockMode` & `LLMLevel`, serta menyinkronkan batas minimum `SkillLevels.pc_slots` dan `SkillLevels.worker_slots` agar PC terpasang & roster eksisting tetap utuh.

| Field | Tipe | Default / Aturan | Keterangan |
| :--- | :--- | :--- | :--- |
| `SchemaVersion` | `number` | `15` | Versi skema sanitasi/migrasi |
| `Cash` | `number` | `100` (`ItemCatalog.StarterCash`) | Integer `>= 0` (di-reset ke `0` saat Rebirth) |
| `Slop` | `number` | `0` | Angka `>= 0`, di-clamp ke `MaxSlop` saat load (di-reset ke `0` saat Rebirth) |
| `Inventory` | `{ [string]: number }` | `{}` | Jumlah item `Servers` per `itemId` (`>= 1`) |
| `PartInventory` | `{ [string]: number }` | `Starter Kit Tier 1` | Jumlah stok komponen PC (`case_office`, `mobo_basic`, `cpu_dual`, `vga_budget`, `ram_8gb`, `psu_350w` x1 pada akun baru) |
| `PotionInventory` | `{ [string]: number }` | `{}` | Stok potion per `potionId` (`>= 1`) milik player di tab `POTIONS` |
| `ActivePotions` | `{ [string]: ActivePotionState }` | `{}` | Boost aktif per `BoostType` (`Cash`, `Slop`, `SpeedMaker`, `Luck`) beserta sisa durasi `RemainingSeconds <= 3600` |
| `DailyLogin` | `{ LastClaimDay: number, StreakDay: number }` | `{ LastClaimDay = 0, StreakDay = 0 }` | Hari UTC klaim terakhir & streak `0..7` Daily Login Rewards |
| `DailyQuests` | `{ UtcDay: number, Quests: { DailyQuestEntry }, AllClearClaimed: boolean }` | `{ UtcDay = 0, Quests = {}, AllClearClaimed = false }` | 3 quest harian aktif per UTC day, progress/claimed, & flag bonus `3/3` |
| `Achievements` | `{ Stats: { [string]: number }, ClaimedTiers: { [string]: number } }` | `{ Stats = {}, ClaimedTiers = {} }` | Stat seumur hidup (`TotalUploads`, `TotalPCBuilds`, `TotalRepairs`) & tier klaim `0..3` per achievement |
| `CustomPCs` | `{ [string]: CustomPCRecord }` | `{}` | Peta PC rakitan lengkap & valid daya PSU (`Id`, `Name`, `Parts`) |
| `NextPCSeq` | `number` | `1` | Counter unik pembuat ID `pc_<seq>` |
| `WorkbenchPC` | `WorkbenchState` | `{ EditingPCId = nil, EditingName = nil, Parts = {} }` | Draft rakitan / PC yang sedang di-edit di meja Workstation |
| `Workers` | `{ [string]: WorkerRecord }` | `{}` | Roster staff (`Id`, `RoleId`, `Name`, `Level` `1..20`, `XP`); maks `15` |
| `NextWorkerSeq` | `number` | `1` | Counter unik pembuat ID `w_<seq>` |
| `GridSlots` | `{ [string]: string }` | `{}` | Peta `"1".."15"` → `pc_<seq>` (`CustomPC` unik di `1..10`) / `Servers` (`11..15`) |
| `SlotWorkers` | `{ [string]: string }` | `{}` | Peta `"1".."10"` → `workerId` pada `Workers` yang ditugaskan ke `CustomPC` tersebut |
| `Rebirths` | `number` | `0` | Integer `>= 0`; total Rebirth untuk multiplier `1.0 + Rebirths * 0.4` & tier bangunan |
| `ClaimedMilestones` | `{ [string]: boolean }` | `{}` | Peta milestone Rebirth kelipatan 5/10 (`"r_<n>"`) |
| `OverclockMode` | `OverclockMode` | `"Off"` | Mode Overclock aktif (`"Off"`, `"Turbo"`, `"Extreme"`), divalidasi lewat `OverclockConfig.IsValidMode` |
| `LLMLevel` | `number` | `1` (clamp `1..15`) | Tier model LLM perusahaan (`SlopGPT-0.5`..`SlopGPT-Infinity`), divalidasi lewat `LLMConfig.ClampLevel` |
| `SkillLevels` | `{ [string]: number }` | `{ core_startup = 1 }` | Peta level node Skill Tree permanen berbasis Cash (`SkillTreeConfig.SanitizeLevels`), bertahan saat Rebirth |
| `OnboardingStep` | `number` | `1` (clamp `1..4`) | `1`=Workstation rakit & namai PC, `2`=Place Custom PC / Use PC & Upload, `3`=Town Hub, `4`=Selesai |
| `OnboardingCompleted` | `boolean` | `false` (`step >= 4`) | Akun lama dengan `true` otomatis bermigrasi ke `Step 4` |
| `SessionLock` | `table?` | `{ JobId, Timestamp }` | Dilepas (`nil`) saat player keluar / `BindToClose` |
