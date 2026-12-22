# Printer research: xTool O1 Omni + reverse-printed acrylic station magnets

Researched 2026-12-21. Labels: **[Doc]** xTool or JR primary source · **[3P]** third-party source · **[Inferred]** our reasoning or measurement · **[Not found]**.
Nothing here was tested on a printer or in xTool Studio. Most web pages were read through an extraction tool, so check exact wording before quoting.

## 0. Export recommendation

| Setting | Default | Basis |
|---|---|---|
| Format | PNG, 8-bit RGBA, sRGB. Opaque inside the sign shape, alpha 0 outside. Optional PDF/SVG with **all text outlined** | PNG import and SVG text loss [Doc]; sRGB [Inferred] |
| Resolution | 720 dpi at final size (60 x 40 mm = 1701 x 1134 px); offer 1440. Write pHYs | Printer max is 720 x 1440 [Doc]; choice of 720 [Inferred] |
| Physical size | Show W x H in mm at export; user confirms W/H in Studio | pHYs handling [Not found] |
| Mirror | App mirrors by default, `_MIRRORED` in filename. User leaves Studio mirror/reflect **off** | Mirroring needed [Doc]; doing it in the app [Inferred] |
| Ink mode | **Color + White**, never White + Color; 1 colour + 2 white layers, no varnish | [3P] |
| White layer | No separate file. Paint sign whites as **opaque #FFFFFF**, never transparent | [Inferred] from Studio generating white from the image |
| White choke | Set in Studio, not baked in. Start 0-0.1 mm | [3P] + [Inferred] |
| Bleed | Pre-cut blanks: 0 by default, optional 0.5 mm. Print-then-laser-cut: 2 mm | [Inferred] |
| Default blank | 60 x 40 x 5 mm, corner radius 3 mm | size [Doc], thickness [3P], radius [Inferred] |

## 1. Machine

- **[Doc]** The name is **xTool O1 Omni Printer**; "Omni O1" is the same product with the words swapped. Editions: Single UV, Dual UV, UV & DT (fabric). https://support.xtool.com/article/3701
- **[3P]** It is a UV printer, **not a laser**. It pairs with separate xTool lasers. https://www.swingdesign.com/pages/xtool-o1-omni-uv-printer-frequently-asked-questions
- **[Doc]** Print area: 330 x 420 mm standard baseplate, 330 x 122 mm mini, 300 x 390 mm garment tray. Max 720 x 1440 dpi. https://support.xtool.com/article/3084
- **[3P]** Standard mode is 720 x 540 dpi (Swing Design FAQ above).
- **[Doc]** Max object height 150 mm. https://support.xtool.com/article/4340 The often-quoted 7 mm is raised-ink height, not object height.
- **[Doc]** Inks (V = varnish). Single UV: CMYK+W+V. Dual UV: adds rigid white, flexible white, fluorescent red and yellow. UV & DT: CMYK+W+V plus fabric CMYK+WW. https://support.xtool.com/article/3701
- **[3P]** Positioning accuracy +/-0.2 mm. https://www.matterhackers.com/store/l/xtool-o1-omni-3d-printer/sk/MGMEWMU2
- **[3P]** Launched July 2026 and on sale; US $2,499 / $3,299 / $3,499 on 2026-12-21. https://homeuvprinter.com/printers/xtool-o1-omni Swing Design still lists it as preorder with no firm date. xTool's own product page returned HTTP 429, so its current shipping text is unconfirmed.
- **Unknown:** which edition the user owns. It affects the white ink type choice.

## 2. Software

- **[Doc]** xTool software only; third-party RIPs unsupported. https://support.xtool.com/article/3701
- **[Doc]** xTool Studio runs on macOS 11 or later. https://support.xtool.com/article/671
- **[Doc]** Imports XCS/XS, PSD, PDF, AI, DXF, SVG, PNG, JPG, BMP, WEBP, TIFF, GIF, HEIC. https://support.xtool.com/article/2805 Older pages (articles 544, 2409) give shorter lists.
- **[Doc]** **Live SVG text is not displayed.** Convert it to paths. https://support.xtool.com/article/2805
- **[Doc]** SVG size depends on Studio's "SVG import DPI" setting; a mismatch changes the size. https://support.xtool.com/article/2520 The default value is not stated.
- **[Doc]** Oversized images can be auto-scaled; choose "Keep its size". https://support.xtool.com/article/3407
- **[Not found]** Whether PNG pHYs sets physical size; how embedded SVG fonts are handled; how PSD/PDF layers or spot colours map to white ink on the O1. Spot-channel notes in the release log are for the Apparel Printer. https://support.xtool.com/article/1773

## 3. White ink and mirroring

- **[Doc]** Studio generates the white underbase; semi-transparent pixels, feathered edges and thin white outlines get included. Panel has "White ink choke (mm)" and "White ink type". https://support.xtool.com/article/3925
- **[Doc]** From V1.11, white output follows image opacity and choke applies only to fully opaque areas. White density is adjustable. https://support.xtool.com/article/4156
- **[3P]** Ink mode is set per object. White + Color prints white first; **Color + White** reverses it, for printing the back of clear acrylic viewed from the front. https://www.silhouetteschoolblog.com/2026/11/how-to-print-different-uv-ink-modes-in.html
- **[3P]** Clear acrylic reverse print recipe: mirror, Color+White, 1 CMYK + 2 white, no varnish. https://uvsettings.com/setting/161/ and, with text, https://uvsettings.com/setting/163/
- **[Doc]** xTool's crystal-block lesson prints on the back, viewed from the front, and says to mirror the whole design including text, in Studio. It uses Color only, so it does **not** document colour-then-white. https://support.xtool.com/article/4009
- **[Doc]** Mirror controls exist in two places, so double mirroring is a real risk: a Mirror print parameter in UV flatbed mode (seen in the Android app tutorial, https://support.xtool.com/article/4245) and Reflect horizontally/vertically on desktop (https://support.xtool.com/article/2409). Whether desktop also has the print parameter was not confirmed.
- **[Not found]** An official xTool guide for colour-then-white on acrylic. xTool's acrylic texture guide uses White+Color, the wrong order here. https://support.xtool.com/article/3738
- **Check:** on the Studio canvas, text must read **backwards**.

## 4. Practice

**Choke**
- **[3P]** 0.1-0.25 mm for digital/UV. https://www.digitalpolo.com/spot-uv-foil-white-ink-file-setup/ Japanese acrylic printers: 0.08 mm https://www.acrylking.com/blogs/shirohan_guide and 0.15 mm https://acrylic.lestas.jp/guides/data_guide
- **[3P]** O1 test of small white-only text on black acrylic: 0 mm clean at 6-20 pt, 0.1 mm thinned the smallest, 0.2 mm failed below about 14 pt. https://uvsettings.com/setting/246/
- **[Inferred]** A sign is one opaque panel, so choke acts only at its outer edge. That is why 0-0.1 mm is safe for its text.
- **Conflict:** uvsettings 163 says the default choke pulls white inward; uvsettings 246 shows 0. xTool states no default.

**Minimum sizes**
- **[3P]** 6 pt text, 0.2 mm lines and gaps for white ink (digitalpolo above); 0.5-1 pt strokes for UV. https://www.fasteditor.com/blog/minimum-line-thickness-font-size-print
- **[Inferred]** Warn below 6 pt or 0.25 mm strokes. Smallest Latin on the JR magnet is about 1.6 mm cap height, roughly 6.5 pt (measured from the press image), so close to the limit.

**Bleed**
- **[Not found]** Any xTool bleed figure for blanks. With +/-0.2 mm positioning, zero bleed may leave a clear sliver, and bleed may put ink on edges or the mat. Test both.

**Adhesion**
- **[Doc]** Alcohol wipe, acrylic primer 1-2 mm past the design, dry, print, rest 30 min or more. https://support.xtool.com/article/3704 Acrylic primer is the listed consumable. https://support.xtool.com/article/3666
- **[3P] Conflict:** alcohol can crack laser-cut acrylic. https://coldesi.com/uv-printers/how-to-improve-uv-printer-ink-adhesion/ uvsettings recommends cast and warns of crazing on extruded edges. https://uvsettings.com/setting/1134/
- **[Inferred]** Use cast; keep alcohol off cut edges; test primer for visible haze, since it sits in the viewing path.

**Multi-up**
- **[Doc]** BatchFlow Jig: Scan > Smart mask > place one design > Batch fill. https://support.xtool.com/article/3608 So a single-sign PNG is enough; a tiled sheet is optional.
- **[Inferred]** Clear blanks may scan poorly; xTool's height sensor needs a reflection (article 4340).

**Laser cutting**
- **[Doc]** The O1 cannot cut. Print-then-cut uses P3, P2S, P2, M2, S1 or M1 Ultra with three printed registration circles. https://support.xtool.com/article/3725 Mirrored/back-printed handling is not covered there.

## 5. Magnet sizes

| Product | Size (mm) | Source |
|---|---|---|
| JR West Trainbox Hokuriku Shinkansen magnet (Echizen-Takefu) | about 60 x 40 | [Doc] https://www.westjr.co.jp/press/article/items/2303002_00_press_trainbox.pdf |
| Hokuriku-area magnet, Kanazawa | about 60 x 40 x **5** | [3P] shop listing https://suzuranstore.thebase.in/items/71348594 |
| IR Ishikawa Railway | 70 x 50 x 3, acrylic, magnet sheet | [3P] https://www.tetuhiro.com/view/item/000000000516?category_page_id=company_26 |
| Osaka Metro Yumeshima | 60 x 40, acrylic | search excerpt only https://osakametro-shop.myshopify.com/products/cyume_ekimei_acrylicmag |
| JR sign magnet (Yellow, 2021) | 78 x 38, acrylic | search excerpt only https://prtimes.jp/main/html/rd/p/000000257.000056550.html |

- **[Inferred]** Corner radius about 3 mm, measured from the JR West press illustration (42 px at 14 px/mm). No source states a radius.
- **[Inferred]** Same illustration: art runs to the edge with no clear border; blue band about 10.4 mm high; main name about 10.4 mm high.
- The JR pages found do not state material or thickness for the Hokuriku magnet. Measure the user's own piece before fixing the preset.

## 6. First test

1. Import the 60 x 40 mm PNG; confirm Studio shows 60 x 40 mm. This settles the pHYs question.
2. Confirm text reads backwards, then print Color + White on scrap.
3. Compare choke 0 / 0.1 mm, bleed 0 / 0.5 mm, and 1 / 2 / 3 white layers with the magnet behind.
