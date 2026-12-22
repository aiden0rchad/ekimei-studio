# Spec 01: station database and StationKit

## Goal
Build a reproducible pipeline that turns `data/raw/*.csv` + the curated JSON files in `data/` into
`Sources/StationKit/Resources/stations.sqlite`, and a small Swift library (`StationKit`) that loads it
and turns "this station on this line" into a `SignDesign` (from `SignKit`, already defined in
`Sources/SignKit/Model.swift`). Done = the build script validates and writes the database, and
`StationKitTests` pass.

## Files
Create/modify only:
- `scripts/build_db.py` (Python 3 stdlib only)
- `Sources/StationKit/Resources/stations.sqlite` (generated)
- `Sources/StationKit/*.swift`
- `Tests/StationKitTests/*.swift`

Read only: `data/**`, `Sources/SignKit/Model.swift`, `Package.swift`. If `Sources/SignKit/TemplateID.swift`
is absent, stop and report. Don't touch anything else.

## Input
`data/raw/{companies,lines,stations}.csv`, UTF-8. Only `e_status == "0"` rows count (lines and stations).
Station order in a line = sort by (int e_sort, int station_cd). Baseline edges = consecutive rows.
`data/topology.json`:
```
{ "lines": { "<line_cd>": { "cut": [[from,to]], "join": [[from,to]], "loop": bool, "note":"", "source":"" } },
  "continuations": [ { "from": station_cd, "to": station_cd, "side": "next"|"prev", "note":"" } ],
  "operatorOverrides": { station_cd: company_cd },
  "nameFixes": { station_cd: { "romaji": "", "kana": "", "source":"" } } }   // either key may be absent
```
cut removes a baseline edge, join adds a directed edge, loop adds last -> first.
A continuation is an edge to a station on another line: side "next" => to is after from; "prev" => to is before from.
`data/operators.json`: array of
```
{ "company_cd", "shortJa", "shortEn", "mark": "jr"|"text"|"none", "kind", "confidence", "source",
  "styles": [ { "lineIds": [line_cd]|absent, "lineType": null | 1..5 | 0, "template": "<TemplateID raw value>", "signColor": "line"|"brand",
                "brandColor", "accentColor": hex|"line"|null, "background", "textColor", "markColor": hex|null,
                "lead": "kanji"|"kana", "badge": BadgeShape raw value | null, "showsNumber": bool } ],
  "lineColorFixes": { "<line name>": hex } }
```
Precedence: a style whose lineIds contains the line, then a matching lineType, then the one with neither (every active operator must have one of those).

## Database schema
```
meta(key TEXT PRIMARY KEY, value TEXT)            -- source_commit (data/raw/SOURCE_COMMIT.txt), schema_version
operator(id INTEGER PRIMARY KEY, name_ja, name_en, short_ja, short_en, kind, mark, sort INTEGER)
style(operator_id, line_id INTEGER NULL, line_type INTEGER NULL, template, sign_color, brand_color, accent_color, background, text_color, mark_color, lead, badge, shows_number INTEGER)
line(id INTEGER PRIMARY KEY, operator_id, name_ja, name_kana, name_en, type INTEGER, color, loop INTEGER, sort INTEGER)
station(id INTEGER PRIMARY KEY, group_id, line_id, sign_operator_id, kanji, kana, romaji,
        symbol, number, code, badge_shape, badge_color, pref INTEGER, locality, lat REAL, lon REAL, seq INTEGER)
edge(from_id INTEGER, to_id INTEGER, through INTEGER, PRIMARY KEY(from_id,to_id))  -- to follows from
```
Store no build timestamp: running the script twice must give identical content (dump-compare in the script's `--check` mode).

### Field rules
- kana: `station_name_k` katakana -> hiragana. Keep `ー`. If the character run in `station_name` is itself
  katakana (e.g. ニセコ, トマム, テレコムセンター), keep that run in katakana when the reading contains the
  same katakana string; otherwise hiragana.
- Cleanup: a parenthesised suffix in any bracket style （）() 〈〉＜＞ is a subtitle: remove it from kanji, kana and
  romaji, unless the result would be empty. Kana may separate its subtitle by an ideographic space instead of
  brackets: if the kanji had a subtitle, also drop everything after the first U+3000. Otherwise remove U+3000 from
  kana (大阪難波 -> おおさかなんば). Normalise full-width ASCII letters/digits in kanji to half-width (ＪＲ三山木 -> JR三山木).
- romaji: `station_name_rn` (macron-free). Strip `…` wrapped subtitles, normalise ・/･ to "-", û/ô style vowels to plain.
  Never empty: if missing derive it from kana (Hepburn, no macrons, capitalised) and list it in the script's output.
- number: `station_number1`; if it starts with letters split "JY17"/"JY-17" into symbol/number, otherwise symbol =
  the line's `line_symbol1`. Preserve leading zeros. Values may carry a trailing or internal suffix: keep it in number.
- badge_shape: the style's `badge` if set, else from `line_symbol1_shape`: ROUND, ROUND_HORIZONTAL, MONOCHROME_ROUND -> ring;
  SQUARE -> square; HALF_SQUARE* -> header; KINTETSU -> rect; NISHITETSU, KEIHAN -> split; REVERSED_ROUND* -> filledCircle;
  REVERSED_SQUARE* and any other non-empty value -> filledSquare; empty -> square. badge_color = `line_symbol1_color` or line colour.
- locality: prefecture (from pref_cd) + municipality parsed from address (address sometimes omits the prefecture):
  "東京都新宿区", "神奈川県横浜市西区", "福井県福井市", "北海道虻田郡ニセコ町". Must handle 四日市市, 廿日市市, 市川市, 町田市,
  東村山市, 村上市, 余市町, 大町市, 野々市市, 蒲郡市, 小郡市, 郡山市, 大和郡山市. If unparseable, prefecture only.
- Lines sharing a name within one operator are fine; the Swift side disambiguates by first/last station.

### Validation (script exits non-zero)
Every edge endpoint exists; no self-edges; each cut existed; every line's non-through edges form one connected component
(allow exceptions through `"disconnected": true` in topology.json's line entry); every operator has a default style; all
colours match #RRGGBB; all template values are cases in `Sources/SignKit/TemplateID.swift`; no empty kanji/kana/romaji.
If `data/topology.json` or `data/operators.json` is missing, fail with a clear message.

## Swift API (exact; the app is written against this)
```swift
public struct Operator: Identifiable, Hashable, Sendable { id: Int; nameJa, nameEn, shortJa, shortEn, kind, mark: String; sort: Int }
public struct Line: Identifiable, Hashable, Sendable { id, operatorID: Int; name: NameText; type: LineType; color: RGB; isLoop: Bool; sort: Int }
public enum LineType: Int, Sendable { case other = 0, shinkansen, rail, subway, tram, monorail }
public struct Station: Identifiable, Hashable, Sendable { id, groupID, lineID, signOperatorID: Int; name: NameText; number: StationNumber?; prefecture: Int; locality: String; latitude, longitude: Double; seq: Int }
public struct Prefecture: Identifiable, Hashable, Sendable { id: Int; nameJa, nameEn: String; region: Region }
public enum Region: Int, CaseIterable, Sendable, Identifiable { hokkaido, tohoku, kanto, chubu, kansai, chugoku, shikoku, kyushu; var nameEn/nameJa }

public final class StationCatalog: Sendable {
  public static func bundled() throws -> StationCatalog     // loads everything into memory once, target < 150 ms
  public let operators: [Operator]; public let lines: [Line]; public let prefectures: [Prefecture]
  public func operatorBy(id: Int) -> Operator?; lineBy(id:); stationBy(id:)
  public func lines(operatorID: Int) -> [Line]; public func lines(prefecture: Int) -> [Line]   // any station of the line in that prefecture
  public func stations(lineID: Int) -> [Station]            // in seq order
  public func previous(of: Station) -> [Station]; public func next(of: Station) -> [Station]  // through edges included, line edges first
  public func siblings(of: Station) -> [Station]            // same group, other lines
  public func search(_ query: String, limit: Int = 60) -> [Station]
  public func lineLabel(_ line: Line) -> String             // English; adds "First – Last" when the operator has several lines with that name
  public func style(for: Station) -> SignStyle              // by signOperatorID and line type
  public func design(for: Station, size: SignSize) -> SignDesign
}
public struct SignStyle: Hashable, Sendable { template: TemplateID; palette: Palette; mark: OperatorMark; lead: LeadScript; showsNumber: Bool }
```
(All members public.) `Bundle.module` finds the resource in tests and CLI; for a packaged .app it must also look in
`Bundle.main.resourceURL/EkimeiStudio_StationKit.bundle`. `Bundle.module` traps when missing, so probe the app location first.
Open SQLite read-only/immutable via the system `SQLite3` module.

`search`: case-insensitive, matches kanji, kana (hiragana or katakana input), romaji (ignoring spaces, hyphens, apostrophes and
macrons: "shinosaka", "Shin-Ōsaka", "しんおおさか"), and station number ("JY17"). Rank: exact, prefix, substring; then larger groups
(more lines) first; collapse nothing (each line row is a result) but keep a group's rows adjacent. < 15 ms per query: precompute keys.

`design(for:size:)`: left = previous (first two), right = next (first two), number/lineName/locality filled in, arrows .both, lead/showsNumber from the style,
palette: band = line colour when sign_color is "line", else brand_color; bandText = band.readableInk; accent = accent_color ?? band ("line" = the line colour);
mark colour = mark_color ?? brand_color; mark: "jr" -> .jr, "text" -> .text(shortEn), "none" -> .none.
Neighbours carry their own numbers.

## Verification
Run the independent parts together, not one after the other:
`python3 -I scripts/build_db.py && python3 -I scripts/build_db.py --check`
`swift build --disable-sandbox --target StationKit` then `swift test --disable-sandbox --filter StationKitTests`
(use Swift Testing, `import Testing`; this machine has Command Line Tools only, no XCTest. If the Testing framework isn't found, add
`-Xswiftc -F/Library/Developer/CommandLineTools/Library/Developer/Frameworks` and matching rpath linker flags on the command line.)

Tests must cover: Fukui on Hokuriku Shinkansen (line 1009) -> left あわらおんせん, right えちぜんたけふ, romaji "Awaraonsen"/"Echizen-Takefu",
sign operator JR West; Tsuruga on 1009 has no next; Osaki on Yamanote (11302) has two neighbours via the loop; Shin-Osaka on Tokaido
Shinkansen (1002) continues to Shin-Kobe; Nakano-Sakaue on Marunouchi has two nexts; locality list above; the search examples; every
station in the catalog yields a design with non-empty names and at least one neighbour (list exceptions explicitly).

## Out of scope
UI, rendering, changing the JSON inputs. If the JSON inputs look wrong, report it, don't edit them.
