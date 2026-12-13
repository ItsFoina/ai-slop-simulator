# ARCHITECTURE.md — AI Slop Simulator

> **Status Sinkronisasi:** Seluruh **21 script `.luau`** telah disinkronkan antara workspace lokal `src/` (via Rojo `v7.7.1`, [default.project.json](file:///d:/roblox/default.project.json) dengan `$ignoreUnknownInstances: true`) dan Roblox Studio Cloud (**v30**). File lokal di `src/` merupakan **Source of Truth** kode.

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
└── src/                        # Kode .luau lokal (Source of Truth — 21 file)
    ├── shared/                 -> ReplicatedStorage.Shared
    │   ├── ItemCatalog.luau    # Katalog 6 item (PCs + Servers buff global/storage), tabel rename & refund migrasi Parts lama
    │   ├── WorkerConfig.luau   # 3 role Worker (Intern/Prompt Engineer/AI Architect), roster max 15, kurva XP & level 1..20
    │   ├── GridConfig.luau     # Grid 15 slot (1..5 PC kiri, 6..10 PC kanan, 11..15 Server tengah), validasi tipe, buff & rate Worker
    │   ├── TrendConfig.luau    # 5 Global Trends (x1.0..x3.0), RotationSeconds = 120, formatter
    │   └── Remotes.luau        # Resolver aman 20 RemoteEvent & RemoteFunction dari ReplicatedStorage.Remotes
    ├── server/                 -> ServerScriptService
    │   ├── ServerMain.server.luau
    │   └── Services/
    │       ├── DataService.luau     # Load/Save Profile (v4), SessionLock, migrasi v1–v3 -> v4 (rename/refund/roster), RTBF
    │       ├── PlotService.luau     # Assign/Release Plot_1..6, toggle SlotTag, spawn/despawn OfficeBuilding, RooftopSign
    │       ├── GridService.luau     # Model prosedural PCs & Servers, WorkSeat + PromptAnchor UsePCPrompt, AssignedWorker + WorkerBadge
    │       ├── PCWorkService.luau   # Otoritas sesi duduk Use PC, validasi jarak/slot, click cooldown 0.09s, exit
    │       ├── TrendService.luau    # Rotasi Global Trend 120s tanpa pengulangan berurutan
    │       ├── WorkerService.luau   # Hire/Assign/Unassign/Fire roster Worker & tick XP per detik produksi aktif + auto level-up
    │       └── EconomyService.luau  # Player lock, klik manual, validasi tipe slot, hire/assign/unassign/fire Worker, move/store, Upload
    └── client/                 -> StarterPlayer.StarterPlayerScripts
        ├── ClientMain.client.luau
        └── Client/
            ├── HUDController.luau             # Top strip (Cash/Slop/Trend), WORKERS [R] + Idle badge, SHOP/BUILD, Upload [U], SetWorkMode
            ├── ShopController.luau            # Modal Shop 2 tab (PCs & Servers) + Quick-Place ("Place Now")
            ├── WorkerManagerController.luau   # Modal AISlopWorkerModal: My Team (baris selektif + split layout ke kanan) & Hire Staff
            ├── WorkerProfilePanel.luau        # Panel profil pekerja kiri (foto dummy portrait, Lv/XP/status, Assign PC/Change & Fire 2-tap)
            ├── BuildCameraController.luau     # Kamera Top-Down 15 slot (Slot_13 center): mode Build PC/Server & Assign Worker ke PC
            ├── PCWorkController.luau          # Overlay Work Mode (WORK / STORAGE FULL — UPLOAD! / EXIT), desktop click & Esc
            └── WorldSignifierController.luau  # FloatingFeedbackPool, StarterPrompt (guard highlight), UsePCPrompt per owner, Billboard
```

---

## 2. Pembagian Domain (Server / Client / Shared) & Aset Studio

### A. Pembagian Tanggung Jawab Kode
- **Shared (`ReplicatedStorage.Shared`):** Tabel statis & fungsi murni deterministik (`ItemCatalog`, `WorkerConfig`, `GridConfig.ComputeProduction`, `TrendConfig`) agar kalkulasi server dan preview UI klien selalu identik tanpa duplikasi rumus.
- **Server (`ServerScriptService`):** Satu-satunya otoritas ekonomi, penempatan grid, roster/XP Worker (`WorkerService`), status onboarding, kepemilikan plot (`ownerUserId ~= 0`), dan jadwal Trend Global. Mengirim snapshot state ke klien melalui `StateSync` dan hasil `RemoteFunction`.
- **Client (`StarterPlayerScripts`):** Murni input, transisi kamera Build Mode, modal Shop & Worker Manager, animasi HUD/popup pool, pembaruan teks `StreetBillboard`, dan pengiriman request aksi ke server. Dilarang menghitung atau menyimpan saldo/inventory secara lokal sebagai sumber kebenaran.

### B. Objek & Aset Non-Rojo di Studio (Dikelola via MCP)
- **`Workspace.Plots.Plot_1..Plot_6`** (`ModelStreamingMode = Persistent`): 6 plot berjarak luas mengelilingi kota (Utara, Selatan, Barat, Timur) mengarah ke Hub. Masing-masing memiliki **15 slot terkategori** di `GridSlots`: `Slot_1..5` (`PC` di sisi tembok kiri menghadap ke dalam), `Slot_6..10` (`PC` di sisi tembok kanan menghadap ke dalam), dan `Slot_11..15` (`Server` berjejer di tengah, label `SlotTag` `SERVER`). Saat kosong tampil sebagai **baseplate hitam (`#111418`)**; saat ditempati memunculkan model **`Building`**.
- **`ServerStorage.Templates.OfficeBuilding`** (`ModelStreamingMode = Atomic`): Template 8 komponen kantor + `RooftopSign` + `HeaderSign` (`PivotAnchor`) yang di-clone oleh `PlotService` saat player masuk.
- **`Workspace.WorldBlockout` (`177` part):** `CentralHub` (`ShopBuildingShell` `"TOWN SHOP HUB"`, `West/EastKioskPad`), `Roads` (4 jalan utama + Ring Road + 6 driveway), `TownBlocks` (siluet kota & pohon), dan `Mountains` (cincin bukit & gunung 360° + 4 dinding batas void `±228`).
- **`Workspace.StreetBillboard`:** Billboard Global Trend 2-sisi di sisi Selatan Central Hub `(0, 16.5, 38)`.
- **`ReplicatedStorage.Remotes` (`20` instance):** Folder instance Remote standar (dikelola di Studio).

---

## 3. Daftar Remote (`ReplicatedStorage.Remotes` — `20` Remote)

| Nama Remote | Tipe | Arah | Fungsi & Validasi |
| :--- | :--- | :--- | :--- |
| `RequestState` | `RemoteFunction` | C → S | Ambil snapshot awal profil + grid + `Workers` + `SlotWorkers` player saat join |
| `RequestTrend` | `RemoteFunction` | C → S | Ambil Global Trend aktif & `EndsAt` (`workspace:GetServerTimeNow()`) saat join |
| `RequestStarterPlace` | `RemoteFunction` | C → S | Pasang starter `potato_pc` (`100 Cash`) di `Slot_1`; validasi pemilik & Step 1 |
| `RequestUpload` | `RemoteFunction` | C → S | Konversi seluruh `Slop` menjadi `math.floor(Slop * TrendMultiplier) Cash` |
| `RequestBuyItem` | `RemoteFunction` | C → S | Beli hardware katalog (`PCs`/`Servers`) ke `Inventory`; validasi `itemId` & kecukupan `Cash` (`0.25s` lock) |
| `RequestPlaceItem` | `RemoteFunction` | C → S | Taruh PC/Server dari `Inventory` ke `Slot_1..15`; validasi tipe (`WRONG_SLOT_TYPE`) |
| `RequestMoveItem` | `RemoteFunction` | C → S | Pindah PC/Server antar slot kosong `Slot_1..15` sesuai tipe (`WRONG_SLOT_TYPE`); ikut memindahkan `workerId` & exit sesi manual |
| `RequestStoreItem` | `RemoteFunction` | C → S | Kembalikan item dari `Slot_1..15` ke `Inventory`; Worker terpasang otomatis dilepas menjadi idle di roster |
| `RequestHireWorker` | `RemoteFunction` | C → S | Rekrut Worker baru (`intern`/`prompt_engineer`/`ai_architect`) ke roster `Workers` (maks `15`, bayar 1x `HirePrice`) |
| `RequestAssignWorker` | `RemoteFunction` | C → S | Tugaskan `workerId` dari roster ke PC di `Slot_1..10` (pindah dari slot lama bila sedang aktif); nonaktifkan `UsePCPrompt` |
| `RequestUnassignWorker` | `RemoteFunction` | C → S | Lepas Worker dari PC di `Slot_1..10` kembali idle di `Workers`; aktifkan lagi `UsePCPrompt` |
| `RequestFireWorker` | `RemoteFunction` | C → S | Pecat/hapus Worker permanen dari `Workers` (lepas slot PC bila sedang bekerja & aktifkan lagi `UsePCPrompt`) |
| `RequestPCClick` | `RemoteEvent` | C → S | Trigger klik kerja manual saat duduk di PC tanpa Worker; cooldown server `0.09s` |
| `RequestExitPC` | `RemoteEvent` | C → S | Keluar dari sesi duduk `Use PC` dan berdiri dari `WorkSeat` |
| `WorkSessionChanged` | `RemoteEvent` | S → C | Sinkronisasi status sesi `Use PC` aktif/nonaktif beserta `SlopPerClick` terbaru ke klien |
| `StateSync` | `RemoteEvent` | S → C | Sinkronisasi snapshot profil lengkap ke pemilik (`Ready`, `Cash`, `Slop`, `Workers`, `GridSlots`, `SlotWorkers`, dll.) |
| `FeedbackEvent` | `RemoteEvent` | S → C | Kirim event efek visual (`Toast` incl. Worker level-up, `SlopTick`, `ManualWork`, `WorkFull`, `Upload`) |
| `TrendUpdated` | `RemoteEvent` | S → All | Broadcast rotasi Global Trend baru setiap `120` detik |
| `PlotUpdated` | `RemoteEvent` | S → All | Broadcast status klaim/cash/kosong plot agar `SyncPlotInteractions` & `UsePCPrompt` di semua klien segar |
| `CompleteShopOnboarding` | `RemoteEvent` | C → S | Majukan `OnboardingStep` dari `3 → 4` sekali saat player membuka `SHOP` atau `WORKERS` |

---

## 4. Skema DataStore (`DataService` — `PlayerProfile_v1`)

- **DataStore:** `DataStoreService:GetDataStore("PlayerProfile_v1")`
- **Key Format:** `"User_" .. tostring(userId)` · **RTBF UserIds:** `{ userId }` jika `userId > 0`, selain itu `{}`
- **Keamanan & Locking:** `UpdateAsync` dengan `SessionLock = { JobId, Timestamp }` (`TTL = 120s`), `3x` retry backoff (`0.5s`, `1.0s`, `2.0s`), autosave tiap `60s` untuk profil `dirty`, `BindToClose`, fallback *read-only* (`CanSave = false`), migrasi **v1–v3 → v4**: merename `ai_server_rack` → `quantum_pc`, me-refund harga penuh `Cash` untuk item Parts lama (`cooling_fan`, `ssd_storage`, `liquid_cooler`) di grid maupun inventory, serta mengonversi Worker lama di `Inventory`/`GridSlots`/`SlotWorkers` menjadi entri `WorkerRecord` di `Workers`.

| Field | Tipe | Default / Aturan | Keterangan |
| :--- | :--- | :--- | :--- |
| `SchemaVersion` | `number` | `4` | Versi skema sanitasi/migrasi |
| `Cash` | `number` | `100` (`ItemCatalog.StarterCash`) | Integer `>= 0` |
| `Slop` | `number` | `0` | Angka `>= 0`, di-clamp ke `MaxSlop` saat load |
| `Inventory` | `{ [string]: number }` | `{}` | Jumlah item hardware valid per `itemId` (`PCs`/`Servers`, `>= 1`) |
| `Workers` | `{ [string]: WorkerRecord }` | `{}` | Roster staff (`Id`, `RoleId`, `Name`, `Level` `1..20`, `XP`); maks `15` |
| `NextWorkerSeq` | `number` | `1` | Counter unik pembuat ID `w_<seq>` |
| `GridSlots` | `{ [string]: string }` | `{}` | Peta `"1".."15"` → `itemId` PC (`1..10`) / Server (`11..15`) valid |
| `SlotWorkers` | `{ [string]: string }` | `{}` | Peta `"1".."10"` → `workerId` pada `Workers` yang ditugaskan ke PC tersebut |
| `OnboardingStep` | `number` | `1` (clamp `1..4`) | `1`=Slot 1, `2`=Use PC & Upload, `3`=Open Workers/Shop, `4`=Selesai |
| `OnboardingCompleted` | `boolean` | `false` (`step >= 4`) | Akun lama dengan `true` otomatis bermigrasi ke `Step 4` |
| `SessionLock` | `table?` | `{ JobId, Timestamp }` | Dilepas (`nil`) saat player keluar / `BindToClose` |
