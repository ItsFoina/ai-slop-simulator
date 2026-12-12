# Slice 01 — Starter Office, Slot 1 Potato PC & First Upload (Tracer Bullet)

**Status:** ready-to-build
**Category:** enhancement
**Type:** AFK
**Parent PRD:** [PRD.md](file:///d:/roblox/roadmap/ai-slop-simulator/PRD.md)

## What to build

Deliver the smallest end-to-end playable core loop (**tracer bullet**) for **AI Slop Simulator**:
- On join, the server assigns a starter Floor 1 office plot containing a 3×3 Grid (`Slot` 1–9) and initializes the player with **`100 Cash`**, **`0 Slop`**, and `100` base `Max Slop` storage.
- **Slot 1** glows cleanly with an in-world tap prompt (`"Tap: Potato PC — 100 Cash"`).
- Tapping Slot 1 triggers a server-validated purchase/placement of **`Potato PC`** (`100 Cash`, `+5 Slop/s`): the server deducts `100 Cash`, locks `Potato PC` into Slot 1, spawns the 3D PC model on Slot 1, and marks starter onboarding step 1 complete.
- Every server tick (`1 Hz`), placed PCs generate `Slop` up to `100 Max Slop` and replicate live values to the player.
- Tapping the **`UPLOAD`** button on the right-edge HUD sends a server-validated `Upload` request: the server converts `Slop` into `Cash` (`floor(Slop × 1.0)`), resets `Slop` to `0`, updates `leaderstats` (`Cash`, `Slop/s`), and notifies the client for celebratory feedback.
- HUD enforces empty (`0 Slop` muted state + toast `"Wait for PCs to make Slop"`), loading (RPC lock/spinner), and error fallback states without blocking popups.

## Layers touched

- Client: `HUDController` (top `Cash` + `Slop / Max` bar, right-thumb `UPLOAD` CTA with live payout preview, non-blocking toasts, initial 1-line objective pill), `WorldSignifierController` (Slot 1 glow prompt & tap/click trigger, basic `+Slop`/`+Cash` feedback).
- Server (authoritative): `PlotService` (single starter plot anchor & Slot 1–9 pads), `EconomyService` (`100 Cash` starter grant, `1 Hz` Slop tick, `100` cap, server `Upload × 1.0` conversion, `leaderstats` sync), `GridService` (starter Slot 1 buy & place validation, `Potato PC` model placement).
- Remotes: `ReplicatedStorage.Remotes` (`RequestStarterPlace`, `RequestUpload`, `StateSync`) + minimal `ItemCatalog` entry for `Potato PC`.
- Data / persistence: In-memory session state only in this slice (`DataStore` persistence added in Slice 02).
- UI: Core Play HUD (`Cash` pill, `Slop / Max` bar, right-edge `UPLOAD` button, mobile safe-area compliance).

## Playtest check (acceptance)

- [ ] In a Studio playtest, player spawns inside Floor 1 facing glowing **Slot 1** with `100 Cash` and `0 / 100 Slop`.
- [ ] Tapping Slot 1 within 10s deducts `100 Cash`, spawns **Potato PC** on Slot 1, and starts filling `Slop` at `+5/s` in the HUD bar.
- [ ] Tapping **`UPLOAD`** when `Slop > 0` drains `Slop` to `0` and credits `Cash` accurately on both HUD and `leaderstats`.
- [ ] Tapping **`UPLOAD`** at `0 Slop` shows `"Wait for PCs to make Slop"` without awarding `Cash`; unauthorized/invalid remote calls are rejected by server.
- [ ] No new console errors.
- [ ] Mobile: Play HUD and `UPLOAD` button are readable, >= `64×64` px target, clear of top core UI and bottom-left thumbstick on a phone-sized viewport.

## UI design artifact

- Approved UI system: [DESIGN.md](file:///d:/roblox/design/DESIGN.md)
- Approved feature brief (`Status: approved`): [design.md](file:///d:/roblox/design/features/mvp-core-ui/design.md)

## Blocked by

None — can start immediately.

## Build Brief

**Category:** enhancement
**Summary:** Deliver the core-loop tracer bullet: Floor 1 starter office, 100 Cash starter grant, glowing Slot 1 1-tap Potato PC placement, 1 Hz server Slop generation, and server-validated UPLOAD into Cash.

**Current behavior:** The `slop simulator` place only contains a default `Baseplate` and `SpawnLocation` with no server services, shared catalogs, remotes, or client UI.

**Desired behavior:**
- Players spawn inside Floor 1 facing glowing `Slot 1` with `100 Cash`, `0 Slop`, and `100` base `Max Slop` storage.
- Tapping `Slot 1` (either via the interactive world button or clicking `Slot 1`) sends a starter placement request to the server; the server validates state, deducts `100 Cash`, assigns `Potato PC` (`+5 Slop/s`) to `Slot 1`, spawns the 3D `Potato PC` model, and updates onboarding state.
- A server `1 Hz` loop ticks `Slop` up to `Max Slop` and replicates state.
- Tapping `UPLOAD` sends an upload request to the server; if `Slop >= 1`, the server converts `floor(Slop * 1.0)` into `Cash`, resets `Slop` to `0`, updates `leaderstats`, and replicates state.
- Empty (`0 Slop`), loading (`Loading...`), and error (`"Wait for PCs to make Slop"`) states operate cleanly with zero blocking popups.

**Layers & authority:**
- Client: HUD presentation (`Cash`, `Slop / Max` bar, right-edge `UPLOAD` CTA, loading pill, 1-line objective pill, top-center non-blocking toasts) and world signifier (`Slot 1` glow + tap prompt, floating `+Slop`/`+Cash` text). Uses `UserInputService.PreferredInput` to hide desktop key hints on touch devices.
- Server (authoritative): Plot ownership service (`Plot_1`), grid service (3D `Potato PC` model spawning & `Slop/s` calculation), and economy service (owns `Cash`, `Slop`, `MaxSlop`, `GridSlots`, `OnboardingStep`, `leaderstats`, and `1 Hz` tick).
- Remotes: `RequestState`, `RequestStarterPlace`, `RequestUpload` (`RemoteFunction`s) and `StateSync`, `FeedbackEvent` (`RemoteEvent`s). All client requests are treated as untrusted, guarded by a `0.25s` per-player rate limit and a per-player action lock.
- Data: In-memory session profile per connected player (cleared on leave).

**UI design artifact:** [DESIGN.md](file:///d:/roblox/design/DESIGN.md) · [design.md](file:///d:/roblox/design/features/mvp-core-ui/design.md) (`Status: approved`)

**Playtest acceptance:**
- [ ] In a Studio playtest, player spawns inside Floor 1 facing glowing **Slot 1** with `100 Cash` and `0 / 100 Slop`.
- [ ] Tapping Slot 1 deducts `100 Cash`, spawns **Potato PC** on Slot 1, and starts filling `Slop` at `+5/s`.
- [ ] Tapping **`UPLOAD`** when `Slop > 0` drains `Slop` to `0` and credits `Cash` accurately on both HUD and `leaderstats`.
- [ ] Tapping **`UPLOAD`** at `0 Slop` is rejected safely (`"Wait for PCs to make Slop"`), and duplicate starter placement attempts are rejected by server.
- [ ] No new console errors.
- [ ] Mobile: Play HUD and `UPLOAD` button fit safely on a phone viewport without touching core UI or the bottom-left thumbstick.

**Out of scope:**
- `DataStore` save/load persistence (Slice 02)
- 3-tab Shop Modal & Inventory purchases (Slice 03)
- Top-Down Build Mode `Place`/`Move`/`Store` (Slice 04)
- 4-way Synergy & Storage expansion (Slice 05)
- Rotating Global Trend Market & Street Billboard (Slice 06)
- Multi-plot street & rooftop social signs (Slice 07)


## Notes

- **2026-12-12 (Build & Playtest QA):** Built Slice 01 end-to-end in cloud place `slop simulator` (`placeId: 79726775281619`, saved **version 5** via `TeamCreate`).
  - Verified in live Studio playtest (`Client` + `Server` DataModels): spawn facing glowing Slot 1 with `100 Cash` & `0 / 100 Slop`, empty `UPLOAD` rejected (`"Wait for PCs to make Slop"`), 1-tap `RequestStarterPlace` deducted `100 Cash` & spawned `SlotModel_1` (`Potato PC`, `+5/s`), duplicate starter placement rejected (`"Starter PC already placed"`), `Slop` ticked to `20 / 100`, `RequestUpload` cleared `Slop` & awarded `55 Cash` on both HUD and `leaderstats`, objective pill auto-hid.
  - `get_console_output` showed **0 script/runtime errors**; HUD layout bounds verified (`IgnoreGuiInset = false`, `UploadButton = 164×68` px at bottom-right `16px` margin, top strip `440×50` px clear of top-left CoreUI).
  - Status in `ROADMAP.md` set to `[~]` (awaiting human playtest approval, including mobile Device Emulator check).
