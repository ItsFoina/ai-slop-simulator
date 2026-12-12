# Slice 06 — Rotating Global Trend Market & Street Billboard

**Status:** ready-to-build
**Category:** enhancement
**Type:** AFK
**Parent PRD:** [PRD.md](file:///d:/roblox/roadmap/ai-slop-simulator/PRD.md)

## What to build

Add the synchronized server-wide **Global Trend Market** so players time their **`UPLOAD`** clicks for maximum `Cash`:
- Server `TrendService` rotates every **`120` seconds** through the 5 MVP satirical Global Trends (avoiding immediate back-to-back repeats):
  - `Low Effort Posts` (`x1.0`)
  - `6-Finger Art` (`x1.5`)
  - `Cat Memes` (`x2.0`)
  - `AI Influencer Drama` (`x2.5`)
  - `Viral Brainrot` (`x3.0`)
- Server broadcasts the active Trend name, multiplier, and server end timestamp (`TrendEndsAt`) to all connected clients.
- `EconomyService` uses the server's authoritative active Trend multiplier when processing `RequestUpload`: grants `floor(StoredSlop × ActiveMultiplier)` `Cash`.
- Play HUD top status strip displays the compact **Global Trend Pill** (`#FF4FD8` Hype Pink, e.g., `Cat Memes x2.0 • 01:42`); tapping the pill shows a lightweight 3s auto-dismiss tooltip (`"Upload now for x2.0 Cash!"`).
- The **`UPLOAD`** button dynamically updates its live `Cash` payout preview (`UPLOAD (+X Cash)`) as both `Slop` and the active Trend change.
- A giant **Street Global Trend Billboard** (`SurfaceGui`) mounted prominently along the street updates in real time with the current Trend name, multiplier, and countdown timer.

## Layers touched

- Client: `HUDController` (`Global Trend` pill + countdown + tap tooltip + live multiplier-adjusted `UPLOAD (+X Cash)` preview), `WorldSignifierController` (Street Global Trend Billboard live display).
- Server (authoritative): `TrendService` (`120s` rotation loop, current trend & end time replication), `EconomyService` (`UPLOAD` payout multiplied by server `TrendService.GetMultiplier()`).
- Remotes: `TrendUpdated` broadcast (`trendId`, `trendName`, `multiplier`, `endsAt`) + initial sync on join.
- Data / persistence: Session-only server state (Global Trend is not saved per player).
- UI: `Global Trend` HUD pill, live `UPLOAD` payout preview, and Giant Street Global Trend Billboard.

## Playtest check (acceptance)

- [x] In a Studio playtest, both the HUD `Global Trend` pill and the Giant Street Billboard show the exact same Trend name, multiplier, and synchronized countdown timer.
- [x] When the Trend rotates (verifiable via 120s cycle or test trigger), both HUD pill and Street Billboard update immediately, and the `UPLOAD (+X Cash)` preview updates proportionally.
- [x] Tapping **`UPLOAD`** with `Slop > 0` during a `x2.0` or `x3.0` Trend awards exact `floor(Slop × Multiplier)` `Cash` validated on the server.
- [x] Tapping the HUD `Global Trend` pill shows the non-blocking `"Upload now for xX Cash!"` tooltip and auto-closes cleanly after ~3s.
- [x] No new console errors.
- [x] Mobile: `Global Trend` pill fits cleanly inside top status strip (`<= 14%` viewport height in Portrait, single row in Landscape) with readable text.

## UI design artifact

- Approved UI system: [DESIGN.md](file:///d:/roblox/design/DESIGN.md)
- Approved feature brief (`Status: approved`): [design.md](file:///d:/roblox/design/features/mvp-core-ui/design.md)

## Blocked by

- [01-starter-office-slot1-upload.md](file:///d:/roblox/roadmap/ai-slop-simulator/slices/01-starter-office-slot1-upload.md)

---

## Build Brief

**Category:** enhancement
**Summary:** Add the authoritative server-wide Rotating Global Trend Market (`120s` cycle), live HUD `Global Trend` pill with tap tooltip and dynamic `UPLOAD` payout preview, and Giant Street Global Trend Billboard.

**Current behavior:** Player `UPLOAD` payouts always use a static `TrendMultiplier = 1.0`, there is no server-wide Global Trend rotation, no HUD `Global Trend` status pill, and no Giant Street Billboard along the street.

**Desired behavior:**
- The shared Global Trend catalog defines the 5 MVP satirical Trends (`Low Effort Posts` `x1.0`, `6-Finger Art` `x1.5`, `Cat Memes` `x2.0`, `AI Influencer Drama` `x2.5`, `Viral Brainrot` `x3.0`) and `120` second rotation interval.
- The server Global Trend service starts with an active Trend, stores `EndsAt` using `workspace:GetServerTimeNow()`, and rotates every `120` seconds while strictly avoiding immediate back-to-back repeats of the current Trend.
- Whenever the Trend changes, the server broadcasts the authoritative Trend payload to all clients and updates the Economy service's multiplier and Street Billboard baseline.
- When a player calls `RequestUpload`, the Economy service uses the server's active Trend multiplier (`math.floor(profile.Slop * activeMultiplier)`) regardless of any client UI value.
- On the client Play HUD, the responsive Top Status Strip displays the compact `Global Trend` pill (`#FF4FD8` Hype Pink accent) showing Trend name, multiplier badge, and live `MM:SS` countdown; on Mobile Portrait (`< 600px` width) it stacks cleanly as a compact 2nd row inside the top-right status area (`<= 14%` viewport height total), and on Landscape/Tablet/Desktop (`>= 600px`) all top pills sit on a single horizontal row clear of top-left Roblox CoreUI.
- Tapping the HUD `Global Trend` pill opens a non-blocking tooltip (`"Upload now for xX.X Cash!"`) that auto-dismisses cleanly after `3` seconds without blocking gameplay taps.
- Both the HUD `UPLOAD` button payout preview (`+X Cash`) and the Giant double-sided Street Billboard (`FrontDisplay` facing Plot 1 and `BackDisplay` facing the street/south) update immediately on Trend change and tick countdowns smoothly at `1 Hz` synced via `workspace:GetServerTimeNow()`.

**Layers & authority:**
- Client: `HUDController` (responsive `Global Trend` pill, `1 Hz` synced timer, non-blocking 3s tap tooltip, dynamic `UPLOAD` Cash preview), `WorldSignifierController` (keeps Street Billboard `FrontDisplay`/`BackDisplay` synced in real time), and client bootstrap subscribing to live broadcasts and requesting initial Trend state.
- Server (authoritative): Global Trend service (`120s` rotation loop without immediate back-to-back repeat, `workspace:GetServerTimeNow()` end timestamp, `RequestTrend` + `TrendUpdated` broadcast) and Economy service (authoritative `math.floor(Slop * TrendService.GetMultiplier())` payout calculation on `RequestUpload`, snapshot multiplier sync).
- Remotes:
  - `RequestTrend` (`RemoteFunction` client -> server): returns current authoritative `{ TrendId, TrendName, Multiplier, Tagline, EndsAt, Duration }` for initial sync on join.
  - `TrendUpdated` (`RemoteEvent` server -> all clients): broadcasts the same authoritative payload whenever the active Trend rotates.
  - Trust boundary: Clients cannot modify or pick the Global Trend; `RequestUpload` payout strictly uses server `TrendService.GetMultiplier()` under the existing player lock/rate-limit (`0.25s` cooldown).
- Data: Session-only server state; Global Trend does not persist in per-player DataStore saves.

**UI design artifact:**
- [DESIGN.md](file:///d:/roblox/design/DESIGN.md)
- [design.md](file:///d:/roblox/design/features/mvp-core-ui/design.md) (`**Status:** approved`)

**Playtest acceptance:**
- [x] In a Studio playtest, HUD `Global Trend` pill and Giant Street Billboard (`FrontDisplay` & `BackDisplay`) display the identical Trend name, multiplier, and synchronized `MM:SS` countdown.
- [x] Rotating the Trend (120s cycle or Studio server test trigger without consecutive repeat) updates HUD pill, Street Billboard, and `UPLOAD (+X Cash)` preview immediately.
- [x] Tapping `UPLOAD` during a high multiplier (`x2.0` / `x3.0`) awards exact `math.floor(Slop * Multiplier)` `Cash` verified on server `leaderstats` and client HUD.
- [x] Tapping the HUD `Global Trend` pill displays `"Upload now for xX.X Cash!"` and auto-dismisses after ~3s.
- [x] Mobile viewport layout check: Portrait (`375×667`) top HUD `<= 14%` viewport height, Landscape (`844×390`) single horizontal row, zero CoreUI overlap.
- [x] No new console errors.

**Out of scope:**
- DataStore persistence of active Global Trend across server restarts.
- Multi-plot office layout, rooftop `@PlayerName` social signs, and visitor plot protections (reserved for Slice 07).

---

## Notes

- **2026-12-12 (Build & Studio Playtest QA):** Built Slice 06 in `slop simulator` (`placeId: 79726775281619`, saved **version 10** via `TeamCreate`; `0` `.lua`/`.luau` files in Git).
  - **Shared Config & Server Trend Authority:** Added `ReplicatedStorage.Shared.TrendConfig` (5 satirical trends, `RotationSeconds = 120`), `TrendUpdated`/`RequestTrend` remotes, and `ServerScriptService.Services.TrendService` (synchronized via `workspace:GetServerTimeNow()`, non-repeating rotation, plus Studio-only `ServerScriptService.TestForceTrend` `BindableFunction`). Wired `EconomyService.HandleUpload` and snapshot sync to read `TrendService.GetMultiplier()` dynamically.
  - **Giant Street Billboard (`Workspace.StreetBillboard`):** Built double-sided gantry at `(0, 16.5, 20)` (`FrontDisplay` facing Plot 1 `-Z` & `BackDisplay` facing `+Z`), updated in real time at `1 Hz` by `WorldSignifierController`.
  - **Live Sync, Rotation & Tooltip QA:** Verified exact sync (`Low Effort Posts x1.0`, `01:45` -> `01:43`) across HUD pill, `FrontDisplay`, and `BackDisplay`; verified 5 random rotations with zero consecutive repeats; verified `Cat Memes (x2.0)` -> `UploadSubLabel = "+500 Cash"` (`250 Slop`) and live mouse tap on `TrendPill` opening `"Upload now for x2.0 Cash!"` with automatic dismissal after `3.02s`.
  - **Authoritative `x3.0` Payout & Mobile Responsive QA:** Under `Viral Brainrot (x3.0)`, `250 Slop` displayed `"+750 Cash"` and `RequestUpload` awarded `750 Cash` (`2028 -> 2778` verified on server `leaderstats` and HUD `"2.78K Cash"`). Verified live `AISlopHUD` responsive layout: `375×667` Portrait bottom edge `85px` (`12.7%` <= `14%`, clean 2-row top strip) and `844×390` Landscape single horizontal row (`H = 44px`). `0` console script errors or warnings.
