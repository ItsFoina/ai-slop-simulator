# PROGRESS.md — AI Slop Simulator

- **Place:** `slop simulator` (`placeId: 79726775281619`, `universeId: 10785761110`)
- **Versi Cloud Terakhir:** **v34** (`TeamCreate`)
- **Toolchain Lokal:** Rojo **`v7.7.1`** (via Aftman global) + Studio MCP + GitHub (`https://github.com/ItsFoina/ai-slop-simulator.git`)

---

## Selesai

- [x] **Slices 01–06 (MVP Core Loop — `approved 2026-12-12`):**
  - Slice 01: Starter Office, `Slot_1` Potato PC, `1 Hz` Slop tick, `UPLOAD`, HUD dasar, `leaderstats`.
  - Slice 02: DataStore `PlayerProfile_v1` + `SessionLock`, retry, autosave `60s`, RTBF, fallback aman.
  - Slice 03: Shop modal 3 tab responsif, katalog 9 item (`PCs`, `Parts`, `Workers`), `Place Now`.
  - Slice 04: Top-Down 3×3 Build Mode (Place, Move, Store), anti-dupe lock, inventory strip.
  - Slice 05: Engine sinergi orthogonal 4-arah (`GridConfig`), `+150 Max Slop` SSD Storage, link beam neon hijau, badge `"FULL"`.
  - Slice 06: Rotating Global Trend Market (`120s`, 5 trend `x1.0..x3.0`), `TrendPill` + tooltip 3s, dan `StreetBillboard`.
- [x] **Slice 07 (`approved 2026-12-13` — MVP v0.1 Selesai!):** Multi-plot (`Plot_1..Plot_6`), `RooftopSign` live, isolasi pengunjung, `FloatingFeedbackPool`, onboarding 4 langkah (otomatis & persetujuan HITL).
- [x] **World Building Blockout ("Slop Valley Town" — versi 14):**
  - Kota kecil berpusat pada **Central Hub Plaza** (`ShopBuildingShell` `"TOWN SHOP HUB"`, 2 kiosk pad, `StreetBillboard` di `(0, 16.5, 38)`), jalan utama + Outer Ring Road + 6 driveway, jarak antar plot `84` stud, cincin pegunungan 360°, serta 4 dinding batas void (`±228`).
- [x] **Dynamic Plot Buildings & Baseplate Hitam (versi 16):**
  - Bangunan kantor dipindah ke `ServerStorage.Templates.OfficeBuilding` dan muncul dinamis hanya saat plot ditempati; plot kosong menjadi **baseplate hitam polos** (`#111418`).
- [x] **Bugfix Tembok/Slot & Raycast Build Mode (versi 17):**
  - Perbaikan `PlotService` (`ownerUserId ~= 0` untuk *Local Server* `-1/-2`), `BuildCameraController` (`ScreenPointToRay`/`WorldToScreenPoint`), guard RTBF `DataService` (`userId > 0`), dan `ModelStreamingMode` (`Persistent`/`Atomic`).
- [x] **Update Toolchain Rojo (`v7.7.1`):** Rojo CLI (`aftman add --global rojo-rbx/rojo@7.7.1`) dan plugin Studio (`RojoManagedPlugin.rbxm`) sudah diperbarui; file memori `AGENTS.md`, `ARCHITECTURE.md`, dan `PROGRESS.md` dibuat.
- [x] **Inisialisasi Git & Koneksi GitHub (`main`):** Menambahkan `.gitignore` dan menghubungkan workspace lokal ke `https://github.com/ItsFoina/ai-slop-simulator.git` (`5955cb2`).
- [x] **Migrasi Penuh ke Rojo (`v7.7.1`):** Mengekspor seluruh **15 script `.luau`** dari Studio **v17** ke `src/{shared,server,client}`, membuat [default.project.json](file:///d:/roblox/default.project.json) (`$ignoreUnknownInstances: true`) & [aftman.toml](file:///d:/roblox/aftman.toml), lolos cek `rojo sourcemap` & `rojo build`, serta menyelaraskan [GEMINI.md](file:///d:/roblox/GEMINI.md) & [CLAUDE.md](file:///d:/roblox/CLAUDE.md) (`5d1ecd7`).
- [x] **Verifikasi Rojo Live Sync (`v7.7.1`):** Terhubung ke `localhost:34872`, uji roundtrip edit lokal `TrendConfig.luau` → Studio sukses & revert bersih (`1343` byte), seluruh `6` plot / `StreetBillboard` / `OfficeBuilding` / `13` Remotes utuh, dan smoke playtest `0` console error.
- [x] **Rebuild Mountains & Batas Void (`v20`):** Membangun ulang cincin gunung 360° di `Workspace.WorldBlockout.Mountains` (`40` `Peak_1..40`, `24` `PeakCap`, `24` `Foothill_1..24`, serta `4` batas void tak terlihat `Boundary_North/South/West/East` di `±228` → `92` part pada `Mountains`, total `177` part `WorldBlockout`), memastikan `Baseplate` `720x16x720`, lolos smoke playtest (`0` error skrip di console), dan tersimpan ke Cloud.
- [x] **Mekanik Kerja PC Manual (`Use PC`) & Otomatisasi Worker 1-ke-1 (`v22`):** Mengubah PC agar pasif `0 Slop/s` (wajib dipakai lewat `ProximityPrompt` `Use PC` `[E]` + `WorkSeat` dan overlay klik `PCWorkController`/`PCWorkService` ber-cooldown server `0.09s`; shortcut `UPLOAD` pindah ke `[U]`), menugaskan `Workers` langsung 1-ke-1 ke slot PC via Build Mode (`SlotWorkers`, model `AssignedWorker`, Move/Unassign/Store anti-dupe, serta blokir klik manual pada PC yang sudah berpegawai), migrasi DataStore `SchemaVersion = 2`, **18 Remote** + **17 script** Rojo tersinkronisasi, dan lolos Playtest QA (`0` error skrip).
- [x] **Buff Kecepatan Part Global ke Semua PC:** Memperluas buff kecepatan Part (`GlobalSpeedBonus` pada `Cooling Fan` `+50%` & `Liquid Cooler` `+100%`) agar berlaku ke **seluruh PC** di plot (klik manual & auto-Worker), memperbarui label katalog (`All PCs +50%` / `+100%`), tampilan `All PCs Buff` & tag `+<X>% ALL` di Build Mode, serta lolos Playtest QA (`+112.5/click` & `120/s` lintas sudut non-adjacent, `0` error).
- [x] **Layout 15 Slot Terkategori (`5` Kiri PC, `5` Kanan PC, `5` Tengah Part — `v25`):** Mengubah `GridSlots` pada `Plot_1..Plot_6` menjadi `15` slot berjejer simetris (`Slot_1..5` PC tembok kiri, `Slot_6..10` PC tembok kanan menghadap lorong tengah, `Slot_11..15` Part di tengah, plus label `SlotTag` & validasi tipe slot `WRONG_SLOT_TYPE`), kamera & highlight Build Mode responsif (`Slot_13` center + guard highlight `Slot_1`), migrasi save `SchemaVersion = 3` (relokasi otomatis Parts v2→v3 ke slot tengah), tersimpan ke Cloud **v25**, dan lolos Playtest QA + inspeksi screenshot (`0` error).
- [x] **Hardware `Servers` & `Worker Manager` + Skill Leveling (`v28`):** Mengganti kategori `Parts` dengan `3` tier **Servers** (`Mini Server`, `Cloud Server`, `Quantum Server`) di `5` slot tengah (`SERVER`) yang menambah `MaxSlop` sekaligus memberi buff kecepatan global ke seluruh PC; me-rename `ai_server_rack` → `quantum_pc`; serta merombak `Workers` menjadi sistem **Worker Manager** (`WorkerConfig`, `WorkerService`, `WorkerManagerController`, tombol HUD `WORKERS [R]`, `IdleWorkersBadge`, `RequestHireWorker`, overhead `WorkerBadge`) tempat Worker direkrut permanen (`1` kali bayar, maks `15`), ditempatkan/dipindah lewat Slot Picker, dan naik level skill (`Lv.1..20`) via `+1 XP/s` selama bekerja. Migrasi save `SchemaVersion = 4` (rename PC, refund penuh `Cash` Parts lama, konversi Worker ke roster `Workers`), **19 Remote** & **20 script** Rojo tersinkronisasi, tersimpan ke Cloud **v28**, dan lolos Playtest QA + verifikasi screenshot (`0` error skrip).
- [x] **Worker Profile Split View, `Fire` Action, & Top-Down Assign Mode (`v30`):** Menjadikan baris pekerja di tab `My Team` dapat diseleksi dengan animasi split layout (`WORKERS` mengecil ke kanan, panel profil [WorkerProfilePanel.luau](file:///d:/roblox/src/client/Client/WorkerProfilePanel.luau) muncul di kiri dengan dummy portrait, level, multiplier, XP bar, status slot, serta tombol `Assign PC`/`Change` dan `Fire` konfirmasi 2-tap); menambahkan `RequestFireWorker` server-authoritative ([WorkerService.luau](file:///d:/roblox/src/server/Services/WorkerService.luau), [EconomyService.luau](file:///d:/roblox/src/server/Services/EconomyService.luau)); serta memindahkan alur penugasan ke mode kamera Top-Down ala Building ([BuildCameraController.luau](file:///d:/roblox/src/client/Client/BuildCameraController.luau) `EnterAssignWorker`, tombol `BACK`, highlight `CURRENT`/`REPLACE`/kosong, dan raycast tap PC); **20 Remote** & **21 script** Rojo tersinkronisasi, tersimpan ke Cloud **v30**, serta lolos Playtest QA & verifikasi screenshot (`0` error skrip).
- [x] **Town Shop Hub Fisik & `UploadPad` Cooldown 2 Detik (`v32`):** Memindahkan seluruh pembelian (`PCs`, `Servers`) dan perekrutan (`Workers`) ke 3 counter fisik ber-`ProximityPrompt` (`PCShopCounter`, `ServerShopCounter`, `WorkerHireCounter`) di dalam `TOWN SHOP HUB` ([TownHubController.luau](file:///d:/roblox/src/client/Client/TownHubController.luau), [ShopController.luau](file:///d:/roblox/src/client/Client/ShopController.luau)); menghapus tombol `SHOP` dan `UPLOAD` dari HUD ([HUDController.luau](file:///d:/roblox/src/client/Client/HUDController.luau)) serta menghapus tab `Hire Staff` dari `WorkerManager` ([WorkerManagerController.luau](file:///d:/roblox/src/client/Client/WorkerManagerController.luau)); serta menambahkan `UploadPad` per-kantor di template `OfficeBuilding` lengkap dengan validasi jarak server & cooldown **2.0 detik** ([EconomyService.luau](file:///d:/roblox/src/server/Services/EconomyService.luau)); **22 script** Rojo & **20 Remote** tersinkronisasi, tersimpan ke Cloud **v32**, serta lolos Playtest QA & inspeksi screenshot (`0` error skrip).
- [x] **Sistem Rebirth & Upgrade Bangunan Kelipatan 5/10 (`v34`):** Menambahkan [RebirthConfig.luau](file:///d:/roblox/src/shared/RebirthConfig.luau) (`BaseCost = 10000`, `CostGrowth = 1.65`, `+0.5x` Money Multiplier per Rebirth, milestone setiap `5`/`10` Rebirth), remote `RequestRebirth`, migrasi `SchemaVersion = 5` (`Rebirths` & `ClaimedMilestones` di [DataService.luau](file:///d:/roblox/src/server/Services/DataService.luau)), eksekusi server `HandleRebirth` yang hanya me-reset `Cash` & `Slop` ke `0` sambil mempertahankan PC, Server, Inventory, dan Worker ([EconomyService.luau](file:///d:/roblox/src/server/Services/EconomyService.luau)), stacking Money Multiplier dengan Global Trend pada payout & preview `UploadPad` ([TownHubController.luau](file:///d:/roblox/src/client/Client/TownHubController.luau)), tombol HUD `REBIRTH [T]` + ready badge `!` ([HUDController.luau](file:///d:/roblox/src/client/Client/HUDController.luau)), modal [RebirthController.luau](file:///d:/roblox/src/client/Client/RebirthController.luau), serta upgrade visual bangunan `UpgradeDecor` Tier `0..4` (`Neon Studio HQ` R5, `Executive Gold Tower` R10, `Cyber Megacorp` R15, `Quantum Empire HQ` R20+) & hook placeholder hadiah milestone di [PlotService.luau](file:///d:/roblox/src/server/Services/PlotService.luau); **24 script** Rojo & **21 Remote** tersinkronisasi, tersimpan ke Cloud **v34**, dan lolos Playtest QA + inspeksi screenshot (`0` error luau game).

---

## Sedang Dikerjakan

- **Sistem Progresi Rebirth & Milestone Bangunan Selesai — Persiapan Ekspansi & Polish:** Siap mengisi hadiah konkrit milestone 5/10 atau lanjut `roblox-economy-balancing`, UI, dan upgrade aset 3D.

---

## Berikutnya

1. **Pengembangan Fitur & Polish Lanjutan (sesuai urutan prioritas Anda):**
   - `roblox-economy-balancing`: penyempurnaan angka ekonomi, kurva XP Worker, & harga tier.
   - `roblox-ui-implementation` & `roblox-animation-audio-feedback`: pemolesan gaya UI, SFX, dan VFX.
   - `roblox-asset-pipeline`: upgrade placeholder 3D menjadi model kantor, komputer, kota, counter Town Hub, dan worker yang lebih detail.

---

## Known Bugs & Catatan Terbuka

- Tidak ada known bugs aktif saat ini.
