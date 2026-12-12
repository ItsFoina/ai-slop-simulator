# Global UI Design System — AI Slop Simulator

**Scope:** Global visual tokens, typography, spacing, safe-area rules, component patterns, and copy rules for all Studio `ScreenGui` and `SurfaceGui`/`BillboardGui` interfaces in **AI Slop Simulator**.
**Target Platforms:** Mobile-first (Phone Portrait & Landscape), scaling cleanly to Tablet and Desktop.

---

## 1. Visual Identity & Color Palette

**Aesthetic Direction:** Sleek dark-slate startup tech dashboard surfaces paired with high-contrast playful neon accents representing satirical "AI Slop" culture.

### Surface & Border Tokens

| Token | Hex | Usage |
| :--- | :--- | :--- |
| `Surface.Primary` | `#141923` | Main HUD bars, modal sheet backgrounds (90–95% opacity) |
| `Surface.Card` | `#1E2636` | Shop cards, inventory items, secondary pills |
| `Surface.Elevated` | `#273145` | Active tab headers, hovered cards, floating action pills |
| `Surface.Scrim` | `#090C12` | Modal backdrop scrim (`BackgroundTransparency = 0.45`) |
| `Border.Default` | `#2B364C` | Standard `UIStroke` (`2px`) on panels and cards |
| `Border.Subtle` | `#394763` | Divider lines and inactive tabs |

### Semantic & Accent Tokens

| Token | Hex | Usage |
| :--- | :--- | :--- |
| `Accent.Slop` | `#39FF88` | Slop Acid Green — `Slop` counters, Storage progress fill, `+Slop` world popups |
| `Accent.Cash` | `#FFD147` | Cash Gold — `Cash` counter, `UPLOAD` button primary fill/glow, `+Cash` payouts |
| `Accent.Info` | `#38E8FF` | Cyan Info — `BUILD` action highlight, empty placement tile outline |
| `Accent.Trend` | `#FF4FD8` | Global Trend Hype Pink — Trend pill badge, multiplier callouts (`x2.5!`), billboard frame |
| `Accent.Synergy` | `#22C55E` | Synergy Match Green — Valid tile with neighbor bonus highlight & synergy link beam |
| `Accent.Error` | `#FF5A5F` | Error / Full Coral — Occupied tile indicator, Storage `100% FULL` warning, insufficient funds |
| `Accent.Disabled` | `#475569` | Disabled button fill (`TextColor` dimmed to `#94A3B8`) |

### Text & Contrast Tokens (WCAG AA >= 4.5:1)

| Token | Hex | Usage |
| :--- | :--- | :--- |
| `Text.Primary` | `#FFFFFF` | Primary values, headings, active labels on dark surfaces |
| `Text.Secondary` | `#A9B4C7` | Subtitles, stat descriptions, countdown timers |
| `Text.OnBright` | `#0F172A` | Dark ink text placed on bright fills (`Accent.Cash`, `Accent.Slop`, `Accent.Info`) |

---

## 2. Typography & Number Formatting

- **Primary Display & Numeric Font:** `Enum.Font.GothamBold` / `BuilderSansBold` — used for `Cash`, `Slop`, multipliers, prices, and primary CTA buttons.
- **Secondary Label Font:** `Enum.Font.BuilderSansMedium` (or `GothamMedium`) — used for tab names, card stats, and toast messages.
- **Responsive Text Scaling:**
  - Always set `TextScaled = true` paired with a `UITextSizeConstraint`.
  - **Body / Button Labels:** `MinTextSize = 12`, `MaxTextSize = 28`.
  - **HUD Counters & Hero Numbers:** `MinTextSize = 18`, `MaxTextSize = 42`.
  - **Micro Badges (counts/tags):** `MinTextSize = 11`, `MaxTextSize = 20`.
- **Number Formatting Rules:**
  - Use compact abbreviations above `999`: `1.25K`, `4.5M`, `12.8B`, `3.1T` (rounded consistently to max 2 decimals without trailing zeroes, e.g., `1.5K`).
  - Rates always include `/s` suffix (e.g., `+12.5/s`).
  - Currency values pair an icon with the numeric value rather than long labels.

---

## 3. Spacing, Radius & Scaling Tokens

- **Base Grid Unit:** `8px`.
- **Container / Card Padding:** `12px` (`UIPadding` on all sides for cards and sheets; `16px` inside modals).
- **Gap Between Interactive Elements:** Minimum `10px` (`UIListLayout` / `UIGridLayout` Padding) to prevent accidental mis-taps on mobile.
- **Corner Radius (`UICorner`):**
  - Cards & Modals: `UDim.new(0, 12)`
  - Primary Buttons & Pills: `UDim.new(0, 10)`
  - Progress Bars & Badges: `UDim.new(0, 8)` (or full pill `0.5, 0`)
- **Borders (`UIStroke`):** `Thickness = 2` (`ApplyStrokeMode = Border`), `Thickness = 3` only on primary highlighted CTA (`UPLOAD`, `DONE`, selected Inventory card).
- **Constraints:** Use `UIAspectRatioConstraint` on square icon frames and item cards, and `UISizeConstraint` on modals (`MaxSize = Vector2.new(760, 560)` on desktop/tablet) so UI never stretches awkwardly on ultrawide monitors.

---

## 4. Mobile Safe-Area & Thumb-Zone Rules

1. **Respect Roblox Core GUI Insets:**
   - All HUD and modal `ScreenGui` instances MUST set `IgnoreGuiInset = false` (or explicitly use `ScreenInsets.CoreUISafeInsets`) so elements never collide with the Roblox menu icon, chat icon, leaderboard toggle, or mobile notches.
   - Maintain a minimum **`12px` outer breathing margin** inside safe bounds.
2. **Reserve Bottom-Left Virtual Thumbstick Zone:**
   - The bottom-left quadrant (`0%–35%` width, bottom `40%` height) is strictly reserved for Roblox's touch thumbstick while walking. **Zero interactive HUD buttons** may sit in this quadrant.
3. **Primary Right-Edge Thumb Zone:**
   - High-frequency actions (`UPLOAD`, `BUILD`, `SHOP`) live on the **bottom-right / right-center edge** within comfortable one-handed thumb reach.
   - **Touch Target Minimums:** Standard interactive buttons >= **`48×48` px**; primary `UPLOAD` CTA >= **`64×64` px** (recommended `140×64` px pill on mobile).
4. **Top Strip Discipline:**
   - Top center / top-right (avoiding Roblox top-left core buttons) hosts compact read-only status (`Cash`, `Slop / Max`, `Global Trend` pill) with height capped at `<= 12%` of viewport height so the 3D office and street remain visible.

---

## 5. Component Patterns & Interactive States

### Standard Button States
Every clickable button implements consistent visual feedback:
- **Default:** Base token fill + crisp `2px` `UIStroke`.
- **Hover (Desktop/Pointer):** Brightness `+8%` or subtle border highlight (`Accent.Info`).
- **Pressed:** Scale down smoothly to `0.94` (`TweenInfo 0.08s`) + subtle click SFX.
- **Disabled:** `Accent.Disabled` fill (`#475569`), muted text (`#94A3B8`), non-interactive look (still gives gentle shake or info toast if tapped with reason, e.g., `"Need 150 Cash"`).
- **Loading / Pending Server:** Spinner / pulsing opacity + input locked for that action until server acknowledges (prevents double-purchase or double-upload).

### Modal & Sheet Pattern
- Dimmed scrim (`Surface.Scrim`, `0.45` transparency) — tapping scrim closes the modal.
- Sheet pops/slides in (`0.18s` Quad Out).
- Header with title on the left and a **`>= 48×48` px Close (`X`) button** in the top-right corner.

### Non-Blocking Toast Notifications
- Anchored **top-center** just below the status strip.
- Auto-dismisses after **`2.5s`**, max 2 stacked toasts at once, never steals taps from the gameplay area.

### Zero-Interrupt Onboarding Rule
- **No blocking popups, monetization prompts, or multi-page tutorials** are allowed during the first **5 minutes** of a new session. Guidance relies on in-world glowing markers and a single non-blocking 1-line objective pill.

---

## 6. Copy & Localization Rules

- **Default In-Game Copy Language:** **English** (short global Roblox vocabulary: `Cash`, `Slop`, `Upload`, `Build`, `Shop`, `Move`, `Store`, `Done`) for maximum international discovery, structured cleanly via a central copy/config table so Indonesian or additional languages can be added easily later via `roblox-localization-accessibility`.
- **Brevity:** Button labels = **1–2 words max**; stat pills = **icon + short metric** (`+5 Slop/s`, `Adj. +50% Speed`); error messages = **<= 6 words** (`Need 250 Cash`, `Storage is empty`).
- **Canonical Terms Only:** Always use **`Cash`**, **`Slop`**, and **`Slot`** — never mix with *Coins*, *Money*, *Data*, or *Tokens*.
