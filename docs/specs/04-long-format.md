# Spec 04: long overhead format

## Goal
Every template works in two formats. **Magnet** (default): 60 x 40 mm, 1.5:1, like the Fukui photo. **Long sign**: the wide sign that hangs
over a real platform, usually about 3 to 4 times as wide as it is tall.

## SignKit
- No change to `SignDesign`: the format follows from the size. `size.width / size.height >= 2.2` uses the long layout, below that the magnet layout.
- New file `Sources/SignKit/Format.swift`:
```swift
public enum SignFormat: String, Codable, CaseIterable, Sendable { case magnet, long }
public extension SignSize {
  var format: SignFormat { get }
  static let magnet = SignSize(width: 60, height: 40, cornerRadius: 0)
  /// Long sign for a template: width 120 mm by default, height from the operator's real proportions, square corners.
  static func long(for: TemplateID, width: Double = 120) -> SignSize      // height rounded to 0.5 mm
}
public extension TemplateID { var longAspect: Double { get } }
```
- `longAspect`: jrWest 3.6, jrEast 3.5, jrCentral 2.7, jrCentralShinkansen 3.5, jrHokkaido 3.3, jrShikoku 3.0, jrKyushu 3.0, tokyoMetro 4.0, toei 4.0,
  osakaMetro 3.2, tokyu 3.7, odakyu 3.2, keio 4.3, seibu 3.2, tobu 3.0, keikyu 3.5, keisei 4.3, kintetsu 2.9, hankyu 2.6, hanshin 3.0, keihan 2.6,
  nankai 2.6, meitetsu 2.6, nishitetsu 3.0, generic layouts 3.2, jnr 2.6, rural 2.6.
- The long layouts are the *real* signs: `docs/research/sign-styles.md` gives positions as fractions of real signs, which are mostly this shape. Use those
  fractions directly instead of the 1.5:1 adaptations in spec 02. E.g. long jrWest: mark just left of the kanji, kana and romaji as a centred pair on one line,
  band y 0.75-1.0. Long tokyoMetro: ring, kanji, then kana over romaji in one centred row, neighbours at the outer edges with arrows.
- They must not be a stretched magnet: use the width, keep the name centred, put badges beside the name, keep margins sensible (outer margin ~0.05 W).
- Long layouts hold from 2.2:1 to 4.5:1. The same rules apply: fit, no overlap, terminus, two neighbours, Latin-only custom text, lead script, arrows.
- `ekimei gallery --long-sign` renders all templates at `SignSize.long(for:)`, 2 columns. (`--long` still means long names.)
- Tests: extend the matrix to both formats, plus 2.2, 3.5 and 4.5. Keep the suite under a minute.
- Galleries: also leave `docs/gallery/long-sign.png`, `long-sign-custom.png`, `long-sign-terminus.png`.

## App
- A segmented control "Magnet | Long sign" beside the size label under the canvas, and the same choice at the top of the inspector's Size section.
  Default is Magnet; remember the last choice. Switching sets the size (`SignSize.magnet` or `.long(for: template)`) and keeps every other edit.
- Size presets per format. Magnet: 60 x 40, 70 x 47, 80 x 53, 90 x 60. Long sign: 100, 120, 150, 200 mm wide, height from the template. Custom for both.
- Changing template in Long sign keeps the width and takes the new template's height, unless the size is custom.
- The print sheet mixes formats: pack rows by height, biggest first; signs may be rotated 90 degrees only if they don't fit otherwise (bed 330 x 420 mm).
- Snapshot mode adds: long sign jrWest, long sign Shinjuku Yamanote.

## Custom size and aspect ratio (added on request)
**SignKit**: layouts must stay correct at any ratio from 1:1 to 6:1 (magnet layout below 2.2, long layout from 2.2). Outside the tuned ranges
(1.3-2.0 and 2.2-4.5) it's enough that nothing overlaps, clips or leaves the trim area. Add to the test matrix: 1.0, 2.19, 6.0.
`SignSize` helpers in Format.swift: `var aspect: Double`; `static let allowedAspect = 1.0...6.0`; `static let allowedWidth = 20.0...400.0`; `static let allowedHeight = 15.0...320.0`
(bed 330 x 420 mm, so a sign up to 400 mm long fits along the 420 mm side); corner radius clamps to half the shorter side.

**App**: the format control is "Magnet | Long sign | Custom". Custom shows a "Set by" picker with two modes:
- "Millimetres": width and height fields.
- "Aspect ratio": ratio as two number fields "3.5 : 1" (any pair works, e.g. 16 : 9), a menu of common ratios (1:1, 3:2, 16:9, 2:1, 3:1, 3.5:1, 4:1), plus one
  dimension in mm, chosen by a "Width | Height" picker; the other is calculated and shown live, e.g. "120 x 34.3 mm".
Both modes edit the same size, so switching modes never changes the sign. A lock button beside the mm fields keeps the ratio. Corners are square (0 mm) by default in every format: the user wants sharp 90 degree corners, no rounding or chamfer. A corner radius field stays available.
Fields accept decimals (0.1 mm steps), commit on Return or blur, and clamp to the allowed ranges with a short inline note ("Largest that fits the printer bed is
400 x 320 mm") instead of an alert. "Save size as preset…" adds it to the size menu. Size changes are undoable, and the canvas previews them while editing.
