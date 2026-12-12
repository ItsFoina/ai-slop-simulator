# Slice 03 — 3-Tab Shop & Inventory Purchase Loop

**Status:** ready-to-build
**Category:** enhancement
**Type:** AFK
**Parent PRD:** [PRD.md](file:///d:/roblox/roadmap/ai-slop-simulator/PRD.md)

## What to build

Enable players to browse the complete MVP v0.1 catalog (`PCs`, `Parts`, `Workers`) and spend earned `Cash` to add items into their persistent Inventory:
- Populate shared `ItemCatalog` with all 9 MVP items and exact PRD prices/stats:
  - **PCs:** `Potato PC` (`100 Cash`, `+5 Slop/s`), `Gamer Rig` (`450 Cash`, `+20 Slop/s`), `AI Server Rack` (`1,800 Cash`, `+75 Slop/s`)
  - **Parts:** `Cooling Fan` (`250 Cash`, `Adj. +50% Speed`), `SSD Storage` (`350 Cash`, `+150 Max Slop`), `Liquid Cooler` (`1,200 Cash`, `Adj. +100% Speed`)
  - **Workers:** `Intern` (`300 Cash`, `Adj. x1.5`), `Prompt Engineer` (`1,100 Cash`, `Adj. x2.2`), `AI Architect` (`3,500 Cash`, `Adj. x3.0`)
- Tapping the right-edge **`SHOP`** button opens the responsive **Shop Modal** (`2` columns on Mobile Portrait, `3` columns on Landscape/Tablet/Desktop) with 3 equal tabs (`PCs`, `Parts`, `Workers`), live `Cash` badge, and a `>= 48×48` px Close (`X`) button.
- Tapping a buy CTA sends `RequestBuyItem(itemId)` to the server:
  - Server validates `itemId` exists in `ItemCatalog`, checks `Cash >= Price` under a per-player lock, deducts `Cash`, increments `Inventory[itemId]` by `1`, and replicates updated totals.
  - On insufficient `Cash`, client shakes the button and displays a non-blocking toast (`"Need X more Cash"`).
  - While purchase RPC is pending, button shows `"..."` loading state and locks duplicate taps.
- After successful purchase, the **`BUILD`** HUD button updates its unplaced Inventory count badge dot, and the Shop card temporarily flips to **`Place Now`** (showing a helpful toast `"Item added to Inventory! Open Build next"` until Slice 04 connects Build Mode).

## Layers touched

- Client: `ShopController` (3-tab modal, responsive grid, buy loading/error shake states, `Place Now` feedback), `HUDController` (`SHOP` toggle button & `BUILD` unplaced-count badge dot).
- Server (authoritative): `EconomyService` (`RequestBuyItem` validation, atomic `Cash` deduction & `Inventory` increment, anti-spam lock).
- Remotes: `RequestBuyItem` (`RemoteFunction` or `RemoteEvent` + ack), `StateSync` (includes `Inventory` counts). Shared `ReplicatedStorage.ItemCatalog`.
- Data / persistence: `Inventory` changes persisted automatically through `DataService` (Slice 02).
- UI: Shop Modal + `SHOP` / `BUILD` buttons in Play HUD following `design/DESIGN.md` and `mvp-core-ui/design.md`.

## Playtest check (acceptance)

- [ ] In a Studio playtest, tapping **`SHOP`** opens the modal with all 3 tabs (`PCs`, `Parts`, `Workers`) and all 9 MVP items with accurate prices and concise stat pills.
- [ ] Tapping an item when `Cash` is insufficient shakes the button, shows `"Need X more Cash"`, and leaves `Cash` and `Inventory` unchanged.
- [ ] Buying an affordable item (e.g., `Cooling Fan` at `250 Cash`) deducts exact `Cash`, increments `Inventory["cooling_fan"]` by `1`, updates the `BUILD` badge count, and flips the card briefly to **`Place Now`**.
- [ ] Rejoining after purchase preserves both the reduced `Cash` and the owned `Inventory` item count; tampered client purchase requests with invalid `itemId` or negative qty are rejected by server.
- [ ] No new console errors.
- [ ] Mobile: Shop Modal uses 2 columns in Portrait and 3 in Landscape, close `X` and buy buttons are `>= 48×48` px, and zero controls overlap the bottom-left thumbstick.

## UI design artifact

- Approved UI system: [DESIGN.md](file:///d:/roblox/design/DESIGN.md)
- Approved feature brief (`Status: approved`): [design.md](file:///d:/roblox/design/features/mvp-core-ui/design.md)

## Blocked by

- [01-starter-office-slot1-upload.md](file:///d:/roblox/roadmap/ai-slop-simulator/slices/01-starter-office-slot1-upload.md)
- [02-datastore-persistence.md](file:///d:/roblox/roadmap/ai-slop-simulator/slices/02-datastore-persistence.md)

## Build Brief

**Category:** enhancement
**Summary:** Populate all 9 MVP items in `ItemCatalog`, build the mobile-responsive 3-tab Shop Modal (`PCs`, `Parts`, `Workers`) with `SHOP` and `BUILD` HUD controls + inventory count badge, and validate purchases authoritatively on the server into persistent `Inventory`.

**Current behavior:** Only `potato_pc` exists in `ItemCatalog`; there is no Shop UI, no `SHOP`/`BUILD` HUD buttons, and no server purchase handler.

**Desired behavior:**
- `ItemCatalog` exposes all 9 MVP items (`PCs`, `Parts`, `Workers`) with exact PRD prices and stats.
- Play HUD adds right-thumb `SHOP` and `BUILD` buttons cleanly above `UPLOAD` (bottom-left thumbstick clear), with an unplaced Inventory count badge dot on `BUILD`.
- Tapping `SHOP` opens the responsive Shop Modal (`2` cols mobile portrait, `3` cols landscape/tablet/desktop) with 3 equal tabs, live `Cash` header badge, `>= 48×48` px Close `X`, and `>= 48px` tall buy buttons showing loading (`"..."`), insufficient-Cash shake + `"Need X more Cash"` toast, and post-purchase `Place Now` feedback.
- Server `HandleBuyItem` enforces a `0.25s` cooldown + per-player lock, rejects extra arguments/malformed IDs/unknown items, checks `Cash >= Price`, deducts `Cash`, increments `Inventory[itemId]` by `1`, marks DataStore dirty, updates `leaderstats`, and replicates state.

**Layers & authority:**
- Client: `ShopController` (3-tab modal, responsive grid, buy states, `Place Now` toast hook), `HUDController` (`SHOP`/`BUILD` buttons + `InventoryBadge`), `ClientMain` (RPC + `[F]`/`[B]` desktop-only shortcuts).
- Server (authoritative): `EconomyService.HandleBuyItem` owns catalog price lookup, payload validation (rejects `extraArg ~= nil`, invalid types, negative/tampered inputs), balance verification, and atomic `Cash`/`Inventory` mutation.
- Remotes: `RequestBuyItem` (`RemoteFunction`) and `StateSync` (`RemoteEvent`); rate-limited at `0.25s` per player.
- Data: `Inventory` changes mark `DataService` dirty and persist across rejoin/shutdown via `PlayerProfile_v1`.

**UI design artifact:** [DESIGN.md](file:///d:/roblox/design/DESIGN.md) · [design.md](file:///d:/roblox/design/features/mvp-core-ui/design.md) (`Status: approved`)

**Playtest acceptance:**
- [ ] Opening Shop shows 3 tabs (`PCs`, `Parts`, `Workers`) and all 9 MVP items with exact PRD prices and stats.
- [ ] Tampered `RequestBuyItem` calls (unknown item, negative extra quantity, insufficient Cash) are rejected with zero mutation.
- [ ] Buying an affordable item deducts exact `Cash`, increments `Inventory`, updates the `BUILD` badge, flips card briefly to `Place Now`, and survives cloud DataStore rejoin.
- [ ] No new console script errors; mobile layout fits `2` cols Portrait / `3` cols Landscape cleanly.

**Out of scope:**
- Top-Down Build Mode `Place` / `Move` / `Store` on `GridSlots` (Slice 04)
- 4-way neighbor synergy math & `SSD Storage` cap expansion (Slice 05)


## Notes

- **2026-12-12 (Build, Security & Live Rejoin QA):** Built Slice 03 in `slop simulator` (`placeId: 79726775281619`, saved **version 7** via `TeamCreate`).
  - **Catalog & Shop UI:** Populated all 9 MVP items across `PCs` (3), `Parts` (3), and `Workers` (3) in `ItemCatalog`; built responsive `AISlopShopModal` (`CloseButton = 48×48` px, `BuyButton = 48px` tall, 3-col desktop/landscape & 2-col mobile portrait layout) and added `SHOP` / `BUILD` (`76×56` px) + `InventoryBadge` to `AISlopHUD`.
  - **Security & Purchase Validation:** Tampered `RequestBuyItem("super_hack_pc")` → rejected (`UNKNOWN_ITEM`); tampered `RequestBuyItem("potato_pc", -5)` → rejected (`INVALID_PAYLOAD`); unaffordable `RequestBuyItem("ai_architect")` → rejected (`INSUFFICIENT_CASH`, `"Need 3.28K more Cash"`). Genuine purchase of `potato_pc` (`100 Cash` from `220 Cash`) left `120 Cash`, set `Inventory["potato_pc"] = 1`, and showed `InventoryBadge = "1"`.
  - **Cloud DataStore Rejoin:** Second playtest session restored `Cash = 120`, `Inventory["potato_pc"] = 1`, `InventoryBadge = "1"`, and `Owned: 1` inside the Shop with `0` console script/DataStore errors.
