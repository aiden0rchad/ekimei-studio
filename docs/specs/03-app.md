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
The app has its own look, taken from the card a station magnet is sold on (`reference/fukui-magnet.jpg`): an indigo stage, an orange stripe, a yellow oval.
Everything is in `Theme.swift`. Yellow means "you are here" or "do this next" and nothing else. Headings use the Latin face of the signs. Light and dark mode.
Every icon-only button has a `.help` and an accessibility label. Full keyboard use. Reduce Motion turns the camera moves off.
Copy: short, sentence case, plain English. No exclamation marks.

## Window
A wizard of five steps, drawn as stops on an orange railway line across the top: Station, Words, Look, Size, Print. Any stop can be clicked at any time.
Left: the stage, with the thing being made. Right: a 396 pt panel with the controls, Back, and "Next: ...". Default 1320x820, min 1040x640.
"My signs" and "Print sheet" are pages of their own, opened from the header.

**Station.** The stage is a map that goes in level by level (`MapLevel`), with a path along the top ("Japan > Tokyo > Shinjuku > Rail map") to go back:
1. Japan: prefectures light up yellow under the pointer, with name and number of stations. Click to open one.
2. Prefecture: its cities, towns and wards; those without stations are dimmed and don't open.
3. City: its stations, on the real course of the lines.
4. Rail map (`RailMap.swift`): the railways around the station, straightened to level, upright and diagonal lines as on printed maps. About 44 of the nearest
   stations plus eight stops each way on the sign's own line. Expresses run along the stops they skip; lines of one colour share a stripe. Interchanges are
   black-edged plates with the station numbers; the sign's station has a red plate; an arrow means the line goes on. Click a station, a number or a line in the
   key to change to it. The map is redrawn only when the station isn't on it or its line leaves it there.
The panel has search, and the tabs Famous, This line, Railways and Areas. Areas follows the map and the map follows Areas.
Outlines come from `Resources/map.json`, built by `scripts/build_map.py`. The data must be credited to MLIT (see the About panel and `data/raw/boundaries/LICENSE`).

**Words, Look, Size, Print.** The sections below say what each control does; they are spread over these steps. Clicking a part of the sign opens its control.

The controls, step by step:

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

**Menu bar**: Cmd-N new sign, Cmd-Shift-N own words, Cmd-1 to 5 steps, Cmd-[ and Cmd-] back and next, Cmd-S save, Cmd-E export, Cmd-Shift-A add to sheet,
Cmd-Shift-F swap, Cmd-F search, Cmd-Left/Right along the line.

## Custom sign
"Write your own sign" opens Words with a blank-but-valid design; the railway's look is chosen in Look. Fields: main name, second script (optional), Latin
text (optional), both directions, line name, mark. A custom sign must look right with only a main name and neighbours filled in.
User presets: "Save look as preset…" stores template, palette, mark, fonts, size; it appears first under "Railway look".

## Print sheet
Panel = ordered list of queued signs with quantity steppers, drag to reorder; "Add every station to print sheet" is in the
line header's menu. Stage = the 330 x 420 mm bed drawn to scale with signs laid out: columns, rows, gap, margin controls, page
count if it overflows. Export writes one PNG per page, or one PNG per sign (default: per sign, as xTool Studio's Batch fill handles tiles). Also
"Export jig (SVG)": pocket outlines for holding the blanks.

## Export (the Print step)
The stage shows the layers of the finished piece, or the file itself. The panel has:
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

Debug aid: `--snapshot <dir>` walks through the app's main states behind the desktop, writes a PNG of each, then quits; `--only a,b` takes just those
(names in `SnapshotRunner.swift`). It must not read or write the user's real library: use a temporary folder in this mode.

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
