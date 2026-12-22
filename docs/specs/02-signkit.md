# Spec 02: SignKit, the sign renderer and exporter

## Goal
Turn a `SignDesign` into finished vector artwork for a small landscape magnet, faithful to each Japanese railway's real station sign, and
export it for reverse UV printing. Typographic quality is the point: it must look like a real product, not a mock-up.
Done = tests pass, and the contact sheet from `ekimei gallery` shows all 30 templates with no overlap, clipping or holes.

## Files
Create/modify only: `Sources/SignKit/**` except `Model.swift` and `TemplateID.swift` (settled contract, read only),
`Sources/ekimei/main.swift`, `Tests/SignKitTests/**`.
Reference: `docs/research/sign-styles.md` (read all of it: evidence for each operator's look), `reference/fukui-magnet.jpg` (open it: the target
product). `Sources/StationKit` is being written elsewhere; don't touch it and don't import it. To build before it exists use a temporary
manifest copy outside git or `swift build --target SignKit`; for the CLI see below. Don't commit a changed `Package.swift`.

Environment: macOS 26 SDK, Swift 6 mode, Command Line Tools only (no Xcode, no XCTest; use Swift Testing). No dependencies.

## Architecture
```swift
public enum SignElement: Sendable { case fill(CGPath, RGB, evenOdd: Bool); case image(CGImage, CGRect) }   // strokes are converted to filled outlines
public enum SignRegion: String, CaseIterable, Sendable { case name, kana, romaji, number, mark, lineName, locality, left, right }
public struct SignWarning: Hashable, Sendable { public var message: String }
public struct SignArtwork: Sendable {
  public let size: SignSize                 // trimmed, mm
  public let elements: [SignElement]        // mm, origin top-left, y down; may extend past the trim edge
  public let regions: [SignRegion: CGRect]  // mm
  public let warnings: [SignWarning]
  public func draw(in: CGContext, rect: CGRect, bleed: Double = 0, clipCorners: Bool = true)   // ctx in y-down user space
}
public enum SignRenderer { public static func artwork(for: SignDesign) -> SignArtwork }
public enum SignExporter {
  public struct Options: Codable, Hashable, Sendable { format: Format(.png,.pdf,.svg); dpi: Int = 720; mirrored: Bool = true; bleed: Double = 0 }
  public static func data(for: SignDesign, options: Options) throws -> Data
  public static func cutLineSVG(for: SignSize, mirrored: Bool) -> Data
  public static func fileName(for: SignDesign, options: Options) -> String   // fukui_60x40mm_720dpi_MIRRORED.png
  public struct SheetLayout: Codable, Hashable, Sendable { bedWidth = 330.0, bedHeight = 420.0, margin = 10.0, gap = 5.0, columns: Int? = nil }
  public static func sheetPages(designs: [SignDesign], layout: SheetLayout) -> [[(design: SignDesign, frame: CGRect)]]
  public static func sheetData(page:..., layout:, options:) throws -> Data     // page cropped to the bed; each sign mirrored in its own frame
  public static func jigSVG(page:..., layout:, clearance: Double = 0.2) -> Data
}
```
All text becomes glyph outlines through CoreText, in the element list itself. PNG, PDF, SVG and on-screen preview all consume the same elements, so
they can't differ. Glyph paths with overlapping contours must fill non-zero. The renderer is pure and thread-safe.

**PNG**: RGBA 8-bit sRGB, pixel size = round(mm / 25.4 * dpi), pHYs set to the dpi, transparent outside the rounded corners, **fully opaque inside** (white
is opaque #FFFFFF, because the printer software builds its white layer from opaque pixels). With bleed > 0 the canvas grows by bleed on each side, edge
colours extend outward and corners are square (it'll be cut afterwards).
**PDF**: page box = size in points; vector paths. **SVG**: width/height in mm, viewBox in mm, only `<path>`/`<image>`/`<g>`, no `<text>`, 4 decimals.
**Mirrored** = flipped horizontally as a whole. Image marks accept PNG/JPEG/PDF/SVG data via NSImage/CGImage; rasterise vector ones at 1440 dpi.
Bad image data -> treat as `.none` and add a warning.

## Layout engine
Work with width W and height H in mm; below, x is a fraction of W, y and heights a fraction of H; y is the centre of the text's ink, h is the
*ink height*: for kanji/kana the em-box ink of 国 (kana get the same em size), for Latin the cap height. This makes sizes visually predictable across fonts.
Layouts must hold from 1.3:1 to 2:1.

`fit(text, maxWidth)`: natural tracking first; if too wide reduce tracking to 0, then condense horizontally to no less than 72 %, then shrink the size. Real
Japanese signs condense this way. Never clip, never overlap, never ellipsise. Never let the lead name shrink below 45 % of its nominal h: break a long
Latin name at a space or hyphen into two lines instead.

**Name tracking** by number of characters for a full-width lead name, gap between ink boxes in em: 2 -> 0.85, 3 -> 0.42, 4 -> 0.15, 5+ -> 0.03; single character centred.
A leading ASCII run (JR難波) counts as one character. Small spaced lines (kana under kanji) use 0.12 em.
**Fonts**: Japanese `design.fonts.japanese` weight W7 for lead, W6 for the rest; Latin `design.fonts.latin` SemiBold/Bold. Mixed strings use Latin font for ASCII when the
string is Latin only, the Japanese font otherwise. Use proportional kana metrics (`palt`) for lines of kana. Full fallback through CTFont cascade so Korean, Cyrillic,
Thai, accented Latin etc. always have glyphs; missing glyphs add a warning.

**Lead script**: `design.lead` picks which script goes in the big slot; the other two fill the secondary slots in order. An empty field gives up its slot and the remaining
lines re-centre in the space: a custom sign with only `kanji: "San Francisco"` must look designed. When the lead text is Latin set it at ~78 % of the slot's height, tracking 0.
When kanji == kana, or kanji is Latin and equals romaji, print it once.
**Neighbours**: slot script per template. If the wanted script is empty use kana, then kanji, then romaji; never print the same string twice.
Two neighbours on a side: stack them, each at 62 % size, both readable; where the template forks its band (JR East) fork it.
**Terminus**: no name and no arrow on that side; band stays full width unless noted.
**Arrows** drawn only where `arrows` includes the side and it has a neighbour.
**Badge** is drawn only if `showsNumber` and number/symbol isn't empty; without it, the name re-centres. A three-letter `code` adds the JR East black wrapper with the
code above the badge, on the jrEast template only.
**Contrast**: text on band uses `palette.bandText`.

### Primitives
Badges: 7 `BadgeShape`s, drawn at any size, optical centring, condensed bold numerals; 1 to 3 letters must fit. Arrows: `thinArrow` (stem + open 90° head, constant stroke, as on
the magnet), `bandPoint`, `halfBarb`, `slimTriangle`, `dart`, `chevrons`, `slantCut`, `solidArrow`, `tArrow`.
**JR mark** `.jr`: vector monogram traced from the reference photo's proportions: a "J" whose foot curls left and a "R", joined, uniform heavy stroke, squared terminals,
aspect ~1.85:1. Get it recognisably right: render it large and compare it with a crop of the photo. Under it, nothing.
`.text`: one line, heavy Latin, mark colour. In the JR slot; max width 0.24 W.

## Templates (values tuned for 1.5:1; adjust by eye, keep the character)
Colours come only from `palette`: background, text, band, bandText, accent, mark. "white" below means bandText when on a band.

1. **jrWest** (must match the photo closely): mark top-left x 0.068-0.177, y 0.063-0.152. Kanji y 0.355 h 0.255; two characters have centres at x 0.346 and 0.662 (gap 0.85 em).
   Second line y 0.582: kana h 0.075 left-aligned to the kanji's left edge, romaji cap-h 0.066 right-aligned to its right edge when it fits, otherwise centred as a pair with a 0.06 W gap.
   Band y 0.71-1.0, full bleed. In it: thinArrow x 0.060-0.152 and mirrored, y 0.83, head height 0.097; left names start x 0.163, right names end x 0.836; kana y 0.795 h 0.062, romaji y 0.883 cap-h 0.040.
   Without an arrow, names start at x 0.06. Badge if shown: top right.
2. **jrEast**: kanji y 0.235 h 0.25; kana y 0.435 h 0.06. Badge (0.22 H) left of the kanji, the pair centred. Band y 0.52-0.71, x 0.04-0.96, pointed at arrow ends, square otherwise; neighbours in bandText
   **kanji** inside; if accent != band a square of accent colour at the centre, full band height, ratio 1.15:1. Below band y 0.83: own romaji bold centred cap-h 0.075, neighbour romaji at the edges cap-h 0.042. Mark, if any, top-left small.
3. **jrCentral** (lead kana): mark top-left; lead y 0.24 h 0.21; kanji y 0.45 h 0.12 wide tracking; band y 0.56-0.70 full bleed with own romaji white centred cap-h 0.075; bottom: neighbours kana y 0.79, romaji y 0.90 at
   the edges; `(locality)` centred y 0.93 small, only if it fits between them. Badge top right.
4. **jrCentralShinkansen**: kanji y 0.25 h 0.23, kana y 0.45, romaji y 0.565, stacked. Line y 0.655-0.715 full width; halfBarb rising from its top at each arrow end. Neighbours below: kana y 0.80, romaji y 0.90. Mark top-left.
5. **jrHokkaido** (lead kana): lead y 0.20 h 0.19; kanji y 0.41 h 0.10; band x 0.04-0.96 y 0.52-0.665 pointed at live ends, own romaji inside, white circles at x 0.15/0.85 on live sides; neighbours below kana y 0.77, romaji y 0.88. Ring badge right x 0.88 y 0.36. Mark top-left small.
6. **jrShikoku**: kana above y 0.13 h 0.06; kanji y 0.31 h 0.20; romaji y 0.49; band y 0.57-0.83 full bleed, neighbours inside kana + romaji, small triangles at the extreme edges; locality centred in the footer y 0.915. Badge right x 0.88 y 0.33, mark top-left.
7. **jrKyushu** (lead kana, no band): lead y 0.19 h 0.16; ROMAJI CAPS y 0.35; kanji y 0.46 h 0.09; `(locality)` y 0.555; slim solid triangles in band colour y 0.68, x 0.08-0.36 and mirrored, height 0.075; neighbours below kana y 0.80, ROMAJI CAPS y 0.895. Badge top-left, mark top-right. With a dark background (Kyushu Shinkansen) triangles use bandText.
8. **tokyoMetro**: top row ring badge (0.27 H, ring stroke 0.16 of diameter) + kanji h 0.22, centred together y 0.245; kana y 0.445, romaji y 0.55 larger than kana; line-colour strip y 0.64-0.70 full bleed; below: neighbour ring badges (0.13 H) at the outer edge, kanji y 0.80 + romaji y 0.90 beside them, solidArrow in text colour at the extreme edge on arrow sides. Mark small, only if it fits.
9. **toei**: line-colour strip y 0-0.13 with line name in bandText; ring (stroke 0.11) + kanji y 0.34; kana + romaji on one line y 0.555; hairline y 0.66 in band colour; neighbours as in tokyoMetro, larger arrows.
10. **osakaMetro**: kanji y 0.20 h 0.20 with rect badge at its right; kana y 0.385; band y 0.48-0.65 full bleed, own romaji inside, white circles on live sides (x 0.10/0.90); below kana y 0.77, romaji y 0.88, small rect badges. Arrows = double chevrons inside the band next to the circles.
11. **tokyu**: dark panel, white text: kanji y 0.21 h 0.21, romaji y 0.40; band y 0.53-0.67; own badge centred on the band, 0.25 H tall, white outline; neighbour badges 0.15 H on the band; kana y 0.86 centred; neighbours below kanji y 0.80, romaji y 0.90; thinArrow beside.
12. **odakyu**: badge + kanji y 0.24; romaji y 0.43; band y 0.55-0.68, pale square at centre, white arrows inside the ends; below: neighbours kanji y 0.79 + romaji y 0.90, own kana centred y 0.80.
13. **keio**: kanji y 0.24; kana + romaji y 0.45; two stripes band/accent y 0.58-0.665-0.75 with slanted ends; rounded upright markers on them at x 0.13/0.87 (text colour on arrow sides, grey otherwise); neighbours kanji + romaji below. Badge filledCircle.
14. **seibu**: white top to y 0.47, accent line 0.47-0.51, band to 1.0. Kana y 0.10 small above kanji y 0.29 h 0.21, badge left. In the band: romaji centred y 0.61; neighbours kanji y 0.78 + romaji y 0.90, large solidArrows.
15. **tobu** (lead kana): lead y 0.23; kanji + romaji y 0.44; band y 0.57-0.68 with slantCut at arrow ends, accent rule under it y 0.69-0.71, white circle centre; neighbours kana y 0.80 + romaji y 0.90; `(locality)` centred y 0.93 if it fits. Badge left.
16. **keikyu**: dark panel: kana y 0.13, kanji y 0.33 h 0.24, romaji y 0.53; white rule y 0.62-0.665 with accent edge; neighbours kanji y 0.78 + romaji y 0.89; arrows white, beside the names toward the centre. Mark top-left. Ring badge.
17. **keisei**: kana y 0.12, kanji y 0.31, romaji y 0.49; band-colour line y 0.62 (h 0.035) broken at the centre by the own ring badge 0.20 H; neighbours kanji y 0.78, romaji y 0.89, small arrows. Stub line stays on a dead side.
18. **kintetsu**: kanji y 0.22 with rect badge right; kana y 0.42; band y 0.52-0.68 own romaji inside, white thinArrow at arrow ends; neighbours kanji y 0.79 + romaji y 0.90.
19. **hankyu** (lead kana): dark panel with a thin pale inset frame following the corners; lead y 0.22; kanji y 0.41; romaji y 0.54; white rule y 0.645; neighbours kana y 0.77, romaji y 0.88; dart in accent colour with pale outline beside arrow sides. Ring badge right.
20. **hanshin**: panel: kana y 0.12, kanji y 0.30, rule y 0.485 ending in triple chevrons on arrow sides; romaji y 0.585; neighbours kana y 0.78, romaji y 0.89. filledCircle badge (white disc, band text).
21. **keihan**: panel, fine pinstripes (panel colour lightened 8 %) on the upper half; kanji y 0.24, kana y 0.44; white band y 0.56-0.69 cut into arrow segments by panel-colour chevrons, own romaji inside in panel colour; neighbours kanji y 0.80 + romaji y 0.90. split badge.
22. **nankai**: charcoal panel; kanji y 0.24; `kana | romaji` one line, accent bar between, y 0.45; band y 0.57-0.63 with a diagonal gap near arrow ends; badge centred y 0.77; neighbours kanji y 0.76 + romaji y 0.86; white footer y 0.92-1.0 with the mark centred in it.
23. **meitetsu**: mark top-left; kanji y 0.22; kana y 0.41; ROMAJI CAPS y 0.54; tri-colour bar y 0.63-0.71: band / accent (centre fifth) / darker band, every cut and end slanted "/"; neighbours kanji y 0.80 + ROMAJI CAPS y 0.90. Header badge top right.
24. **nishitetsu** (lead kana): lead y 0.23; kanji y 0.42, romaji y 0.53 in the middle; band-colour bars from each edge to x 0.24 / 0.76, y 0.44-0.60, white triangle inside on arrow sides, bar stays on a dead side; neighbours kana y 0.77 + romaji y 0.88. split badge y 0.68.
25. **midBand**: kanji or kana lead y 0.24 h 0.22; the other scripts on one line y 0.45; band y 0.56-0.70 pointed at arrow ends, accent circle or square at centre if accent != band; neighbours kana y 0.80 + romaji y 0.90. Badge left. Mark top-left if there's room.
26. **thinLine**: as midBand but a 0.035 H line at y 0.62, dot at centre, thinArrows beside the neighbours.
27. **topBand**: band y 0-0.17 with the line name or mark in bandText; name block; hairline; neighbours with arrows.
28. **panel**: full band-colour panel, all text bandText, thin rule, arrows. Rounded, friendly, tram-like.
29. **jnr**: cream or white, everything `text`: lead kana y 0.21 h 0.20 wide; kanji y 0.40 h 0.09 very wide; ROMAJI CAPS y 0.51; `(locality)` y 0.61; tArrow rule y 0.705 x 0.06-0.94, arrowheads on arrow sides, centre bar y 0.73-0.93; neighbours kana y 0.80, ROMAJI CAPS y 0.90 centred in their halves.
30. **rural**: jnr layout on aged cream inside a drawn wooden frame (two browns, simple grain lines), Hiragino Mincho-like W6 or the user's font.

`public extension TemplateID { var defaultDesign: SignDesign }` returns a real, correct example per template with a fitting palette (jrWest = Fukui, exactly as on the magnet: 60 x 40 mm r 3,
background #F4F2EA, band #0072BC, mark #0072BC; jrEast = Shinjuku JY17 code SJK between Shin-Okubo and Yoyogi, band #378640, accent #9ACD32; tokyoMetro = Ginza G09; and so on, colours from the research file).
Also `var customExample: SignDesign`: "San Francisco", left "Millbrae", right "Oakland", Latin only, same palette.

## CLI `ekimei` (SignKit only for now; station lookup gets added later, so keep `main.swift` small)
`ekimei gallery <out.png> [--custom] [--terminus] [--long] [--junction] [--aspect 1.5]` contact sheet of all templates, 4 columns, each 600 px wide, labelled. `--long` uses 南阿蘇水の生まれる里白水高原 / "Minamiaso Mizu-no-Umareru-Sato Hakusui-Kogen" with long neighbours; `--junction` two rights.
`ekimei render <template> <out.png|pdf|svg> [--front] [--dpi n] [--bleed mm]`.
If `Package.swift` needs StationKit to resolve, develop with a scratch copy of the manifest and say so.

## Verification
Build once, then run the test groups and gallery renders concurrently, not in sequence:
`swift build --disable-sandbox` / `swift test --disable-sandbox` (add `-Xswiftc -F/Library/Developer/CommandLineTools/Library/Developer/Frameworks` + rpath linker flags if Testing isn't found).
Tests: pixel dimensions and pHYs (60x40 @720 = 1701x1134); opaque inside, transparent at the corner; mirrored == horizontally flipped front (pixel compare); SVG has no `<text>` and has mm units; PDF box size;
for all templates x {default, custom, terminus left, terminus right, long, junction, lead variants, aspect 1.33/1.5/2.0}: no text element's ink leaves the trim area, no two text regions overlap,
nothing NaN; arrows absent on dead sides; sheet paging maths; fileName sanitising. Keep the suite under a minute: render geometry, not pixels, for the matrix.
**Then look at the gallery images yourself** and fix what looks wrong: compare jrWest against `reference/fukui-magnet.jpg`. Leave final galleries in `docs/gallery/{default,custom,terminus,long,junction}.png`.
Report anything you couldn't make look right.

## Out of scope
Database, app UI, printer control.
