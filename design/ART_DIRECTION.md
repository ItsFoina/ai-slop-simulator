# ART_DIRECTION.md — Panduan Gaya Visual AI Slop Simulator

- **Gaya Visual Utama:** **Stylized Low-Poly Modern Tech** — ringan, cerah, rapi, dan kontras tinggi agar nyaman dilihat untuk sesi bermain panjang di PC maupun mobile (hindari nuansa gelap/rumit ala cyberpunk berat).
- **Referensi Visual Resmi:**
  - UI Design Sheet: [ui_reference.jpg](file:///d:/roblox/design/references/ui_reference.jpg)
  - 3D Asset Prop Sheet: [3d_props_reference.jpg](file:///d:/roblox/design/references/3d_props_reference.jpg)
  - 105 Concept Sheets (T1–T15, `sheet_01_vga.jpg`..`sheet_07_servers.jpg`): [design/references/concept_sheets/](file:///d:/roblox/design/references/concept_sheets)

## 1. Bahasa Bentuk, Material & Pencahayaan
- **Bahasa Bentuk (Shape Language):** Sudut *chamfered* (potongan miring tajam 45°), tepian bevel tegas, dan siluet *chunky* proporsional agar terbaca jelas dari kamera jauh maupun layar kecil.
- **Material & Pencahayaan:** Kombinasi matte logam/plastik bersih (`SmoothPlastic`/matte PBR) + elemen emissive/`Neon` RGB + efek holografis transparan + pencahayaan studio terang & jernih untuk menonjolkan detail komponen.

## 2. Palet Warna Hex, Rarity & Tier
- **Dasar & Identitas:** Dark navy-slate `#0B111E`–`#121A2D` / `#141923`–`#273145`, Cyan Elektrik `#38E8FF`, Emas Metalik `#FFD147`, Surface Border `#2B364C` ([DESIGN.md](file:///d:/roblox/design/DESIGN.md)).
- **Semantic & Rarity (Konsisten UI & Cahaya 3D):**
  - `Common` `#94A3B8` · `Rare` `#38BDF8` · `Epic` `#A855F7` · `Legendary` `#FACC15` · `Mythic` `#F97316`/`#EF4444` · `Divine/Celestial` gradasi pelangi holografis RGB (`#38E8FF` ↔ `#FF4FD8` ↔ `#39FF88`).
  - Baseline Tier 1–3 (`PCPartData.luau`): T1 `#94A3B8`/`#273145` (`#38E8FF`), T2 `#38E8FF`/`#1E293B` (`#0EA5E9`), T3 `#A855F7`/`#1E1433` (`#EC4899`).

## 3. Standar Skala Stud, Kategori PC & Budget Polycount
- **Skala Blender → Roblox:** `1 Blender unit = 1 Roblox stud` (`Scale = Studs`), pivot dasar tengah (`Z=0` / `Y=0`), wajib *Apply All Transforms* (`Ctrl+A`).
- **6 Kategori Part PC ([PCVisualBuilder.luau](file:///d:/roblox/src/shared/PCVisualBuilder.luau)):**
  - `Case`: `2.56 × 2.15 × 1.20` stud · `Motherboard`: `1.70 × 1.30 × 0.08` stud
  - `CPU`: `0.38 × 0.38 × 0.22–0.40` stud · `VGA`: `1.05–1.64 × 0.24 × 0.48` stud
  - `RAM`: `0.05 × 0.48 × 0.20` stud / stick · `PSU`: `0.84 × 0.48 × 0.88` stud
- **Budget Polycount:** Maks **`< 2.000 tris`** per prop (target `400–1.200 tris` untuk part PC kecil, tanpa modifier berat tak ter-apply agar ringan di mobile & iGPU).

## 4. Standar UI (`ScreenGui` & Aset 2D)
- **Tipografi:** `GothamBlack` / `GothamBold` (judul & angka HUD), `GothamMedium` (label/deskripsi) + wajib `TextScaled = true` & `UITextSizeConstraint`.
- **Komponen & Frame:** Panel sudut chamfered 45° / `UICorner` `8–16px`, `UIStroke` `1.2–2px` cyan/gold/rarity.
- **Ikon & 9-Slice:** Simpan di `assets/ui/` (PNG transparan `256×256px` untuk ikon hardware/status, panel frame 9-slice dengan `ScaleType = Slice` & `SliceCenter` simetris).
- **Preview 3D:** Gunakan `ViewportFrame` atau kamera Showroom ([ShopShowcaseCamera.luau](file:///d:/roblox/src/client/Client/ShopShowcaseCamera.luau)) memakai model low-poly `< 2.000 tris` + pencahayaan studio cerah.
