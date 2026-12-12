# Slice 05 — 4-Way Neighbor Synergy Engine & Storage Expansion

**Status:** ready-to-build
**Category:** enhancement
**Type:** AFK
**Parent PRD:** [PRD.md](file:///d:/roblox/roadmap/ai-slop-simulator/PRD.md)

## What to build

Bring tactical grid strategy to life with **4-way orthogonal neighbor synergies** and **Storage capacity expansion**, computed server-side from `GridSlots[1..9]`:
- Server `GridService` / `EconomyService` recalculates total `Slop/s` and `Max Slop` whenever any tile changes (`Place`, `Move`, `Store`, or profile hydrate):
  - **Cooling Parts** boost every orthogonally adjacent (up, down, left, right — **not** diagonal) **PC**: `Cooling Fan` adds `+50%` (`+0.5`), `Liquid Cooler` adds `+100%` (`+1.0`) additive speed bonus.
  - **Workers** multiply every orthogonally adjacent **PC**: `Intern` (`x1.5`), `Prompt Engineer` (`x2.2`), `AI Architect` (`x3.0`).
  - **Storage Parts** (`SSD Storage`) increase `Max Slop` capacity by `+150` per placed unit anywhere on the 3×3 grid.
- Client `BuildCameraController` & `WorldSignifierController` read shared `ItemCatalog` rules to illuminate synergy-matching empty tiles **Green (`#22C55E`)** when placing/moving an item, display connecting green **synergy link beams**, and show floating bonus tags (`+50%`, `x1.5`) above boosted pairs.
- Play HUD `Slop / Max` progress bar dynamically updates to show expanded capacity (e.g., `250`, `400`), updated `+X/s` rate badge, and turns coral (`#FF5A5F`) with a pulsing `"FULL"` indicator when `Slop` reaches `Max Slop`.

## Layers touched

- Client: `BuildCameraController` (Green `#22C55E` synergy tile highlights + preview tags), `WorldSignifierController` (glowing green synergy link beams between orthogonal matched tiles), `HUDController` (live `+X/s` rate badge, expanded `Slop / Max` cap, `"FULL"` coral pulse).
- Server (authoritative): `GridService` & `EconomyService` (pure server-side 4-way adjacency synergy calculation, `Max Slop` summation, `leaderstats.Slop/s` update).
- Remotes: `StateSync` carries authoritative computed `SlopPerSecond` and `MaxSlop` alongside `GridSlots`.
- Data / persistence: Derived cleanly on load from persisted `GridSlots[1..9]` in `DataService`.
- UI: Build Mode Green synergy highlights & beams, Play HUD `Slop / Max` expanded bar + `"FULL"` state.

## Playtest check (acceptance)

- [ ] In a Studio playtest, place a `Potato PC` (`+5 Slop/s`) on a center/edge tile, then select `Cooling Fan` in Build Mode: only empty orthogonal (4-way) neighbor tiles next to the PC glow **Green** with `+50%` tag (corners glow Cyan).
- [ ] Placing `Cooling Fan` orthogonally next to `Potato PC` triggers a green synergy link beam and increases HUD & server `Slop/s` from `+5/s` to `+7.5/s`; moving `Cooling Fan` to a diagonal corner removes the bonus back to `+5/s`.
- [ ] Placing an `Intern` orthogonally next to the PC increases rate by `x1.5` (verifiable in `leaderstats` & HUD).
- [ ] Placing an `SSD Storage` anywhere on the grid expands `Max Slop` from `100` to `250`, and letting `Slop` fill to `250 / 250` caps cleanly and shows the `"FULL"` coral state.
- [ ] Total `Slop/s` and `Max Slop` match server calculations after rejoin; no new console errors.
- [ ] Mobile: Synergy green highlights, beams, and `+50%`/`x1.5` tags remain clearly visible from the Top-Down camera on a phone-sized viewport.

## UI design artifact

- Approved UI system: [DESIGN.md](file:///d:/roblox/design/DESIGN.md)
- Approved feature brief (`Status: approved`): [design.md](file:///d:/roblox/design/features/mvp-core-ui/design.md)

## Blocked by

- [04-topdown-build-mode.md](file:///d:/roblox/roadmap/ai-slop-simulator/slices/04-topdown-build-mode.md)

## Build Brief

**Category:** enhancement
**Summary:** Add shared 4-way orthogonal neighbor synergy calculations, `SSD Storage` `+150 Max Slop` expansion, Green `#22C55E` Build Mode synergy highlights & link beams, and HUD `"FULL"` pulse indicator.

**Current behavior:** `GridService.ComputeProduction` only sums raw `SlopPerSecond` and hardcodes `MaxSlop = 100`; Parts and Workers have no production or storage effect yet, and Build Mode only shows Cyan empty / Coral occupied tiles.

**Desired behavior:**
- `GridConfig.ComputeProduction(gridSlots)` computes `MaxSlop = BaseMaxSlop (100) + sum(StorageBonus)` and per-PC rate `SlopPerSecond * (1 + sum(AdjacentSpeedBonus)) * prod(AdjacentMultiplier)` strictly across 4-way orthogonal neighbors (never diagonal), returning `(totalSlopPerSec, maxSlop, activeLinks)`.
- Server `GridService` delegates production math to `GridConfig.ComputeProduction`, and `EconomyService` clamps `Slop = math.min(Slop, MaxSlop)` after `Place`/`Move`/`Store`.
- Build Mode shows Green (`#22C55E`) tile highlights and preview tags (`+50%`, `x1.5`) when placing/moving an item next to a compatible orthogonal partner, plus Neon Green synergy link beams between active matched pairs (cleaned up cleanly on `Exit`).
- Play HUD `Slop / Max` dynamically reflects expanded capacity and pulses `"FULL"` coral when capped.

**Layers & authority:**
- Shared (`ReplicatedStorage.Shared.GridConfig`): single deterministic `ComputeProduction` and `GetPlacementSynergyPreview` formula used by server for authority and client for visual preview.
- Client: `BuildCameraController` (`ClientSynergyVisuals` beams, Green tile highlights, preview tags, expanded `LegendPill`), `HUDController` (`fullBadge` pulse animation).
- Server (authoritative): `GridService` & `EconomyService` recalculate `SlopPerSecond` and `MaxSlop` on every placement/move/store/hydrate and update `leaderstats.Slop/s`.
- Data: Derived cleanly on load from persisted `GridSlots[1..9]`.

**UI design artifact:** [DESIGN.md](file:///d:/roblox/design/DESIGN.md) · [design.md](file:///d:/roblox/design/features/mvp-core-ui/design.md) (`Status: approved`)

**Playtest acceptance:**
- [ ] Orthogonal Cooling/Worker boosts PC rate (`5 -> 7.5 -> 11.25`); diagonal gives 0 bonus; `SSD Storage` expands `MaxSlop` `100 -> 250`.
- [ ] Build Mode highlights synergy-matching empty tiles Green with preview tags and renders Neon Green synergy link beams between active pairs.
- [ ] HUD shows expanded `250 / 250 Slop` and coral `"FULL"` pulse; all rates and models persist across rejoin with `0` console errors.

**Out of scope:**
- Rotating Global Trend Market & Street Billboard (Slice 06)
- Multi-plot street & rooftop social signs (Slice 07)


## Notes

- **2026-12-12 (Build, Synergy & Live Rejoin QA):** Built Slice 05 in `slop simulator` (`placeId: 79726775281619`, saved **version 9** via `TeamCreate`).
  - **Shared Synergy Engine (`GridConfig`):** Implemented 4-way orthogonal synergy (`PC * (1 + sum(AdjacentSpeedBonus)) * prod(AdjacentMultiplier)`), `+150 Max Slop` per `SSD Storage`, and placement synergy previews; verified server unit cases (`5`, `7.5`, diagonal `5`, `11.25`, `MaxSlop = 250`).
  - **Storage Expansion & HUD `FULL`:** Placed `ssd_storage` on Slot 9 (`MaxSlop` `100 → 250`), let `Slop` fill to `250 / 250`, verified `FullBadge.Visible == true` and coral fill bar `#ff5a5f`; storing `ssd_storage` clamped `MaxSlop` back to `100` cleanly.
  - **Green Tile Previews & Synergy Beams:** Selecting `cooling_fan` lit empty Slot 5 Green (`#17472a` / `#22c55e`) with `"+50%"` preview tag; placing on Slot 5 raised `Slop/s` `50 → 60` with 4 Neon Green `SynergyBeam` parts; placing `intern` on Slot 9 stacked `Cooling + Worker` (`60 → 67.5/s`, 6 beams). Exiting via `DONE` left `VisualsRemaining == 0`.
  - **Rejoin Persistence:** Session #2 automatically restored `Slop/s = 67.5`, HUD `"+67.5/s"`, all 9 placed models, and `Inventory["ssd_storage"] = 1` with `0` console script/DataStore errors.
