# AGENTS.md — AI Slop Simulator

- **Project:** AI Slop Simulator (`slop simulator`, `placeId: 79726775281619`, `universeId: 10785761110`)
- **Workflow:** Rojo (`v7.7.1` via Aftman) + MCP Roblox Studio + GitHub
- **Repo GitHub:** https://github.com/ItsFoina/ai-slop-simulator.git

---

## 1. Aturan Wajib Pembagian Tugas (Rojo vs MCP vs GitHub)

1. **Rojo = Source of Truth Kode (`.luau` & `default.project.json`):**
   - Semua script `.luau` (di `src/`) dan `default.project.json` **WAJIB** diedit langsung di file lokal dan disinkronkan ke Studio lewat Rojo (`rojo serve`).
   - **DILARANG** mengedit script milik Rojo langsung melalui MCP Roblox Studio (`multi_edit` atau mengubah `.Source` via `execute_luau`). *(Pengecualian sementara hanya untuk proses ekspor migrasi awal dari cloud v17 ke `src/` jika disetujui user.)*
2. **MCP Roblox Studio = Non-Script, Scene 3D & QA:**
   - MCP Roblox Studio hanya dipakai untuk: inspeksi instance & scene 3D (`search_game_tree`, `inspect_instance`), membangun/mengatur objek visual non-script (`Workspace`, `WorldBlockout`, `Plots`, `StreetBillboard`, `ServerStorage.Templates`, `ReplicatedStorage.Remotes`), menjalankan Playtest (`start_stop_play`, `user_mouse_input`, `screen_capture`), dan membaca Console/Output error (`get_console_output`).
3. **Jaga Script Tetap Modular:**
   - Pisahkan kode sesuai domain ke modul kecil yang fokus (`Shared/`, `Services/`, `Client/`).
   - Hindari satu file membengkak terlalu besar (~>400–500 baris); pecah sub-tanggung jawab menjadi helper/module terpisah bila logika melebar.
4. **Siklus Selesai Fitur (Wajib Update Memori & Commit):**
   - Setiap selesai 1 fitur/slice dan **lolos uji Playtest QA** di Roblox Studio (`0` error baru di Output):
     1. Perbarui [PROGRESS.md](file:///d:/roblox/PROGRESS.md) (pindahkan item selesai, catat known bugs/versi baru).
     2. Perbarui [ARCHITECTURE.md](file:///d:/roblox/ARCHITECTURE.md) jika ada folder, modul, Remote, atau skema DataStore baru/berubah.
     3. Siapkan *commit message* GitHub bergaya Conventional Commits (`feat:`, `fix:`, `docs:`, `chore:`) sesuai lingkup perubahan.
5. **Batasan Lingkup Ketat:**
   - **DILARANG** mengubah file atau sistem di luar lingkup fitur yang sedang dikerjakan tanpa persetujuan eksplisit dari user.

---

## 2. Standar Coding Luau & Arsitektur Game

- **Type Checking:** Wajib `--!strict` di baris pertama setiap module/script `.luau`, lengkap dengan `export type` untuk struktur data penting.
- **Server Authority:** Semua state bernilai (`Cash`, `Slop`, `MaxSlop`, `Inventory`, `GridSlots`, kepemilikan plot, `TrendMultiplier`, payout `UPLOAD`, dan onboarding step) divalidasi **100% di server**. Client hanya mengirim *request* dan merender snapshot server; Remote harus menerapkan cooldown/player lock dan validasi argumen ketat.
- **Standar API & Teknis Proyek (Hasil Pembelajaran QA):**
  - Deteksi input perangkat memakai `UserInputService.PreferredInput` (`KeyboardAndMouse` vs non-keyboard), jangan andalkan `TouchEnabled`.
  - Sinkronisasi countdown lintas server-klien memakai `workspace:GetServerTimeNow()`.
  - Raycast & konversi layar pada `ScreenGui` dengan `IgnoreGuiInset = false` wajib memakai `Camera:ScreenPointToRay` dan `Camera:WorldToScreenPoint` (agar sejajar dengan `InputObject.Position` & `AbsolutePosition`).
  - Pemeriksaan pemilik plot wajib memakai `ownerUserId ~= 0` (bukan `> 0`) agar akun uji *Local Server* Studio (`UserId` negatif `-1`, `-2`) berfungsi normal.
  - Metadata RTBF pada `DataStore:UpdateAsync` wajib dicek `if userId > 0 then { userId } else {}`.
  - Model plot (`Plot_1..Plot_6`) memakai `ModelStreamingMode = Persistent` dan template bangunan (`OfficeBuilding`) memakai `Atomic`.
- **Bahasa & Istilah UI:**
  - Teks UI in-game memakai **Bahasa Inggris** dengan istilah kanonik konsisten: `Cash`, `Slop`, `Slot`, `UPLOAD`, `SHOP`, `BUILD`, `DONE`, `Move`, `Store`.
  - Dokumentasi repo, diskusi, dan laporan QA memakai **Bahasa Indonesia**.

---

## 3. Referensi & Status Transisi Dokumen

- Arsitektur teknis & daftar Remote/DataStore: [ARCHITECTURE.md](file:///d:/roblox/ARCHITECTURE.md)
- Status progres & bug tracking: [PROGRESS.md](file:///d:/roblox/PROGRESS.md)
- Peta lifecycle & desain UI: [ROADMAP.md](file:///d:/roblox/ROADMAP.md), [DESIGN.md](file:///d:/roblox/design/DESIGN.md), [design.md](file:///d:/roblox/design/features/mvp-core-ui/design.md)
- **Catatan Transisi:** [GEMINI.md](file:///d:/roblox/GEMINI.md) dan [CLAUDE.md](file:///d:/roblox/CLAUDE.md) saat ini masih berisi aturan lama ("cloud-only tanpa Git kode") dan baru akan diselaraskan setelah langkah migrasi Rojo disetujui user.
