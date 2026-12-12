# UI Design Brief — MVP Core UI (`mvp-core-ui`)

**Status:** approved
**Feature:** `mvp-core-ui`
**Dependencies:** [DESIGN.md](file:///d:/roblox/design/DESIGN.md)
**Target Scope:** **AI Slop Simulator — MVP v0.1** (Play HUD, Top-Down 3×3 Build Mode, Shop Modal, In-World Onboarding & Street Signifiers)

---

## 1. User Goals & Surfaces Covered

| Surface | Type | Primary User Goal |
| :--- | :--- | :--- |
| **A. Play HUD** | Persistent `ScreenGui` | Track `Cash`, `Slop / Max` Storage, and active **Global Trend** multiplier at a glance; trigger **`UPLOAD`**, **`BUILD`**, or **`SHOP`** with one thumb tap. |
| **B. Top-Down Build Mode** | Mode Overlay + Camera Rig | View the entire **3×3 Floor 1 Grid** from above without character occlusion; 1-tap to place Inventory items with live synergy preview, or tap occupied tiles to `Move` / `Store`. |
| **C. Shop Modal** | Modal Sheet | Browse 3 item categories (`PCs`, `Parts`, `Workers`), compare concise stats, buy with 1 tap, and immediately enter Build Mode via `Place Now`. |
| **D. In-World Signifiers** | `BillboardGui` / `SurfaceGui` / Highlights | Guide the first 30 seconds without text walls; show tile availability/synergy, live `+Slop` / `+Cash` feedback, and neighbor street visibility. |

---

## 2. First-Session Onboarding Sequence (0–60 Seconds)

Follows `roblox-game-ux` onboarding order (zero modal interruptions):

1. **0–3s (Spawn Facing Objective):** Player spawns inside Floor 1 facing **Slot 1** (center-front tile glowing bright cyan/gold) with **`100 Cash`** in top HUD. All secondary distractions stay quiet; a compact non-blocking top-center pill reads: `Tap Slot 1 to place your first PC!`.
2. **3–10s (First Action <10s):** Tapping the glowing **Slot 1** (or clicking the floating world button `"Buy & Place: Potato PC — 100 Cash"`) immediately spends `100 Cash`, drops **Potato PC** onto Slot 1 with a pop animation + particle burst, and starts filling the `Slop` bar (`+5 Slop/s`).
3. **10–20s (Immediate Feedback & Reward):** Floating `+5 Slop` popups appear above the PC. Once `Slop >= 10`, the **`UPLOAD`** button pulses with `Accent.Cash` gold glow and shows live payout preview (e.g., `UPLOAD (+25 Cash)`). Tapping **`UPLOAD`** drains `Slop` to `0`, fires confetti/sound feedback, and increments `Cash`.
4. **20–45s (Next Short Goal):** The 1-line objective pill updates to `Open SHOP to buy a Worker or Cooling Fan!`, while the **`SHOP`** button gently pulses until opened once.
5. **45–60s (Social & Loop Context):** Objective pill fades out cleanly; player notices the **Street Global Trend Billboard** (e.g., `Cat Videos x2.0`) and neighboring players' office towers across the street + standard Roblox Leaderboard (`Cash` & `Slop/s`).

---

## 3. Surface Specifications

### Surface A — Play HUD

- **Top Center-Right Status Strip** (leaves top-left clear for Roblox Core Menu/Chat icons):
  - **`Cash` Pill:** Gold coin icon + formatted `Cash` counter (`#FFD147`), scale bounce on gain.
  - **`Slop` Storage Bar:** Acid green progress bar (`#39FF88`) showing `Slop / Max` (e.g., `45 / 100`) and `+X/s` rate badge. Turns coral (`#FF5A5F`) + pulses `"FULL"` badge when `100%` capped.
  - **`Global Trend` Pill:** Hype pink badge (`#FF4FD8`) showing active trend name + multiplier + timer (e.g., `🔥 Cat Memes x2.0 • 01:42`). Tapping opens a tiny non-blocking tooltip explaining `"Upload now for x2.0 Cash!"` (auto-closes in 3s).
- **Right-Edge Thumb Cluster** (bottom-right safe area; bottom-left stays completely empty for virtual thumbstick):
  - **`UPLOAD` (Hero CTA):** `144×64` px (`UDim2` responsive) gold pill with icon + `"UPLOAD"` + dynamic preview sublabel (`+120 Cash`).
  - **`BUILD` Button:** `64×64` px icon+label button (`#38E8FF` accent). Badge dot shows unplaced item count in Inventory (e.g., `2`).
  - **`SHOP` Button:** `64×64` px icon+label button (`#1E2636` with crisp border).
- **Onboarding Objective Pill:** Single-line compact pill below top strip (`max 1 line`), visible only until player completes first `Upload` and opens `Shop` once.

### Surface B — Top-Down Build Mode Overlay

- **Camera Transition:** Tween camera (`0.35s` Quad Out) to an angled top-down vantage framing all **9 slots (`3×3`)** cleanly inside the center 65% of the screen (unobstructed by top bar or bottom strip). Player movement is paused while in Build Mode; character turns semi-transparent if standing inside the grid.
- **Top Mode Bar:**
  - Left/Center: Mode label (`BUILD MODE — Tap a tile to place`) + compact 3-dot legend (`Green = Synergy`, `Cyan = Empty`, `Red = Occupied`).
  - Right safe area: Prominent **`DONE`** button (`110×48` px, `#22C55E` / `#38E8FF` accent) to exit Build Mode immediately.
- **Bottom Horizontal Inventory Strip:**
  - Height `~110px` anchored bottom-center (`safe margin >= 12px`, centered so neither thumbstick nor corners block it).
  - Horizontal `ScrollingFrame` of `84×84` px item cards showing item icon, short name (`Cooling`, `Intern`), quantity badge (`x2`), and category color strip (`PC` / `Part` / `Worker`).
  - Selecting a card highlights it with a `3px` `#38E8FF` stroke and illuminates all 9 floor tiles:
    - **Green (`#22C55E`) + `+Bonus` preview tag:** Empty tile adjacent (4-way orthogonal) to a compatible neighbor (e.g., Cooling Fan next to a PC, Worker next to a PC).
    - **Cyan (`#38E8FF`):** Empty tile (valid placement, no extra synergy).
    - **Coral (`#FF5A5F` muted):** Occupied tile.
- **Tap Occupied Tile (When Editing/Moving):**
  - Tapping an already occupied tile raises a compact 2-button floating pill anchored near the tile (clamped inside safe screen bounds):
    - **`Move`** (picks item up into placement preview; tap any empty Green/Cyan tile to relocate immediately — zero loss).
    - **`Store`** (returns item to Inventory immediately; clears tile).

### Surface C — Shop Modal

- **Container:** Centered sheet (`92%` width on mobile portrait up to `MaxSize 760×560` on desktop/tablet), `Surface.Primary` (`#141923`) with dimmed scrim (`0.45`).
- **Header:** `"SHOP"` title + live `Cash` badge + `>= 48×48` px **`X`** close button.
- **Category Tabs (3 Tabs, Equal Width):**
  1. `PCs` — Generates `Slop/s` (e.g., *Potato PC*, *Gamer Rig*, *AI Server Rack*).
  2. `Parts` — Support boosts (e.g., *Cooling Fan* `[Adj. +50% Speed]`, *SSD Drive* `[+150 Storage]`).
  3. `Workers` — Staff multipliers (e.g., *Intern* `[Adj. x1.5]`, *Prompt Eng* `[Adj. x2.2]`).
- **Item Cards (`2 cols` mobile portrait, `3 cols` tablet/desktop):**
  - Icon thumbnail + concise Item Name + 1-line Stat Pill + Buy CTA (`100 Cash`, `500 Cash`).
  - **Quick-Place Flow:** Immediately after buying an item, the button flips briefly (`1.5s` or toast action pill) to **`Place Now`** (`#22C55E`). Tapping **`Place Now`** closes the Shop, enters **Top-Down Build Mode**, and pre-selects the newly bought item so mobile players can drop it in 2 taps total.

### Surface D — In-World Signifiers

- **Slot Floor Tiles (3×3 Grid):** Subtle recessed floor pads with corner brackets; glow brightly only during Build Mode or Slot 1 onboarding.
- **Synergy Link Preview:** Thin glowing green beam/arc connects orthogonal synergized tiles (e.g., `Cooling Fan ↔ PC` or `Intern ↔ PC`) while placing or inspecting in Build Mode, plus floating `+50%` / `x1.5` tag.
- **World Production Feedback:** Crisp small floating `+Slop` / `+Cash` numbers (`BillboardGui`, pooled/lightweight, fades in `0.7s`).
- **Street Visibility (MVP Social Context):**
  - Large **Global Trend Billboard** visible down the center street showing current Trend name & multiplier (`x1.5` – `x3.0`).
  - Rooftop/Facade **Company Sign** (`SurfaceGui`) on each plot displaying `@PlayerName` + total `Cash` (updates cleanly on change).

---

## 4. Responsive Layout Matrix

| Viewport | Top Status Strip | Primary Action Cluster | Shop Grid | Build Mode Inventory |
| :--- | :--- | :--- | :--- | :--- |
| **Mobile Portrait** (`< 600px` wide) | 2 compact rows stacked top-right/center (`Cash` + `Slop` row 1, `Trend` pill row 2), `<= 14%` height | Vertical stack bottom-right (`SHOP`, `BUILD`, hero `UPLOAD` at bottom) | `2` columns, full-width bottom/center sheet (`94% W × 75% H`) | Full-width bottom strip (`94% W × 108px`), horizontal scroll |
| **Mobile Landscape** (`600–900px` wide, short height) | Single horizontal top-center/right bar (`Cash` \| `Slop` \| `Trend`), `<= 44px` tall | Bottom-right compact cluster (`UPLOAD` large + `BUILD`/`SHOP` side-by-side above it) | `3` columns, `86% W × 84% H` centered modal | Centered bottom strip (`78% W × 96px`), horizontal scroll |
| **Tablet** (`900–1200px`) | Single horizontal top bar with generous spacing | Bottom-right cluster (`72×72` buttons, `160×68` `UPLOAD`) | `3` columns, max `720×520` px modal | Centered bottom strip (`MaxWidth 640px × 104px`) |
| **Desktop** (`>= 1200px`) | Single centered top bar (`MaxWidth 620px`) | Bottom-right cluster + optional hotkey hints (`[E]` Upload, `[B]` Build — hidden on touch) | `3` columns, max `760×560` px modal | Centered bottom strip (`MaxWidth 680px × 112px`) |

---

## 5. Complete State Matrix

Every surface handles all five mandatory UX states explicitly:

| Surface | Default | Empty | Loading | Error | Permission / Locked |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Play HUD (`UPLOAD`)** | Shows live `Cash`, `Slop / Max`, active `Trend`, and `UPLOAD (+X Cash)` | When `Slop == 0`: `UPLOAD` shows `"0 Slop"` in muted `Accent.Disabled`; tapping triggers gentle toast `"Wait for PCs to make Slop"` | Initial join before `DataStore` loads: skeleton/dimmed `"Loading..."` pill (`<= 2s`); while `Upload` RPC pending: spinner on `UPLOAD` button + debounce lock | Server rejects/network hiccup: button resets, shows top toast `"Upload failed, try again"` (`#FF5A5F`); `Slop` full shows `"FULL!"` pulse on bar | N/A (owner HUD only shown for own plot; visitor sees read-only Trend & Cash) |
| **Top-Down Build Mode** | 3×3 tiles lit; Inventory strip shows owned items; tapping item highlights tiles | Owned Inventory = `0` items: strip displays centered card `"Inventory Empty"` + 1-tap **`Open Shop`** CTA (`#FFD147`) | Placing/Moving/Storing awaiting server confirmation: tile shows brief pulsing ring (`~0.1s` lock) so double-taps cannot duplicate placement | Tapping Red occupied tile while placing item: gentle shake + toast `"Tile occupied — tap Move/Store"` (or tapping occupied tile switches directly to `Move`/`Store` pill) | Attempting to trigger Build Mode or interact with **another player's plot**: disabled entirely; world prompt hidden for non-owners |
| **Shop Modal** | 3 tabs visible; affordable items have bright `Cash` price buttons | Category filter has no items (future/edge): `"More items coming soon!"` placeholder state | Purchase RPC in-flight: clicked buy button shows `"..."` spinner and locks other buy taps until server confirms | Insufficient `Cash`: price badge tinted `#FF5A5F`, tapping shakes button + toast `"Need X more Cash"` (no Robux upsell popup in first 5 min!) | Future locked tiers (post-MVP preview or Floor 2 lock): dimmed card with lock icon + clear requirement badge (e.g., `"Unlocks with Floor 2"`) |
| **In-World Signifiers** | Slot lights + rooftop name/Cash + Street Trend billboard live | Unclaimed plot shows clean `"Open Office Plot"` sign; empty tile shows dim subtle frame when not in Build Mode | Plot claiming on join: brief `"Setting up office..."` tag on rooftop sign until plot assigns | Server fails plot claim fallback: retry auto-triggers once + non-blocking toast | Other players' 3×3 floor grids show no interactive build prompts or `Tap` highlights to visitors |

---

## 6. Interactions & Copy Rules

- **Server Authority & Optimistic Feedback:** Every purchase, tile place/move/store, and `Upload` sends a `RemoteFunction`/`RemoteEvent` validated by the server. Client plays instant subtle press animation (`0.08s`) and waits for server confirmation before committing inventory/currency totals.
- **No Precision Dragging:** All placement, moving, and storing work via **1-tap selection → 1-tap target**.
- **Hotkeys (Desktop Enhancement Only):** `[E]` Upload, `[B]` Build Mode, `[F]` Shop — hint badges are strictly **hidden on `UserInputService.TouchEnabled`** devices without keyboard so mobile UI stays ultra-clean.
- **Copy Consistency:** Always use `Cash`, `Slop`, and `Slot`; never exceed 2 words on buttons (`UPLOAD`, `BUILD`, `SHOP`, `DONE`, `MOVE`, `STORE`, `PLACE NOW`).
