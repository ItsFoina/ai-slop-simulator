# Slice 04 — Top-Down 3×3 Build Mode (Place, Move, Store)

**Status:** ready-to-build
**Category:** enhancement
**Type:** AFK
**Parent PRD:** [PRD.md](file:///d:/roblox/roadmap/ai-slop-simulator/PRD.md)

## What to build

Deliver the mobile-first **Top-Down 3×3 Build Mode** so players can place, rearrange (`Move`), and pick up (`Store`) any owned PC, Part, or Worker across Slots `1..9` without losing items:
- Tapping **`BUILD`** in the Play HUD—or tapping **`Place Now`** right after buying in the Shop—smoothly tweens the camera (`0.35s` Quad Out) to an angled Top-Down view framing all 9 slots (`3×3`) cleanly in the center viewport, pauses walking movement, and makes the player character semi-transparent if standing over the grid.
- Bottom horizontal **Inventory Strip** displays `84×84` px cards for owned unplaced items (showing `"Inventory Empty"` + 1-tap **`Open Shop`** CTA when empty).
- Selecting an Inventory card highlights empty tiles in **Cyan (`#38E8FF`)** and occupied tiles in muted **Coral (`#FF5A5F`)**; tapping an empty tile sends `RequestPlaceItem(itemId, slotIndex)`.
- Tapping an already occupied tile (when no Inventory card is forcing placement, or via inspect tap) opens a compact 2-button floating pill anchored near the tile:
  - **`Move`**: enters move-target mode (empty tiles glow Cyan); tapping an empty tile sends `RequestMoveItem(fromSlot, toSlot)`.
  - **`Store`**: sends `RequestStoreItem(slotIndex)` to remove the 3D model and return `+1` item to `Inventory` with zero loss.
- Server `GridService` validates plot ownership, slot bounds (`1..9`), Inventory count (`>= 1`), and destination emptiness under a strict **per-player transaction lock** so rapid taps can never duplicate items or corrupt `GridSlots` / `Inventory`.
- Tapping **`DONE`** in the top-right safe area exits Build Mode cleanly, hides tile highlights, and restores normal walking camera and character controls.

## Layers touched

- Client: `BuildCameraController` (camera tween rig, movement lock & character transparency, bottom Inventory strip, 1-tap raycast/tile selection, floating `Move`/`Store` pill, `DONE` exit), `ShopController` (`Place Now` wired directly to enter Build Mode with newly bought item selected).
- Server (authoritative): `GridService` (`RequestPlaceItem`, `RequestMoveItem`, `RequestStoreItem` with per-player transaction lock, 3D model instantiation/destruction for all 9 item types on Floor 1 slots), `EconomyService` (recalculates active PC `Slop/s` whenever PCs are placed/stored).
- Remotes: `RequestPlaceItem`, `RequestMoveItem`, `RequestStoreItem`, `StateSync` (`GridSlots[1..9]` + `Inventory`).
- Data / persistence: Full `GridSlots[1..9]` and `Inventory` saved via `DataService`.
- UI: Top-Down Build Mode overlay (top mode bar + legend, `DONE` button, bottom Inventory strip, occupied tile `Move`/`Store` floating pill, empty Inventory `"Open Shop"` CTA).

## Playtest check (acceptance)

- [ ] In a Studio playtest, buying an item in Shop and tapping **`Place Now`** (or tapping **`BUILD`**) smoothly moves the camera into the Top-Down 3×3 view and highlights empty tiles Cyan and occupied tiles Coral.
- [ ] Tapping a Cyan tile places the 3D model onto that `Slot`, decrements `Inventory` by `1`, and updates `Slop/s` if a PC was placed.
- [ ] Tapping an occupied tile shows **`Move`** and **`Store`**: `Move` relocates the item cleanly to another empty tile; `Store` removes the model and returns `+1` to `Inventory`.
- [ ] Rapid-tap stress test (`Place` / `Move` / `Store` clicked rapidly on the same slot) produces zero item duplication, zero phantom models, and exact total item counts across `GridSlots + Inventory` after rejoining.
- [ ] Tapping **`DONE`** restores the walking camera, character opacity, and movement controls cleanly; empty Inventory shows `"Inventory Empty"` + **`Open Shop`**.
- [ ] No new console errors.
- [ ] Mobile: All 9 floor tiles, `84×84` Inventory cards, `Move`/`Store` pill, and `DONE` button are easily tappable without clipping on Phone Portrait & Landscape viewports.

## UI design artifact

- Approved UI system: [DESIGN.md](file:///d:/roblox/design/DESIGN.md)
- Approved feature brief (`Status: approved`): [design.md](file:///d:/roblox/design/features/mvp-core-ui/design.md)

## Blocked by

- [03-shop-and-inventory.md](file:///d:/roblox/roadmap/ai-slop-simulator/slices/03-shop-and-inventory.md)

## Build Brief

**Category:** enhancement
**Summary:** Deliver mobile-first Top-Down 3×3 Build Mode (`Place`, `Move`, `Store`), procedural 3D placeholder models for all 9 MVP items, and server-authoritative anti-dupe grid mutations.

**Current behavior:** Bought items sit in `Inventory`; only Starter Slot 1 placement works, and there is no Top-Down Build Mode or `Move`/`Store` capability.

**Desired behavior:**
- Tapping `BUILD` (or Shop `Place Now`) pauses walking, sets character parts semi-transparent inside the grid, and tweens the camera (`0.35s` Quad Out) to an angled Top-Down view framing Slots `1..9`.
- Bottom horizontal Inventory Strip shows `84×84` px cards (or `"Inventory Empty"` + `Open Shop` button); selecting a card lights empty tiles Cyan (`#38E8FF`) and occupied tiles Coral (`#FF5A5F`).
- 1-tap on an empty tile places the selected item (`RequestPlaceItem`); 1-tap on an occupied tile opens a clamped floating `Move` / `Store` action pill near the tile (`RequestMoveItem` / `RequestStoreItem`).
- Server enforces plot ownership, slot bounds (`1..9`), inventory availability, destination emptiness, `0.25s` rate limit, and per-player transaction locks to prevent rapid-tap duplication.
- Tapping `DONE` cleanly exits Build Mode, resets tiles, and restores normal camera & movement.

**Layers & authority:**
- Client: `BuildCameraController` (Scriptable Top-Down camera rig, Inventory strip, 1-tap raycast tile selection, `Move`/`Store` floating pill, `DONE`), `HUDController` (`SetVisible`), `ClientMain` (`Place Now` & Build Mode RPC wiring).
- Server (authoritative): `GridService` (procedural 3D placeholders for all 9 items + slot spawn/remove) & `EconomyService` (`HandlePlaceItem`, `HandleMoveItem`, `HandleStoreItem` with anti-dupe locks & `DataService.MarkDirty`).
- Remotes: `RequestPlaceItem`, `RequestMoveItem`, `RequestStoreItem` (`RemoteFunction`s) + `StateSync`.
- Data: Full `GridSlots[1..9]` & `Inventory` persisted via `DataService`.

**UI design artifact:** [DESIGN.md](file:///d:/roblox/design/DESIGN.md) · [design.md](file:///d:/roblox/design/features/mvp-core-ui/design.md) (`Status: approved`)

**Playtest acceptance:**
- [ ] `BUILD` and `Place Now` enter angled Top-Down 3×3 Build Mode with Cyan empty / Coral occupied tiles.
- [ ] `Place`, `Move`, and `Store` mutate 3D models, `Inventory`, and `Slop/s` accurately.
- [ ] 5 concurrent rapid-tap `RequestStoreItem` calls yield 1 success, 4 rejections, and 0 item duplication.
- [ ] `DONE` restores walking camera & HUD; multi-slot layout persists across cloud DataStore rejoin.
- [ ] No new console script errors.

**Out of scope:**
- 4-way orthogonal synergy multipliers & `SSD Storage` cap expansion (Slice 05)
- Rotating Global Trend market & Street Billboard (Slice 06)


## Notes

- **2026-12-12 (Build, Anti-Dupe & Live Rejoin QA):** Built Slice 04 in `slop simulator` (`placeId: 79726775281619`, saved **version 8** via `TeamCreate`).
  - **Models & Remotes:** Built procedural 3D placeholder models for all 9 MVP items in `GridService`, added `RequestPlaceItem`, `RequestMoveItem`, `RequestStoreItem` (with sparse-array-safe string-keyed `GridSlots` serialization in `buildSnapshot`), and created `BuildCameraController` (`AISlopBuildOverlay`).
  - **Build Mode & Camera Flow:** Clicking `BUILD` hid `AISlopHUD`, paused walking, switched camera to angled Top-Down `Scriptable`, showed `EmptyBanner` + `Open Shop` when Inventory was empty (`0` items), and displayed `84×84` Inventory card + Cyan empty / Coral occupied tiles when `potato_pc` was bought. Clicking `DONE` restored `Custom` camera, HUD, walking speed, and slate tile colors.
  - **Place / Move / Rapid-Tap Anti-Dupe & Rejoin:** `Place` on Slot 5 (`Slop/s` 25 → 30), `Move` 5 → 3, 5 concurrent `RequestStoreItem(3)` rapid-tap calls returned **1 success + 4 rejected** (`Inventory["potato_pc"] = 1`, 0 dupe), placed onto Slot 2, and rejoined in Session #2 restoring all 6 placed models (`SlotModel_1, 2, 4, 6, 7, 8`, `Slop/s = 30`) with `0` console script/DataStore errors.
