# Spec 03: Ekimei Studio, the Mac app

## Goal
A native SwiftUI Mac app for making Japanese station-sign magnets. Pick any station in Japan and the sign appears finished:
right operator style, right line colour, right neighbours in the right directions. Everything can then be edited, or a sign can be
made from scratch for any place in the world. Output goes to an xTool O1 Omni UV printer, reverse-printed on the back of clear acrylic.
Done = `scripts/make_app.sh` yields a launchable `dist/Ekimei Studio.app`, and everything under Behaviour works.

Also read `04-long-format.md`: every sign comes in two formats, Magnet (default) and Long sign. It overrides this file where they differ.

## Files
Create/modify only `Sources/EkimeiStudio/**`, `scripts/make_app.sh`, `scripts/make_icon.swift`.
Read only: `Sources/SignKit/**` (drawing, export), `Sources/StationKit/**` (database). Don't change those; report gaps instead.
macOS 15 deployment target, SDK 26, Swift 6 language mode, Command Line Tools only (no Xcode, no asset catalogs, no #Preview).
No third-party packages.

## Look and feel
Follow the Apple HIG. Use system components, materials, SF Symbols, semantic colours and the system font; standard window toolbar.
Let the system supply Liquid Glass on macOS 26: no custom blur, gradients, custom button chrome or decorative cards. Light and dark mode.
The sign is the only colourful object on screen. Use line colours only as small functional cues (dots, the line diagram).
Text sizes: system styles only. Every icon-only button has a `.help` and an accessibility label. Full keyboard use.
Copy: short, sentence case, plain English. No exclamation marks.

## Window
`NavigationSplitView` with sidebar, content, detail, plus a trailing `.inspector`. Default 1320x820, min 1000x640.

**Sidebar** (min 220)
- Section "Create": "Custom sign" (`square.and.pencil`), "My signs" (`square.stack`), "Print sheet" (`square.grid.2x2`, `.badge` = count)
- Section "Stations" with a small segmented picker "Railway | Region".
  - Railway: disclosure groups "JR", "Subways", "Private railways", "Trams and monorails", "Local railways" -> operator -> lines.
    Classify by operator.kind and JR mark. An operator with one line is a direct row for it.
  - Region: region -> prefecture. Selecting a prefecture shows its lines grouped by operator in the content column.
- Line rows: 9pt colour dot, English name, Japanese name secondary. Use `catalog.lineLabel`.

**Content column** (min 260)
- Line selected: the line as a vertical diagram: continuous 4pt line in the line's colour, station dots, English name, kanji secondary,
  number trailing in monospaced digits. Thin line colours that vanish on the background get a hairline border. Loop lines show a small
  loop caption at both ends. Header: operator, line name, station count. Up/down arrows move the selection and the sign updates live.
- Search: `.searchable` in the toolbar, prompt "Station, kana or number". Typing replaces the column with results grouped by station:
  one row per line it serves, with line dot and operator. Return selects the first.
- My signs: grid of thumbnails, double-click opens, context menu Duplicate / Rename / Add to print sheet / Delete (with undo).

**Detail: the canvas**
- The sign centred on `Color(nsColor: .underPageBackgroundColor)`, fit with margin, drawn from vector (crisp at any scale), looking like
  a real acrylic piece: soft contact shadow, 1px inner edge highlight, sharp square corners following the design's own radius. Subtle; no glare streaks.
- Click a neighbour on the sign -> go to that station (when the design came from the database). Click the name/number/mark/line -> the
  inspector scrolls to and focuses that field. Pointer turns to a hand and a faint rounded outline shows on hover. Use `SignArtwork.regions`.
- Under the sign one quiet row: "60 x 40 mm", and a segmented control "Front | As printed". As printed shows the mirrored art.
- If the station's group has other lines, a row of chips "Also here:" switching line. For a junction with several neighbours on a side,
  the inspector chooses.
- Command-Left/Right moves along the line in the direction shown on the sign.
- Empty state on first launch: don't show one. Open Fukui, Hokuriku Shinkansen (station id 100922).

**Inspector** (280-340) `Form` with `.formStyle(.grouped)`:
1. Station: Name, Reading, Romaji, with a "Long vowel marks (Tōkyō)" switch for database stations (default from `Operator.usesLongVowels`; re-derive own and
   neighbour romaji through `catalog.design(for:size:longVowels:)`, leaving hand-edited text alone); Number (symbol, number, code, badge shape); Locality if the template shows it.
2. Directions: for Left and Right: menu of candidates (previous, next, junction branches, neighbours of the same station on other
   lines, "End of line", "Custom…") then its text fields. "Swap directions" button with caption "Signs on the opposite platform are
   mirrored left to right."
3. Style: template picker as a menu with a small rendered thumbnail and name; preset menu "Railway look" listing every operator's
   look (applies template, colours and mark; keeps the text), so any station can wear any railway's look; Mark: Automatic / JR / Text / Image… / None.
   Dropping an image on the sign sets it.
4. Colours. The railway's colours are a starting template, never locked:
   - "Main colour": one large swatch row. Changing it recolours the whole sign in one step (blue sign -> pink sign): every part that used the original
     main colour follows (band, operator mark, station number badge, neighbour badges, and the panel on signs where the panel is the main colour); unrelated
     colours stay (white background, black text, a line-colour square); text on the band switches between white and near-black to stay readable.
     Row contents: Original (always first, marked), the colours of lines at this station, 10 ready-made colours including pink, saved colours, and "+" for any colour.
   - "Individual colours" disclosure: Background, Band, Band text, Text, Accent, Operator mark, Number badge. Each has a ColorPicker and an editable
     hex field (#0072BC), because printed colours need exact matching.
   - "Reset to original colours" restores only colours, keeping text, size and other edits. A changed part shows a small dot with its own reset.
   - "Save colours as theme…" stores a named set in presets.json; it can be applied to any station, custom sign or the whole print sheet ("Apply colours to all").
   - Low contrast between band and band text, or background and text (WCAG ratio below 3), shows a one-line note; it never blocks.
   - A small caption: "Railway colours are close matches, not official values. Print a test piece and adjust."
   Put the logic in `Recolor.swift` as a pure function `SignDesign.recolored(from original: SignDesign, main: RGB) -> SignDesign`, always computed from the original so
   repeated changes don't drift. Its result must be right for jrWest, jrEast (band changes, line-colour square stays), tokyoMetro, keikyu (panel changes) and hankyu.
5. Fonts: Japanese and Latin family pickers (installed families only).
6. Size: preset menu (60 x 40, 70 x 47, 80 x 53, 90 x 60, Custom), width, height, corner radius in mm (default 0: sharp 90 degree corners, never rounded unless the user asks), "Lock proportions".
An edited design shows "Edited" beside the title and a "Revert to original" button. Changing station discards edits only after they've
been put in the undo stack. Everything supports Undo/Redo.

**Toolbar**: Swap directions (`arrow.left.arrow.right`), Save to My signs (`plus.square.on.square`), Add to print sheet (`rectangle.stack.badge.plus`),
Export (`square.and.arrow.up`, prominent), inspector toggle. Menu bar equivalents: Cmd-N custom sign, Cmd-S save, Cmd-E export,
Cmd-Shift-A add to sheet, Cmd-Shift-F swap, Cmd-F search.

## Custom sign
Opens a gallery sheet: "Start from" thumbnails of every template drawn with a non-Japanese example (e.g. name "San Francisco",
left "Millbrae", right "Oakland"), pick -> canvas with a blank-but-valid editable design. Fields: main name, second script (optional), Latin
text (optional), both directions, line name, mark. A custom sign must look right with only a main name and neighbours filled in.
User presets: "Save look as preset…" stores template, palette, mark, fonts, size; it appears first under "Railway look".

## Print sheet
Content column = ordered list of queued signs with quantity steppers, drag to reorder; "Add every station on this line" is in the
line header's menu. Detail = the 330 x 420 mm bed drawn to scale with signs laid out: columns, rows, gap, margin controls (inspector shows them), page
count if it overflows. Export writes one PNG per page, or one PNG per sign (default: per sign, as xTool Studio's Batch fill handles tiles). Also
"Export jig (SVG)": pocket outlines for holding the blanks.

## Export sheet
A single sheet with preview and:
- Format: PNG (recommended), PDF, SVG. PNG resolution 720 (default) or 1440 dpi.
- "Mirror for printing on the back" ON by default. Caption: "Leave mirroring off in xTool Studio, or it will be flipped twice."
- Bleed: "None (pre-cut blanks)" default, 0.5 mm, 2 mm "(cut after printing)". When bleed > 0, offer "Also save cut line (SVG)".
- Warnings from `SignArtwork.warnings` (text under 6 pt, strokes under 0.25 mm), plain sentences.
- "In xTool Studio" disclosure: 1. Import the PNG and check it measures {w} x {h} mm. 2. Choose Color + White, so colour prints first and
  white goes behind it. 3. Leave Mirror off; text should read backwards on the canvas. 4. Place the acrylic with the side you'll put the magnet
  on facing up. 5. Test on one piece first.
Then a save panel; afterwards an unobtrusive "Exported" with "Show in Finder".

## Storage
`~/Library/Application Support/Ekimei Studio/` : `signs/<uuid>.json` (SignDesign + title + dates + optional station id), `presets.json`,
`sheet.json`. Atomic writes. A corrupt file is skipped, not fatal, and never deleted. Remember last selection, export options, size and fonts in UserDefaults.

## Structure
`@Observable @MainActor final class AppModel` (selection, current design, original, undo), `Library` (storage), one file per major view.
Sign drawing in a `SignView` that uses `Canvas`/`withCGContext`. Render thumbnails off the main actor and cache by design hash.
Load the catalog once at launch; if it fails, show the error in the window instead of crashing. Don't let views query the catalog in `body` without caching.

Debug aid: if launched with `--snapshot <dir>` the app opens its window at 1320x820, walks through these states, writes a PNG of the window's
content view for each via `cacheDisplay`/`NSBitmapImageRep`, then quits: default, shinjuku-yamanote, metro, search, custom gallery, export sheet,
print sheet with 6 signs, Fukui recoloured pink with the Colours section open, dark mode default. It must not read or write the user's real library: use a temporary folder in this mode.

## make_app.sh
`swift build -c release --disable-sandbox --product EkimeiStudio`, assemble `dist/Ekimei Studio.app` (Info.plist: com.ekimeistudio.app, version 1.0, min 15.0,
NSHighResolutionCapable, category graphics-design), copy `EkimeiStudio_StationKit.bundle` into Contents/Resources, icns from `make_icon.swift`
(a white station sign with a blue band and arrow, on a macOS rounded-rect tile; draw it in code), ad-hoc `codesign`. Build only what changed; no clean.

## Verification
`scripts/make_app.sh` succeeds with no warnings from our sources, then
`"dist/Ekimei Studio.app/Contents/MacOS/EkimeiStudio" --snapshot <workdir>/.build/snaps` writes all the PNGs. If the sandbox blocks opening a window, say
so in the report rather than faking the result.

## Out of scope
Printer control, accounts, networking, auto-update, App Store packaging, localising the UI.
