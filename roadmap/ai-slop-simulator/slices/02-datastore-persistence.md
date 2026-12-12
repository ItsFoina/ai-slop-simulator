# Slice 02 — Persistent Profile Save/Load (DataStore)

**Status:** ready-to-build
**Category:** enhancement
**Type:** AFK
**Parent PRD:** [PRD.md](file:///d:/roblox/roadmap/ai-slop-simulator/PRD.md)

## What to build

Make all valuable player progress survive rejoins and server shutdowns using server-authoritative `DataStoreService` persistence:
- On player join, `DataService` loads (or initializes for brand-new players) the canonical profile schema (`SchemaVersion = 1`): `Cash`, `Slop`, `Inventory`, `GridSlots` (`Slot` 1–9), and `OnboardingCompleted`.
- Implements session locking / conflict handling (`UpdateAsync` or session-lock token), periodic autosave (e.g., every `60s`), and `game:BindToClose` safe flush on shutdown.
- While profile hydration is pending (`<= 2s`), the Play HUD displays a clean non-blocking `"Loading..."` state and keeps action buttons locked so starter grants cannot overwrite or duplicate saved data.
- If a returning player already placed `Potato PC` on Slot 1 (or completed onboarding), the server restores their saved 3D models onto `GridSlots` and skips the starter `100 Cash` grant and Slot 1 onboarding prompt.
- Includes safe error handling if `DataStore` fails or Studio API access is disabled (logs clear warning, prevents silent data overwrite).

*(Note for Studio verification: ensure **Enable Studio Access to API Services** is enabled in Game Settings for cloud DataStore testing.)*

## Layers touched

- Client: `HUDController` (`Loading...` hydration state before `StateSync` arrives, safe retry/error toast if load fails).
- Server (authoritative): `DataService` (`DataStoreService` load, session lock, autosave, `BindToClose`), integrated with `PlotService`, `EconomyService`, and `GridService` on player join/leave.
- Remotes: `StateSync` / `ProfileReady` payload carrying hydrated `Cash`, `Slop`, `Inventory`, `GridSlots`, and `OnboardingCompleted`.
- Data / persistence: `DataStoreService` (`PlayerProfile_v1`) persisting `Cash`, `Slop`, `Inventory`, `GridSlots[1..9]`, `OnboardingCompleted`, `SchemaVersion`.
- UI: Play HUD loading skeleton / dimmed pill state before profile loads.

## Playtest check (acceptance)

- [ ] In a Studio playtest (with API Services enabled), new player places `Potato PC` on Slot 1 and taps `UPLOAD` to earn `Cash`.
- [ ] Stopping playtest and starting a new playtest session restores the exact saved `Cash`, `Slop`, and `Potato PC` model on Slot 1 automatically.
- [ ] Returning player does NOT receive a duplicate `100 Cash` starter grant and does NOT see the Slot 1 onboarding glow again.
- [ ] Valuable state is server-validated and survives rejoin/shutdown cleanly.
- [ ] No new console errors (and graceful warning if API access is unavailable).

## UI design artifact

- Approved UI system: [DESIGN.md](file:///d:/roblox/design/DESIGN.md)
- Approved feature brief (`Status: approved`): [design.md](file:///d:/roblox/design/features/mvp-core-ui/design.md)

## Blocked by

- [01-starter-office-slot1-upload.md](file:///d:/roblox/roadmap/ai-slop-simulator/slices/01-starter-office-slot1-upload.md)

## Build Brief

**Category:** enhancement
**Summary:** Persist authoritative player progress (`Cash`, `Slop`, `Inventory`, `GridSlots[1..9]`, `OnboardingStep`, `OnboardingCompleted`, `SchemaVersion`) in `DataStoreService` with session locking, autosave, `BindToClose`, and a safe non-overwrite loading flow.

**Current behavior:** Slice 01 stores player state in server memory only, so stopping/rejoining a session resets `Cash` to `100` and clears placed models from Slot 1.

**Desired behavior:**
- On player join, the persistence service loads or creates canonical `PlayerProfile_v1` keyed `"User_" .. player.UserId` (with `{ player.UserId }` RTBF userIds metadata) using `UpdateAsync` session locking and up to 3 backoff retries.
- `GridSlots` are serialized using string keys (`"1".."9"`) so JSON encoding stays dense; loading sanitizes/migrates types, clamps negative values, filters invalid item IDs, and normalizes `OnboardingStep`.
- While profile load yields, `RequestState` returns `{ Ready = false }` and the HUD displays `"Loading..."` while blocking starter/upload actions so defaults never overwrite saved progress.
- Returning players get their saved `Cash`, `Slop`, and restored 3D models on `GridSlots` without receiving duplicate starter `100 Cash` or re-showing the Slot 1 onboarding prompt.
- Dirty profiles autosave every `60s`, save on `PlayerRemoving` (releasing the session lock), and flush in parallel on `game:BindToClose` with a bounded timeout.
- If Studio API Services are disabled or DataStore fails, `CanSave` stays `false` with a clear server warning and client toast so cloud data is never silently overwritten.

**Layers & authority:**
- Client: `HUDController` keeps `"Loading..."` visible until `Ready == true`; `ClientMain` guards actions while `Ready ~= true` and retries `RequestState` briefly alongside `StateSync`.
- Server (authoritative): `DataService` owns `DataStoreService` access, schema migration/sanitization, session locking, dirty tracking, autosave, and `BindToClose`; `EconomyService` owns runtime profiles, restores 3D models via `GridService`, and calls `MarkDirty` on mutations.
- Remotes: `RequestState` / `StateSync` / `FeedbackEvent` (no client-triggered save remote — saving is 100% server-driven).
- Data: `DataStoreService:GetDataStore("PlayerProfile_v1")` key `"User_<UserId>"`, `SchemaVersion = 1`.

**UI design artifact:** [DESIGN.md](file:///d:/roblox/design/DESIGN.md) · [design.md](file:///d:/roblox/design/features/mvp-core-ui/design.md) (`Status: approved`)

**Playtest acceptance:**
- [ ] In Studio (with API Services enabled), placing Potato PC and uploading updates `Cash` & `Slop` and saves cleanly on stop.
- [ ] Rejoining in a second playtest restores exact `Cash`, `Slop`, and `SlotModel_1` with no duplicate `100 Cash` grant and no Slot 1 onboarding prompt.
- [ ] Schema sanitizer unit test cleanly normalizes missing fields, string slot keys, invalid item IDs, and negative balances.
- [ ] Graceful non-overwrite fallback (`CanSave = false`) if Studio API Services are unavailable.
- [ ] No new console script errors.

**Out of scope:**
- Multi-slot Shop purchases (Slice 03)
- Top-Down Build Mode `Move`/`Store` (Slice 04)
- Offline earnings calculation (Post-MVP)


## Notes

- **2026-12-12 (Build & Studio Verification):** Created `ServerScriptService.Services.DataService` and integrated into `EconomyService`, `ServerMain`, and `ClientMain` (`slop simulator`, saved **version 6** via `TeamCreate`).
  - **Studio API Access Check:** Studio returned `403: StudioAccessToApisNotAllowed (Cannot write to DataStore from studio if API access is not enabled)`. `DataService` detected it on attempt 1, logged a clean fallback warning, set `CanSave = false` (never overwriting cloud data), and kept gameplay functional (`LoadingPill` cleared, `StarterPlace` & `Upload` succeeded, `ForceSaveWhenDisabled == false`).
  - **Sanitizer / Migration Unit Check:** Verified `DataService.SanitizeAndMigrate` clamped negative `Cash` to `0`, replaced non-numeric `Slop`, filtered unknown item IDs and invalid slot index `99`, converted string slot key `"1"` to slot `1`, normalized `OnboardingStep = 3`, and stamped `SchemaVersion = 1`.
  - **Remaining Manual Check:** Enable **Home → Game Settings → Security → Allow Studio Access to API Services** in Roblox Studio, then run 2 playtests back-to-back to verify live cloud DataStore save & rejoin restore (and multi-server conflict testing after publishing).
- **2026-12-12 (Live Cloud DataStore Rejoin QA):** Verified after user enabled **Allow Studio Access to API Services**:
  - **Session #1:** Started fresh (`Cash = 100`, `OnboardingStep = 1`), placed `Potato PC` on Slot 1, ticked `Slop`, uploaded (`Payout = 20`), exited playtest cleanly (`0` script/DataStore errors).
  - **Session #2 (Rejoin):** Automatically loaded `User_1198507705` from `PlayerProfile_v1` with `SessionLock` (`SchemaVersion = 1`), restored `Cash = 20` (no duplicate `100 Cash` grant), `Slop = 100 / 100`, `Slop/s = 5`, `GridSlots["1"] = "potato_pc"`, spawned `SlotModel_1`, hid `StarterSlotPrompt`, hid `LoadingPill`, and hid `ObjectivePill` (`OnboardingStep = 3`, `OnboardingCompleted = true`). `0` script/DataStore errors across start, play, and stop.
