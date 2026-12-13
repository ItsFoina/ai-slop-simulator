# ARCHITECTURE.md — AI Slop Simulator

> **Status Sinkronisasi:** Seluruh **17 script `.luau`** telah disinkronkan antara workspace lokal `src/` (via Rojo `v7.7.1`, [default.project.json](file:///d:/roblox/default.project.json) dengan `$ignoreUnknownInstances: true`) dan Roblox Studio Cloud (**v25**). File lokal di `src/` merupakan **Source of Truth** kode.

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
└── src/                        # Kode .luau lokal (Source of Truth — 17 file)
    ├── shared/                 -> ReplicatedStorage.Shared
    │   ├── ItemCatalog.luau    # Katalog 9 item (PCs Slop/click + Auto/s, Parts buff global/storage, Workers mult) & helper kategori
    │   ├── GridConfig.luau     # Grid 15 slot (1..5 PC kiri, 6..10 PC kanan, 11..15 Part tengah), validasi tipe, & buff global
    │   ├── TrendConfig.luau    # 5 Global Trends (x1.0..x3.0), RotationSeconds = 120, formatter
    │   └── Remotes.luau        # Resolver aman 18 RemoteEvent & RemoteFunction dari ReplicatedStorage.Remotes
    ├── server/                 -> ServerScriptService
    │   ├── ServerMain.server.luau
    │   └── Services/
    │       ├── DataService.luau     # Load/Save Profile (v3), SessionLock, migrasi Worker & relokasi Part v2->v3, RTBF
    │       ├── PlotService.luau     # Assign/Release Plot_1..6, toggle SlotTag, spawn/despawn OfficeBuilding, RooftopSign
    │       ├── GridService.luau     # Model prosedural 9 item, WorkSeat + PromptAnchor UsePCPrompt, AssignedWorker
    │       ├── PCWorkService.luau   # Otoritas sesi duduk Use PC, validasi jarak/slot, click cooldown 0.09s, exit
    │       ├── TrendService.luau    # Rotasi Global Trend 120s tanpa pengulangan berurutan
    │       └── EconomyService.luau  # Player lock, klik manual, validasi tipe slot, assign/unassign Worker, move/store, Upload
    └── client/                 -> StarterPlayer.StarterPlayerScripts
        ├── ClientMain.client.luau
        └── Client/
            ├── HUDController.luau             # Top strip (Cash/Slop/Trend), Upload [U], SetWorkMode, toasts
            ├── ShopController.luau            # Modal Shop 3 tab responsif + Quick-Place ("Place Now" / "Assign Now")
            ├── BuildCameraController.luau     # Kamera Top-Down 15 slot (Slot_13 center), highlight kategori PC/Part & buff global
            ├── PCWorkController.luau          # Overlay Work Mode (WORK / STORAGE FULL — UPLOAD! / EXIT), desktop click & Esc
            └── WorldSignifierController.luau  # FloatingFeedbackPool, StarterPrompt (guard highlight), UsePCPrompt per owner, Billboard
```

---

## 2. Pembagian Domain (Server / Client / Shared) & Aset Studio

### A. Pembagian Tanggung Jawab Kode
- **Shared (`ReplicatedStorage.Shared`):** Tabel statis & fungsi murni deterministik (`ItemCatalog`, `GridConfig.ComputeProduction`, `TrendConfig`) agar kalkulasi server dan preview UI klien selalu identik tanpa duplikasi rumus.
- **Server (`ServerScriptService`):** Satu-satunya otoritas ekonomi, penempatan grid, status onboarding, kepemilikan plot (`ownerUserId ~= 0`), dan jadwal Trend Global. Mengirim snapshot state ke klien melalui `StateSync` dan hasil `RemoteFunction`.
- **Client (`StarterPlayerScripts`):** Murni input, transisi kamera Build Mode, animasi HUD/popup pool, pembaruan teks `StreetBillboard`, dan pengiriman request aksi ke server. Dilarang menghitung atau menyimpan saldo/inventory secara lokal sebagai sumber kebenaran.

### B. Objek & Aset Non-Rojo di Studio (Dikelola via MCP)
- **`Workspace.Plots.Plot_1..Plot_6`** (`ModelStreamingMode = Persistent`): 6 plot berjarak luas mengelilingi kota (Utara, Selatan, Barat, Timur) mengarah ke Hub. Masing-masing memiliki **15 slot terkategori** di `GridSlots`: `Slot_1..5` (`PC` di sisi tembok kiri menghadap ke dalam), `Slot_6..10` (`PC` di sisi tembok kanan menghadap ke dalam), dan `Slot_11..15` (`Part` berjejer di tengah) lengkap dengan label `SlotTag` (`SurfaceGui`). Saat kosong tampil sebagai **baseplate hitam (`#111418`)**; saat ditempati memunculkan model **`Building`**.
- **`ServerStorage.Templates.OfficeBuilding`** (`ModelStreamingMode = Atomic`): Template 8 komponen kantor + `RooftopSign` + `HeaderSign` (`PivotAnchor`) yang di-clone oleh `PlotService` saat player masuk.
- **`Workspace.WorldBlockout` (`177` part):** `CentralHub` (`ShopBuildingShell` `"TOWN SHOP HUB"`, `West/EastKioskPad`), `Roads` (4 jalan utama + Ring Road + 6 driveway), `TownBlocks` (siluet kota & pohon), dan `Mountains` (cincin bukit & gunung 360° + 4 dinding batas void `±228`).
- **`Workspace.StreetBillboard`:** Billboard Global Trend 2-sisi di sisi Selatan Central Hub `(0, 16.5, 38)`.
- **`ReplicatedStorage.Remotes` (`18` instance):** Folder instance Remote standar (dikelola di Studio).

---

## 3. Daftar Remote (`ReplicatedStorage.Remotes` — `18` Remote)

| Nama Remote | Tipe | Arah | Fungsi & Validasi |
| :--- | :--- | :--- | :--- |
| `RequestState` | `RemoteFunction` | C → S | Ambil snapshot awal profil + grid + `SlotWorkers` player saat join |
| `RequestTrend` | `RemoteFunction` | C → S | Ambil Global Trend aktif & `EndsAt` (`workspace:GetServerTimeNow()`) saat join |
| `RequestStarterPlace` | `RemoteFunction` | C → S | Pasang starter `potato_pc` (`100 Cash`) di `Slot_1`; validasi pemilik & Step 1 |
| `RequestUpload` | `RemoteFunction` | C → S | Konversi seluruh `Slop` menjadi `math.floor(Slop * TrendMultiplier) Cash` |
| `RequestBuyItem` | `RemoteFunction` | C → S | Beli item katalog ke `Inventory`; validasi `itemId` & kecukupan `Cash` (`0.25s` lock) |
| `RequestPlaceItem` | `RemoteFunction` | C → S | Taruh PC/Part dari `Inventory` ke `Slot_1..15`; validasi tipe (`WRONG_SLOT_TYPE`), Worker ditolak (`USE_ASSIGN_WORKER`) |
| `RequestMoveItem` | `RemoteFunction` | C → S | Pindah PC/Part antar slot kosong `Slot_1..15` sesuai tipe (`WRONG_SLOT_TYPE`); ikut memindahkan Worker & exit sesi manual |
| `RequestStoreItem` | `RemoteFunction` | C → S | Kembalikan item (serta Worker terpasang) dari `Slot_1..15` ke `Inventory`; hitung ulang rate |
| `RequestAssignWorker` | `RemoteFunction` | C → S | Tugaskan Worker dari `Inventory` ke PC di `Slot_1..10`; auto-exit sesi manual & nonaktifkan `UsePCPrompt` |
| `RequestUnassignWorker` | `RemoteFunction` | C → S | Lepas Worker dari PC di `Slot_1..10` kembali ke `Inventory`; aktifkan lagi `UsePCPrompt` |
| `RequestPCClick` | `RemoteEvent` | C → S | Trigger klik kerja manual saat duduk di PC tanpa Worker; cooldown server `0.09s` |
| `RequestExitPC` | `RemoteEvent` | C → S | Keluar dari sesi duduk `Use PC` dan berdiri dari `WorkSeat` |
| `WorkSessionChanged` | `RemoteEvent` | S → C | Sinkronisasi status sesi `Use PC` aktif/nonaktif beserta `SlopPerClick` terbaru ke klien |
| `StateSync` | `RemoteEvent` | S → C | Sinkronisasi snapshot profil lengkap ke pemilik (`Ready`, `Cash`, `Slop`, `GridSlots`, `SlotWorkers`, dll.) |
| `FeedbackEvent` | `RemoteEvent` | S → C | Kirim event efek visual (`Toast`, `SlopTick`, `ManualWork`, `WorkFull`, `Upload`) |
| `TrendUpdated` | `RemoteEvent` | S → All | Broadcast rotasi Global Trend baru setiap `120` detik |
| `PlotUpdated` | `RemoteEvent` | S → All | Broadcast status klaim/cash/kosong plot agar `SyncPlotInteractions` & `UsePCPrompt` di semua klien segar |
| `CompleteShopOnboarding` | `RemoteEvent` | C → S | Majukan `OnboardingStep` dari `3 → 4` sekali saat player membuka `SHOP` |

---

## 4. Skema DataStore (`DataService` — `PlayerProfile_v1`)

- **DataStore:** `DataStoreService:GetDataStore("PlayerProfile_v1")`
- **Key Format:** `"User_" .. tostring(userId)` · **RTBF UserIds:** `{ userId }` jika `userId > 0`, selain itu `{}`
- **Keamanan & Locking:** `UpdateAsync` dengan `SessionLock = { JobId, Timestamp }` (`TTL = 120s`), `3x` retry backoff (`0.5s`, `1.0s`, `2.0s`), autosave tiap `60s` untuk profil `dirty`, `BindToClose`, fallback *read-only* (`CanSave = false`), migrasi **v1 → v2** (Worker lama di grid dikembalikan ke `Inventory`), serta migrasi **v2 → v3** (Parts pada slot lama `1..10` otomatis direlokasi ke slot `Part` tengah kosong `11..15` sambil mempertahankan PC & Worker).

| Field | Tipe | Default / Aturan | Keterangan |
| :--- | :--- | :--- | :--- |
| `SchemaVersion` | `number` | `3` | Versi skema sanitasi/migrasi |
| `Cash` | `number` | `100` (`ItemCatalog.StarterCash`) | Integer `>= 0` |
| `Slop` | `number` | `0` | Angka `>= 0`, di-clamp ke `MaxSlop` saat load |
| `Inventory` | `{ [string]: number }` | `{}` | Jumlah item valid per `itemId` (`>= 1`) |
| `GridSlots` | `{ [string]: string }` | `{}` | Peta `"1".."15"` → `itemId` PC (`1..10`) / Part (`11..15`) valid |
| `SlotWorkers` | `{ [string]: string }` | `{}` | Peta `"1".."10"` → `workerId` yang ditugaskan 1-ke-1 ke PC pada slot tersebut |
| `OnboardingStep` | `number` | `1` (clamp `1..4`) | `1`=Slot 1, `2`=Use PC & Upload, `3`=Open Shop (Hire Worker), `4`=Selesai |
| `OnboardingCompleted` | `boolean` | `false` (`step >= 4`) | Akun lama dengan `true` otomatis bermigrasi ke `Step 4` |
| `SessionLock` | `table?` | `{ JobId, Timestamp }` | Dilepas (`nil`) saat player keluar / `BindToClose` |
