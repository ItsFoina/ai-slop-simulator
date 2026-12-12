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
- [x] **Slice 07 (Build & QA Otomatis — versi 12):** Multi-plot (`Plot_1..Plot_6`), `RooftopSign` live, isolasi pengunjung, `FloatingFeedbackPool`, onboarding 4 langkah.
- [x] **World Building Blockout ("Slop Valley Town" — versi 14):**
  - Kota kecil berpusat pada **Central Hub Plaza** (`ShopBuildingShell` `"TOWN SHOP HUB"`, 2 kiosk pad, `StreetBillboard` di `(0, 16.5, 38)`), jalan utama + Outer Ring Road + 6 driveway, jarak antar plot `84` stud, cincin pegunungan 360°, serta 4 dinding batas void (`±228`, `177` part total).
- [x] **Dynamic Plot Buildings & Baseplate Hitam (versi 16):**
  - Bangunan kantor dipindah ke `ServerStorage.Templates.OfficeBuilding` dan muncul dinamis hanya saat plot ditempati; plot kosong menjadi **baseplate hitam polos** (`#111418`).
- [x] **Bugfix Tembok/Slot & Raycast Build Mode (versi 17):**
  - Perbaikan `PlotService` (`ownerUserId ~= 0` untuk *Local Server* `-1/-2`), `BuildCameraController` (`ScreenPointToRay`/`WorldToScreenPoint`), guard RTBF `DataService` (`userId > 0`), dan `ModelStreamingMode` (`Persistent`/`Atomic`).
- [x] **Update Toolchain Rojo (`v7.7.1`):** Rojo CLI (`aftman add --global rojo-rbx/rojo@7.7.1`) dan plugin Studio (`RojoManagedPlugin.rbxm`) sudah diperbarui; file memori `AGENTS.md`, `ARCHITECTURE.md`, dan `PROGRESS.md` dibuat.
- [x] **Inisialisasi Git & Koneksi GitHub (`main`):** Menambahkan `.gitignore` dan menghubungkan workspace lokal ke `https://github.com/ItsFoina/ai-slop-simulator.git`.

---

## Sedang Dikerjakan

- **Transisi Workflow Rojo + GitHub:** Memori proyek dan repository GitHub sudah siap; menunggu izin user untuk mengekspor script Studio ke folder lokal `src/` dan membuat `default.project.json`.
- **Slice 07 — HITL Verification (`[~]` di `ROADMAP.md`):** Menunggu pengecekan manual user di Roblox Studio (Play Solo, 2-Player Local Server, dan Mobile Device Emulator) pasca-bugfix **v17**.

---

## Berikutnya

1. **Migrasi Rojo (dengan izin user):**
   - Ekspor seluruh 11 script `.luau` dari Studio (`v17`) ke `src/{shared,server,client}` + buat `default.project.json`, tes `rojo serve`, selaraskan aturan [GEMINI.md](file:///d:/roblox/GEMINI.md), lalu commit & push ke GitHub.
2. **Finalisasi Slice 07 (`[x]`):** Tandai MVP v0.1 selesai di [ROADMAP.md](file:///d:/roblox/ROADMAP.md) setelah uji manual HITL dinyatakan oke.
3. **Pengembangan Fitur & Polish Lanjutan (sesuai urutan prioritas Anda):**
   - Toko fisik interaktif di dalam `TOWN SHOP HUB` (Central Hub Lobby).
   - `roblox-economy-balancing`: penyempurnaan angka ekonomi & sistem gameplay.
   - `roblox-ui-implementation` & `roblox-animation-audio-feedback`: pemolesan gaya UI, SFX, dan VFX.
   - `roblox-asset-pipeline`: upgrade placeholder 3D menjadi model kantor, komputer, kota, dan worker yang lebih detail.

---

## Known Bugs & Catatan Terbuka

- **Uji Manual Multi-Player & Mobile Pasca-Fix v17 Belum Dikonfirmasi User:** Perbaikan raycast Build Mode dan `UserId` negatif `-1/-2` sudah lolos simulasi QA otomatis di Studio, tetapi belum diuji langsung lewat jendela *2-Player Local Server* & *Device Emulator* oleh user.
- **Plugin Rojo Baru Perlu Restart Studio:** Roblox Studio perlu di-restart sekali agar plugin `RojoManagedPlugin.rbxm` versi **7.7.1** termuat di toolbar Plugins.
- **Aturan Lama di `GEMINI.md`:** [GEMINI.md](file:///d:/roblox/GEMINI.md) masih mencantumkan aturan lama "cloud-only tanpa file `.luau` lokal" dan baru boleh diubah setelah disetujui untuk migrasi Rojo.
