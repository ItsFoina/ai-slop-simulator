# PRD — AI Slop Simulator (MVP v0.1)

**Status:** needs-triage
**Feature Slug:** `ai-slop-simulator`
**Target Place:** `slop simulator` (`placeId: 79726775281619`, `universeId: 10785761110`)
**In-Game Language:** English

---

## Player Promise

Build a sleek modern AI startup office while secretly running a chaotic "AI Slop" factory on a free-placement 3×3 office grid. Arrange PCs, Support Parts, and Workers for 4-way neighbor synergies, watch the server-wide Global Trend billboard, and tap **UPLOAD** at peak hype to turn `Slop` into `Cash`.

---

## Core Loop

1. **Build & Optimize Grid:** Buy PCs, Support Parts (Cooling/Storage), and Workers from the Shop into Inventory, then place or rearrange them freely across the **3×3 Grid** (`Slot` 1–9) using Top-Down 1-Tap Build Mode to trigger 4-way orthogonal neighbor synergies (zero penalty when moving or storing items).
2. **Generate `Slop`:** Placed PCs continuously produce `Slop` every server tick up to the player's Storage cap.
3. **Time & `UPLOAD`:** Monitor the rotating server-wide **Global Trend** multiplier and tap **`UPLOAD`** to convert stored `Slop` into `Cash` (`Slop × Trend Multiplier`).
4. **Reinvest:** Spend `Cash` on higher-tier PCs, Storage/Cooling Parts, and Workers to accelerate `Slop/s` and dominate the street Leaderboard.

- **First Fun Action:** `< 10 seconds` (1-tap glowing **Slot 1** to buy & place the starter `Potato PC` with starter `100 Cash`).
- **First Reward Payout:** `~15 seconds` (tap pulsing **`UPLOAD`** once `Slop` starts filling to earn the first `Cash`).

---

## First Session

- **0–3s:** Player spawns inside Floor 1 of their claimed street office plot facing glowing **Slot 1**, starting with **`100 Cash`**. A single non-blocking objective pill reads: `Tap Slot 1 to place your first PC!`.
- **3–10s:** Tapping Slot 1 buys and places a **Potato PC** on Slot 1 with a pop animation and immediate `+5 Slop/s` floating feedback.
- **10–20s:** As `Slop` fills, **`UPLOAD`** pulses gold with a live `Cash` payout preview (`+25 Cash` or more depending on Trend). One tap drains `Slop` to `0`, grants `Cash`, and fires celebratory feedback.
- **20–45s:** Objective pill updates briefly to `Open SHOP to buy a Worker or Cooling Fan!`, pulsing the **`SHOP`** button until opened once.
- **45–60s:** Objective pill clears; player sees neighboring office plots across the street, rooftop `@PlayerName` + `Cash` signs, the Giant Global Trend Billboard, and the Leaderboard (`Cash` & `Slop/s`). **Zero blocking popups or monetization prompts in the first 5 minutes.**

---

## Systems To Build

### Server-Authoritative Systems (`ServerScriptService` — Holds Valuable State)
- **`PlotService` (Server-Authoritative):** Claims/releases street office plots on join/leave, anchors each player's Floor 1 3×3 Grid (`Slot` 1–9), and enforces plot ownership on all interactions.
- **`DataService` (Server-Authoritative — Valuable State):** Loads, session-locks, autosaves, and `BindToClose`-flushes player state (`Cash`, `Slop`, `Inventory`, `GridSlots`, `OnboardingCompleted`, schema version) via `DataStoreService`.
- **`GridService` (Server-Authoritative — Valuable State):** Validates and executes `Place`, `Move`, and `Store` actions across `Slot` 1–9 with per-player transaction locks, computes 4-way orthogonal synergy multipliers, and spawns/cleans up 3D models on the plot.
- **`EconomyService` (Server-Authoritative — Valuable State):** Runs the server `Slop` production tick, enforces `Max Slop` Storage caps, validates `UPLOAD` payouts (`Slop × active Global Trend`), validates Shop purchases and the starter Slot 1 buy, and syncs `leaderstats` (`Cash`, `Slop/s`).
- **`TrendService` (Server-Authoritative):** Manages the synchronized server-wide Global Trend rotation and countdown timer, broadcasting updates to all players and the Street Billboard.

### Shared Configuration & Network (`ReplicatedStorage`)
- **`ItemCatalog` (Shared Module):** Single source of truth defining MVP item IDs, categories (`PCs`, `Parts`, `Workers`), prices, base `Slop/s`, Storage bonuses, adjacency synergy multipliers, and display metadata.
- **`Remotes` (ReplicatedStorage):** Typed `RemoteEvent` / `RemoteFunction` definitions for Shop purchases, `Place`/`Move`/`Store`, `UPLOAD`, HUD state sync, and Global Trend broadcasts.

### Client Presentation Controllers (`StarterPlayerScripts` / `StarterGui`)
- **`HUDController` (Client Presentation):** Renders top status strip (`Cash`, `Slop / Max` bar, `Global Trend` pill), right-edge thumb cluster (`UPLOAD`, `BUILD`, `SHOP`), non-blocking toasts, and the 0–60s onboarding pill.
- **`BuildCameraController` (Client Presentation):** Smoothly tweens camera to an angled Top-Down view over the 3×3 Grid, handles 1-tap tile selection with Green/Cyan/Red synergy highlights and `Move`/`Store` floating pill, and exits cleanly via `DONE`.
- **`ShopController` (Client Presentation):** Manages the 3-tab Shop modal (`PCs`, `Parts`, `Workers`), purchase confirmation states, and 1-tap `Place Now` transition directly into Top-Down Build Mode.
- **`WorldSignifierController` (Client Presentation):** Drives Slot 1 onboarding glow, synergy link beams, pooled `+Slop` / `+Cash` floating text, rooftop `@PlayerName` + `Cash` signs, and the Street Global Trend Billboard.

---

## Player Stories

1. As a new player, I want to tap glowing Slot 1 right after spawning to place my first Potato PC in under 10 seconds, so that I immediately feel the core loop without reading a tutorial.
2. As a player, I want my placed PCs to automatically generate `Slop` up to my Storage cap and convert it into `Cash` when I tap `UPLOAD`, so that I get satisfying active rewards.
3. As a strategic player, I want to see the active Global Trend multiplier and countdown, so that I can time my `UPLOAD` for bigger `Cash` payouts.
4. As a player, I want to buy PCs, Parts, and Workers from a 3-tab Shop into my Inventory and tap `Place Now`, so that expanding my office takes minimal taps.
5. As a mobile player, I want entering Build Mode to shift to a Top-Down camera with large 1-tap tiles and green synergy highlights, so that I can arrange my 3×3 Grid accurately without character occlusion or dragging.
6. As a player, I want to freely `Move` or `Store` any placed item back to my Inventory without losing value, so that I can experiment with 4-way grid synergies risk-free.
7. As a player, I want to place `SSD Storage` Parts to increase my `Max Slop` capacity, so that I can stockpile more `Slop` while waiting for high-multiplier Trends.
8. As a returning player, I want my `Cash`, `Slop`, Inventory items, and 3×3 Grid layout to save automatically, so that my progress survives rejoins and server shutdowns.
9. As a social player, I want to see other players' offices lined up along the same street with rooftop `Cash` signs, a shared Global Trend billboard, and Leaderboard rankings, so that the server feels alive and competitive.
10. As a mobile user, I want all primary buttons (`UPLOAD`, `BUILD`, `SHOP`, `DONE`) placed in comfortable right/top safe zones away from the bottom-left virtual thumbstick and without keyboard requirements, so that the game plays smoothly on phone screens.
11. As a free-to-play player, I want all gameplay-power items in the catalog to remain 100% earnable with `Cash` (and future monetization limited to fair QoL/cosmetics/server boosts), so that progression never feels pay-to-win.

---

## Economy & Monetization

### Currency Sources & Sinks
- **Sources:** Starter grant (`100 Cash` on first join) + `UPLOAD` conversion (`floor(StoredSlop × ActiveTrendMultiplier)`).
- **Sinks:** Purchasing PCs, Support Parts, and Workers in the Shop (100% refundable back to Inventory as placed/stored items, encouraging layout experimentation).

### MVP v0.1 Starter Catalog & Numbers
- **Base Office Storage:** `100 Slop` (without SSD Storage parts).

| Category | Item Name | Price (`Cash`) | Effect |
| :--- | :--- | :---: | :--- |
| **PCs** | `Potato PC` | `100` | `+5 Slop/s` |
| **PCs** | `Gamer Rig` | `450` | `+20 Slop/s` |
| **PCs** | `AI Server Rack` | `1,800` | `+75 Slop/s` |
| **Parts** | `Cooling Fan` | `250` | Adjacent 4-way PCs get `+50% Slop/s` |
| **Parts** | `SSD Storage` | `350` | `+150 Max Slop` capacity |
| **Parts** | `Liquid Cooler` | `1,200` | Adjacent 4-way PCs get `+100% Slop/s` |
| **Workers** | `Intern` | `300` | Adjacent 4-way PCs get `x1.5 Slop/s` |
| **Workers** | `Prompt Engineer` | `1,100` | Adjacent 4-way PCs get `x2.2 Slop/s` |
| **Workers** | `AI Architect` | `3,500` | Adjacent 4-way PCs get `x3.0 Slop/s` |

### Global Trend Pool (Rotates Every `120s`)
- `Low Effort Posts` — `x1.0`
- `6-Finger Art` — `x1.5`
- `Cat Memes` — `x2.0`
- `AI Influencer Drama` — `x2.5`
- `Viral Brainrot` — `x3.0`

### Monetization Status (MVP v0.1)
- **Pre-monetization (none live in MVP v0.1).**
- **Planned Post-MVP (Anti-P2W Rule):** Future monetization is strictly limited to QoL Gamepasses (`Auto-Upload`, `2x Storage`), cosmetics (`VIP` / office & RGB skins), and social Dev Products (`Server Hype 2x` benefiting the whole server). All top-performing PCs, Parts, and Workers remain 100% earnable via F2P `Cash`.

---

## Persistence

- **Persisted via `DataStoreService` (Survives Rejoin / Shutdown):**
  - `Cash` (number)
  - `Slop` (number)
  - `Inventory` (dictionary of `{ [itemId]: count }`)
  - `GridSlots` (array/map for Slots `1..9` storing placed `itemId` or `nil`)
  - `OnboardingCompleted` (boolean)
  - `SchemaVersion` (integer for safe future migrations)
- **Session-Only (Ephemeral):**
  - Assigned street plot index (`PlotId`)
  - Current active server Global Trend & remaining countdown
  - Client Build Mode camera state & temporary UI toast/preview state

---

## UI & Design

All UI surfaces for MVP v0.1 have approved design artifacts ready for implementation:
- **Global UI System:** [DESIGN.md](file:///d:/roblox/design/DESIGN.md)
- **Feature Design Brief (`Status: approved`):** [design.md](file:///d:/roblox/design/features/mvp-core-ui/design.md)
- Covers **Play HUD**, **Top-Down Build Mode**, **Shop Modal**, and **In-World Signifiers**, with English in-game copy, mobile safe-area compliance, and complete 5-state coverage (`Default`, `Empty`, `Loading`, `Error`, `Permission/Locked`).

---

## Mobile & Performance Targets

- **Safe Area & Controls:** `ScreenGui.IgnoreGuiInset = false`, `>= 12px` edge padding, zero clickable buttons in the bottom-left virtual thumbstick quadrant, minimum touch targets `48×48` px (`144×64` px for `UPLOAD`), `10px` minimum button gaps, no precision dragging or keyboard dependency.
- **Performance & Budgets:** Target **60 FPS** on mid-range mobile devices; pool/limit floating `+Slop`/`+Cash` world popups; compute `Slop` production cleanly on server tick (e.g., `1 Hz` batch or deterministic delta) rather than noisy per-frame remote spam; cleanly destroy/reset plot models when a player leaves.

---

## Out Of Scope

Explicitly deferred to Post-MVP / Live-Ops waves:
- Floors 2–5+ vertical tower expansion & Rebirth/IPO prestige
- Overclock / AI Hallucination tap-to-fix mini-event
- Neighbor `Invest / Like` boost & `Co-op Viral Server Goal`
- `Offline Earnings` & Day-7 aspiration reward (`Quantum Server Rack` / `Penthouse Skin`)
- Player-to-player Trading or Gifting
- Live Robux Gamepasses & Dev Products
- Multi-language localization packs beyond English

---

## Risks

1. **Item Duplication or Ghost State on Rapid `Place`/`Move`/`Store`:**
   - *Verification:* Studio playtest rapidly tapping `Place`, `Move`, `Store`, and `Buy` across tiles, then rejoining to confirm `DataStore` inventory + grid counts match exact totals with zero dupes or console errors.
2. **Mobile Top-Down Build Mode Mis-Taps or Camera Lock:**
   - *Verification:* Studio Device Emulator playtest (Phone Portrait & Landscape) entering Build Mode from both `BUILD` and Shop `Place Now`, placing/moving across all 9 tiles, and verifying `DONE` cleanly restores walking camera and controls.
3. **Unclear Synergy Feedback Leading to Passive Gameplay:**
   - *Verification:* Studio playtest placing a `Cooling Fan` and `Intern` adjacent vs non-adjacent to a `Potato PC`, confirming Green tile highlights, synergy beams, and immediate `Slop/s` rate increases are unmistakable without explanation text.
