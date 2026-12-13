# Slice 07 — Multi-Plot Street, Rooftop Social Signs & First-Session Onboarding Polish

**Status:** ready-to-build
**Category:** enhancement
**Type:** HITL
**Parent PRD:** [PRD.md](file:///d:/roblox/roadmap/ai-slop-simulator/PRD.md)

## What to build

Complete the MVP v0.1 social street experience and polish the 0–60s first-session loop for human playtest sign-off:
- **Multi-Plot Slop Street:** Place 6–8 side-by-side office building plots along a central street facing the Giant Global Trend Billboard. `PlotService` dynamically assigns an unoccupied plot on player join and resets/clears all spawned models and signs back to `"Open Office Plot"` when a player leaves.
- **Rooftop Company Signs:** Each claimed building displays a sleek rooftop/facade `SurfaceGui` showing `@PlayerName` and formatted live `Cash` (updates cleanly on balance change) so server competitors can see each other's success from the street.
- **Visitor Plot Protection:** Visitors walking into another player's office see no interactive build prompts, cannot open Build Mode on someone else's grid, and server `GridService` rejects any non-owner `Slot` action.
- **Lightweight World Feedback Polish:** Pooled, non-cluttering floating `+Slop` / `+Cash` world popups above active PCs/office, plus complete 0–60s zero-popup onboarding sequence (`Tap Slot 1` → `UPLOAD` gold pulse → `Open SHOP` gentle pulse → clean fade-out once done).
- **HITL Mobile & Full-Loop Verification:** Run full end-to-end human + Studio Device Emulator verification (Phone Portrait, Phone Landscape, and 2-player local server test) to validate fun factor, readability, and zero first-session friction.

## Layers touched

- Client: `WorldSignifierController` (rooftop `@PlayerName` + `Cash` signs, pooled `+Slop` / `+Cash` popups, visitor prompt hiding, 0–60s onboarding polish), `HUDController` & `BuildCameraController` (strict owner-only plot binding).
- Server (authoritative): `PlotService` (6–8 multi-plot assignment & clean leave reset), `GridService` & `EconomyService` (strict owner-plot enforcement & rooftop sign replication).
- Remotes: `PlotUpdated` / `RooftopSignSync` replication for all street plots.
- Data / persistence: Persists `OnboardingCompleted` and `GridSlots` cleanly across multi-plot assignment on rejoin.
- UI: Rooftop `SurfaceGui`, floating world feedback, complete 0–60s onboarding pill transitions across mobile & desktop.

## Playtest check (acceptance)

- [x] In a Studio playtest (`TestPlotLifecycle` + live client), Player 1 and Rival players claim distinct side-by-side street plots (`Plot_1`..`Plot_6`), each showing its own rooftop `@PlayerName` and live `Cash` total (human 2-player local server visual verification pending HITL).
- [x] Visitors walking onto another player's office plot cannot trigger `StarterClickDetector` (`MaxActivationDistance = 0`), Build Mode, `Move`, or `Store` on that grid; server rejects non-owner slot calls.
- [x] When a Rival player leaves, their plot clears all spawned PC/Part/Worker models cleanly (`PlacedCount = 0`) and returns to `"OPEN OFFICE PLOT"`.
- [x] Onboarding 4-step data migration (`SanitizeAndMigrate` legacy `OnboardingCompleted = true` -> `Step 4`), Step 1/2/3/4 server+HUD logic, and zero-blocking-popup flow implemented and unit/integration checked (human 0–60s fresh-profile playthrough optional in HITL).
- [x] No new console errors; `FloatingFeedbackPool` (6 pre-allocated `BillboardGui`s) animates live ticks with `0` per-tick `PlayerGui` allocations.
- [x] Mobile (HITL): Verified in Studio Device Emulator on both Phone Portrait and Phone Landscape + 2-player Studio Local Server & Rojo Live Sync check (`approved 2026-12-13`).

## UI design artifact

- Approved UI system: [DESIGN.md](file:///d:/roblox/design/DESIGN.md)
- Approved feature brief (`Status: approved`): [design.md](file:///d:/roblox/design/features/mvp-core-ui/design.md)

## Blocked by

- [04-topdown-build-mode.md](file:///d:/roblox/roadmap/ai-slop-simulator/slices/04-topdown-build-mode.md)
- [05-synergy-and-storage.md](file:///d:/roblox/roadmap/ai-slop-simulator/slices/05-synergy-and-storage.md)
- [06-global-trend-market.md](file:///d:/roblox/roadmap/ai-slop-simulator/slices/06-global-trend-market.md)

---

## Build Brief

**Category:** enhancement
**Summary:** Expand the starter office into a 6-plot North/South central street with live rooftop `@PlayerName + Cash` social signs, strict visitor plot isolation, pooled `+Slop`/`+Cash` world popups, and complete 4-step 0–60s zero-popup onboarding persistence.

**Current behavior:** Only `Plot_1` exists without rooftop social signs, the player spawns at global `Workspace.SpawnLocation`, client plot helpers fall back to `Plot_1`, floating world popups allocate/destroy `BillboardGui` instances per tick, and onboarding completes at Step 3 (first Upload) before prompting to open `SHOP`.

**Desired behavior:**
- **6-Plot Slop Street & Environment:** `Workspace.Plots` holds `Plot_1..Plot_6` arranged across North (`0°`) and South (`180°`) sides of the central street facing `Workspace.StreetBillboard` (`(0, 16.5, 20)`) and `Workspace.StreetEnv` road/sidewalks. Each plot has an interior `HeaderSign` (`Face = Back` toward the room), a `PlotSpawn` pad facing `Slot_1`, and a `RooftopSign` displaying `@PlayerName` and formatted live `Cash` (with `"Setting up office..."` while profile loads, or `"OPEN OFFICE PLOT"` when unclaimed).
- **Server-Authoritative Multi-Plot Assignment & Leave Cleanup:** On join, `PlotService` assigns the lowest unclaimed plot (`Plot_1..Plot_6`) before spawning the player's character inside their own `PlotSpawn` facing `Slot_1`. On balance changes (`OnPlayerAdded`, `HandleStarterPlace`, `HandleUpload`, `HandleBuyItem`), `PlotService` updates the plot's rooftop sign attributes/UI and broadcasts `PlotUpdated`. On leave (`ReleasePlot`), all models in `PlacedModels` are cleared and the sign resets to `"OPEN OFFICE PLOT"`.
- **Strict Visitor Plot Protection:** Server plot/grid handlers (`HandleStarterPlace`, `HandlePlaceItem`, `HandleMoveItem`, `HandleStoreItem`, `Slot_1.StarterClickDetector`) reject any player who does not match `OwnerUserId`. Client `BuildCameraController` and `WorldSignifierController` resolve strictly by `OwnerUserId == LocalPlayer.UserId` (zero fallback to `Plot_1`), hide starter world prompts/click detectors on unowned plots (`MaxActivationDistance = 0`), and keep South (`180°`) Build Mode camera & placed model rotations properly oriented toward each plot's entrance.
- **Pooled Feedback & 4-Step 0–60s Onboarding:** `WorldSignifierController` reuses a 6-slot `FloatingFeedbackPool` for `+Slop`/`+Cash` world popups (zero per-tick instance allocation). `DataService` persists `OnboardingStep` (`1..4`) and `OnboardingCompleted` (`step >= 4`), migrating legacy `OnboardingCompleted = true` profiles safely to Step 4. `HUDController` runs Step 1 (`Tap Slot 1`) -> Step 2 (`Tap UPLOAD` + button pulse) -> Step 3 (`Open SHOP to buy a Worker or Cooling Fan!` + Shop stroke pulse) -> Step 4 clean fade-out when `CompleteShopOnboarding` fires on opening Shop.

**Layers & authority:**
- Client: `BuildCameraController` (strict owner plot lookup, local-CFrame top-down camera), `WorldSignifierController` (strict owner lookup, `FloatingFeedbackPool`, visitor `ClickDetector` suppression via `SyncPlotInteractions`), `HUDController` (`Step 3` Shop pulse + smooth objective fade-out), and `ClientMain` (`PlotUpdated` subscription, `CompleteShopOnboarding` trigger, unowned-plot Build guard).
- Server (authoritative): `PlotService` (multi-plot assign/release, spawn CFrame, rooftop sign sync & `PlotUpdated` broadcast), `GridService` (`slotPart.CFrame.Rotation` orientation), `EconomyService` (strict owner checks, rooftop Cash sync, `CompleteShopOnboarding` handler), `DataService` (`OnboardingStep 1..4` migration/persistence), and `ServerMain` (plot assignment before spawn).
- Remotes:
  - `PlotUpdated` (`RemoteEvent` server -> all clients): replicates `{ PlotName, PlotIndex, OwnerUserId, OwnerName, OwnerCash, IsLoading }` on claim/cash change/release.
  - `CompleteShopOnboarding` (`RemoteEvent` client -> server): advances authenticated player's `OnboardingStep` from `3` to `4` once when opening Shop; ignored in all other steps.
  - Trust boundary: Clients never choose plot ownership or rooftop values; all `GridSlots` / `StarterPlace` / `Move` / `Store` actions verify `plot:GetAttribute("OwnerUserId") == player.UserId`.
- Data: Persists `OnboardingStep` (`1..4`) and `OnboardingCompleted` (`step >= 4`) in `DataService` (`PlayerProfile_v1`), preserving existing completed accounts cleanly.

**UI design artifact:**
- [DESIGN.md](file:///d:/roblox/design/DESIGN.md)
- [design.md](file:///d:/roblox/design/features/mvp-core-ui/design.md) (`**Status:** approved`)

**Playtest acceptance:**
- [x] In a Studio playtest, Player 1 and Rival accounts claim distinct plots (`Plot_1`, `Plot_2`, `Plot_3`, `Plot_4`) with rooftop `@PlayerName` + formatted live `Cash` updating after `UPLOAD` and resetting cleanly on leave (`#PlacedModels == 0`, `"OPEN OFFICE PLOT"`).
- [x] Visitors cannot trigger `StarterClickDetector`, Build Mode, `Place`, `Move`, or `Store` on another player's plot; server rejects non-owner slot requests.
- [x] `FloatingFeedbackPool` contains 6 pre-allocated pooled `BillboardGui`s (`0` per-tick `PlayerGui` allocations), and 4-step onboarding + `DataService` migration work with zero blocking popups.
- [x] Mobile (HITL): Verified in Studio Device Emulator on Phone Portrait (`375×667`) and Phone Landscape (`844×390`) + 2-player Local Server & Rojo Live Sync check (`approved 2026-12-13`).
- [x] No new console errors.

**Out of scope:**
- Post-MVP visual style overhaul / custom Blender 3D models (handled after all MVP features are signed off).
- Monetization GamePasses, Trading, or Rebirth mechanics.

---

## Notes

- **2026-12-12 (Build & Automated Slice 07 QA — Awaiting HITL Sign-Off):** Built Slice 07 in `slop simulator` (`placeId: 79726775281619`, saved **version 12** via `TeamCreate`; `0` `.lua`/`.luau` files in Git).
  - **6-Plot Slop Street (`Workspace.Plots.Plot_1..Plot_6` & `Workspace.StreetEnv`):** Built 3 North (`0°`, `Z = -18`) and 3 South (`180°`, `Z = +58`) plots facing the central street (`RoadAsphalt` + `NorthSidewalk`/`SouthSidewalk` + neon road stripes) and `StreetBillboard`. Fixed `BackWall.HeaderSign.Face = Enum.NormalId.Back` (facing inside), added `PlotSpawn` pad inside each plot, and mounted `RooftopSign` (`SignDisplay`, `Face = Back`) atop each `BackWall`. Updated `GridService.SpawnItemOnSlot` and `BuildCameraController.Enter` to use `slot.CFrame.Rotation` / local space so `180°` South plots orient models and Top-Down Build Camera identically.
  - **Multi-Plot Lifecycle, Rooftop Signs & Visitor Isolation (`PlotService`, `EconomyService`, `BuildCameraController`, `WorldSignifierController`):**
    - Verified `Dimas_GamingYTQ` claimed `Plot_1` and spawned `2.9` studs from `Plot_1.PlotSpawn` with `"@Dimas_GamingYTQ"` and `"215 Cash"` -> after `Upload` (`+500`), updated live to `"715 Cash"`, and after a second `Upload` (`+500`) to `"1.22K Cash"`.
    - Verified Studio mock rivals via `ServerScriptService.TestPlotLifecycle`: `MockRival` claimed `Plot_2` (`"@MockRival"`, `"4.25K Cash"`, `PlacedCount = 1`), `RivalThree` claimed `Plot_3`, `SouthCorp` claimed `Plot_4` (`"@SouthCorp"`, `"98K Cash"`, `LookVector.Z = 1` confirming `180°` orientation).
    - Verified Visitor Protection: `Plot_2` and `Plot_4` `StarterClickDetector.MaxActivationDistance == 0` for LocalPlayer; forged `RequestStarterPlace` returned `Success = false` and left `Plot_2.PlacedModels` untouched (`1 -> 1`); removed `Plot_1` client fallback; tested `BuildButton` / `DoneButton` live flow (`BuildOverlayEnabled = true`, `SynergyVisualCount = 6`, clean exit `0`).
    - Verified Leave Cleanup: releasing mock users reset `Plot_2`, `Plot_3`, and `Plot_4` to `OwnerUserId = 0`, `PlacedCount = 0`, `"OPEN OFFICE PLOT"` / `"Claim & build your AI HQ!"`.
  - **Pooled Popups, 4-Step Onboarding & Migration:** Verified `PlayerGui.FloatingFeedbackPool` (`6` pre-allocated `BillboardGui`s) rendered `21` active ticks (`+500 Cash`, `+81.2 Slop`, `+168.8 Slop`) with `0` direct `PlayerGui` child allocations. Verified `DataService.SanitizeAndMigrate` (`nil -> Step 1/false`, legacy `OnboardingCompleted=true -> Step 4/true`, mid-flow `Step 2 -> Step 2/false`).
  - **Mobile Viewport & Console:** Verified `375×667` Portrait top strip `12.7%` height and `844×390` Landscape single horizontal row; `0` script errors/warnings in `get_console_output`. Ready for final HITL manual verification by user.
- **2026-12-13 (HITL Approval & Rojo v7.7.1 Live Sync QA):** User approved Slice 07 (`[x]`, MVP v0.1 complete). Verified `Rojo 7.7.1` live sync connection on `localhost:34872`, preserving all non-Rojo objects (`6` plots, `StreetBillboard`, `OfficeBuilding`, `13` Remotes) via `$ignoreUnknownInstances: true`, roundtrip edit on `src/shared/TrendConfig.luau` propagating cleanly to Studio & reverting to `1343` bytes, and smoke playtest (`StateReady = true`, `Plot1HasBuilding = true`) with `0` console errors.
