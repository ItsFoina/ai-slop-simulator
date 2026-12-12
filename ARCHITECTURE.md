# ARCHITECTURE.md — AI Slop Simulator

> **Status Sinkronisasi:** Seluruh **15 script `.luau`** telah dimigrasikan dari cloud Studio (**v17**) ke folder lokal `src/` dan dipetakan lewat [default.project.json](file:///d:/roblox/default.project.json) (`$ignoreUnknownInstances: true`). File lokal di `src/` merupakan **Source of Truth** kode yang disinkronkan ke Studio lewat `rojo serve`.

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
└── src/                        # Kode .luau lokal (Source of Truth — 15 file)
    ├── shared/                 -> ReplicatedStorage.Shared
    │   ├── ItemCatalog.luau    # Katalog 9 item (PCs, Parts, Workers), harga, stats, FormatNumber
    │   ├── GridConfig.luau     # Grid 3x3 (Slot_1..9), adjacencies, ComputeProduction & preview sinergi
    │   ├── TrendConfig.luau    # 5 Global Trends (x1.0..x3.0), RotationSeconds = 120, formatter
    │   └── Remotes.luau        # Resolver aman RemoteEvent & RemoteFunction dari ReplicatedStorage.Remotes
    ├── server/                 -> ServerScriptService
    │   ├── ServerMain.server.luau
    │   └── Services/
    │       ├── DataService.luau     # Load/Save Profile, SessionLock, migrasi, RTBF, Autosave, BindToClose
    │       ├── PlotService.luau     # Assign/Release Plot_1..6, spawn/despawn OfficeBuilding, RooftopSign
    │       ├── GridService.luau     # Model prosedural 9 item, Spawn/Remove slot terorientasi CFrame
    │       ├── TrendService.luau    # Rotasi Global Trend 120s tanpa pengulangan berurutan
    │       └── EconomyService.luau  # Player lock, pembelian, place/move/store, Upload, 1Hz Slop tick
    └── client/                 -> StarterPlayer.StarterPlayerScripts
        ├── ClientMain.client.luau
        └── Client/
            ├── HUDController.luau             # Top strip (Cash/Slop/Trend + tooltip 3s), cluster kanan, toasts
            ├── ShopController.luau            # Modal Shop 3 tab responsif + Quick-Place ("Place Now")
            ├── BuildCameraController.luau     # Kamera Top-Down 3x3, raycast ScreenPointToRay, sinergi preview
            └── WorldSignifierController.luau  # FloatingFeedbackPool (6 slot), StarterPrompt, StreetBillboard sync
```

---

## 2. Pembagian Domain (Server / Client / Shared) & Aset Studio

### A. Pembagian Tanggung Jawab Kode
- **Shared (`ReplicatedStorage.Shared`):** Tabel statis & fungsi murni deterministik (`ItemCatalog`, `GridConfig.ComputeProduction`, `TrendConfig`) agar kalkulasi server dan preview UI klien selalu identik tanpa duplikasi rumus.
- **Server (`ServerScriptService`):** Satu-satunya otoritas ekonomi, penempatan grid, status onboarding, kepemilikan plot (`ownerUserId ~= 0`), dan jadwal Trend Global. Mengirim snapshot state ke klien melalui `StateSync` dan hasil `RemoteFunction`.
- **Client (`StarterPlayerScripts`):** Murni input, transisi kamera Build Mode, animasi HUD/popup pool, pembaruan teks `StreetBillboard`, dan pengiriman request aksi ke server. Dilarang menghitung atau menyimpan saldo/inventory secara lokal sebagai sumber kebenaran.

### B. Objek & Aset Non-Rojo di Studio (Dikelola via MCP)
- **`Workspace.Plots.Plot_1..Plot_6`** (`ModelStreamingMode = Persistent`): 6 plot berjarak luas mengelilingi kota (Utara, Selatan, Barat, Timur) mengarah ke Hub. Saat kosong tampil sebagai **baseplate hitam (`#111418`)**; saat ditempati memunculkan model **`Building`**.
- **`ServerStorage.Templates.OfficeBuilding`** (`ModelStreamingMode = Atomic`): Template 8 komponen kantor + `RooftopSign` + `HeaderSign` (`PivotAnchor`) yang di-clone oleh `PlotService` saat player masuk.
- **`Workspace.WorldBlockout` (`177` part):** `CentralHub` (`ShopBuildingShell` `"TOWN SHOP HUB"`, `West/EastKioskPad`), `Roads` (4 jalan utama + Ring Road + 6 driveway), `TownBlocks` (siluet kota & pohon), dan `Mountains` (cincin bukit & gunung 360° + 4 dinding batas void `±228`).
- **`Workspace.StreetBillboard`:** Billboard Global Trend 2-sisi di sisi Selatan Central Hub `(0, 16.5, 38)`.
- **`ReplicatedStorage.Remotes`:** Folder instance Remote standar (dikelola di Studio).

---

## 3. Daftar Remote (`ReplicatedStorage.Remotes`)

| Nama Remote | Tipe | Arah | Fungsi & Validasi |
| :--- | :--- | :--- | :--- |
| `RequestState` | `RemoteFunction` | C → S | Ambil snapshot awal profil + grid player saat join |
| `RequestTrend` | `RemoteFunction` | C → S | Ambil Global Trend aktif & `EndsAt` (`workspace:GetServerTimeNow()`) saat join |
| `RequestStarterPlace` | `RemoteFunction` | C → S | Pasang starter `potato_pc` (`100 Cash`) di `Slot_1`; validasi pemilik & Step 1 |
| `RequestUpload` | `RemoteFunction` | C → S | Konversi seluruh `Slop` menjadi `math.floor(Slop * TrendMultiplier) Cash` |
| `RequestBuyItem` | `RemoteFunction` | C → S | Beli item katalog ke `Inventory`; validasi `itemId` & kecukupan `Cash` (`0.25s` lock) |
| `RequestPlaceItem` | `RemoteFunction` | C → S | Taruh item dari `Inventory` ke `Slot_1..9`; validasi pemilik, stok & slot kosong |
| `RequestMoveItem` | `RemoteFunction` | C → S | Pindah item antar slot kosong; validasi pemilik, slot asal/tujuan |
| `RequestStoreItem` | `RemoteFunction` | C → S | Kembalikan item dari `Slot_1..9` ke `Inventory`; validasi pemilik & hitung ulang rate |
| `StateSync` | `RemoteEvent` | S → C | Sinkronisasi snapshot profil lengkap ke pemilik (`Ready`, `Cash`, `Slop`, `GridSlots` dll.) |
| `FeedbackEvent` | `RemoteEvent` | S → C | Kirim event efek visual (`Toast`, `SlopTick`, `Upload`) |
| `TrendUpdated` | `RemoteEvent` | S → All | Broadcast rotasi Global Trend baru setiap `120` detik |
| `PlotUpdated` | `RemoteEvent` | S → All | Broadcast status klaim/cash/kosong plot agar `SyncPlotInteractions` di semua klien ikut segar |
| `CompleteShopOnboarding` | `RemoteEvent` | C → S | Majukan `OnboardingStep` dari `3 → 4` sekali saat player membuka `SHOP` |

---

## 4. Skema DataStore (`DataService` — `PlayerProfile_v1`)

- **DataStore:** `DataStoreService:GetDataStore("PlayerProfile_v1")`
- **Key Format:** `"User_" .. tostring(userId)` · **RTBF UserIds:** `{ userId }` jika `userId > 0`, selain itu `{}`
- **Keamanan & Locking:** `UpdateAsync` dengan `SessionLock = { JobId, Timestamp }` (`TTL = 120s`), `3x` retry backoff (`0.5s`, `1.0s`, `2.0s`), autosave tiap `60s` untuk profil `dirty`, `BindToClose`, dan fallback *read-only* (`CanSave = false`) jika API DataStore gagal agar progres cloud tidak pernah tertimpa data kosong.

| Field | Tipe | Default / Aturan | Keterangan |
| :--- | :--- | :--- | :--- |
| `SchemaVersion` | `number` | `1` | Versi skema sanitasi/migrasi |
| `Cash` | `number` | `100` (`ItemCatalog.StarterCash`) | Integer `>= 0` |
| `Slop` | `number` | `0` | Angka `>= 0`, di-clamp ke `MaxSlop` saat load |
| `Inventory` | `{ [string]: number }` | `{}` | Jumlah item valid per `itemId` (`>= 1`) |
| `GridSlots` | `{ [string]: string }` | `{}` | Peta `"1".."9"` → `itemId` valid (di-hydrate sebagai numeric key di runtime server) |
| `OnboardingStep` | `number` | `1` (clamp `1..4`) | `1`=Slot 1, `2`=Upload, `3`=Open Shop, `4`=Selesai |
| `OnboardingCompleted` | `boolean` | `false` (`step >= 4`) | Akun lama dengan `true` otomatis bermigrasi ke `Step 4` |
| `SessionLock` | `table?` | `{ JobId, Timestamp }` | Dilepas (`nil`) saat player keluar / `BindToClose` |
