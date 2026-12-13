# PROGRESS.md — AI Slop Simulator

- **Place:** `slop simulator` (`placeId: 79726775281619`, `universeId: 10785761110`)
- **Versi Cloud Terakhir:** **v17** (`TeamCreate`)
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

---

## Sedang Dikerjakan

- **MVP v0.1 Selesai — Persiapan Fase Pasca-MVP:** Menentukan fokus berikutnya (perbaikan sistem/ekonomi, toko fisik di `TOWN SHOP HUB`, pemolesan UI, atau model 3D).

---

## Berikutnya

1. **Cek `Workspace.WorldBlockout.Mountains`:** Memastikan dengan user apakah folder `Mountains` (saat ini `0` part, menyisakan `85` part di `Roads`/`CentralHub`/`TownBlocks`) memang sengaja dikosongkan atau perlu dibangun ulang.
2. **Pengembangan Fitur & Polish Lanjutan (sesuai urutan prioritas Anda):**
   - Toko fisik interaktif di dalam `TOWN SHOP HUB` (Central Hub Lobby).
   - `roblox-economy-balancing`: penyempurnaan angka ekonomi & sistem gameplay.
   - `roblox-ui-implementation` & `roblox-animation-audio-feedback`: pemolesan gaya UI, SFX, dan VFX.
   - `roblox-asset-pipeline`: upgrade placeholder 3D menjadi model kantor, komputer, kota, dan worker yang lebih detail.

---

## Known Bugs & Catatan Terbuka

- **`Workspace.WorldBlockout.Mountains` Terdeteksi Kosong (`0` part):** Saat cek non-destruktif di Studio terbaru, `Roads` (`22` part), `CentralHub` (`15` part), dan `TownBlocks` (`48` part) hadir (`85` part total), sementara folder `Mountains` berisi `0` part — menunggu konfirmasi user untuk membangun ulang cincin gunung 360° + batas void `±228`.
