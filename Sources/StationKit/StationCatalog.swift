import Foundation
import SignKit

/// Every railway station in Japan, in memory, with its neighbours and the look of its signs.
public final class StationCatalog: Sendable {
    public let operators: [Operator]
    public let lines: [Line]
    public let prefectures = Prefecture.all

    private let stations: [Station]
    private let operatorIndex, lineIndex, stationIndex: [Int: Int]
    private let linesByOperator, linesByPrefecture: [Int: [Line]]
    private let stationsByLine: [Int: Range<Int>]
    private let groups: [Int: [Int]]
    private let before, after: [Int: [Int]]  // station id -> neighbours' ids
    private let styles: [Int: [StyleRow]]
    private let search: SearchIndex

    private struct StyleRow: Sendable {
        let lineID, lineType: Int?
        let template: TemplateID
        let usesLineColor: Bool
        let brand: RGB
        let accent: String?
        let background, text: RGB
        let mark: RGB?
        let lead: LeadScript
        let showsNumber: Bool
    }

    public static func bundled() throws -> StationCatalog {
        let name = "EkimeiStudio_StationKit.bundle"
        // Bundle.module traps when its bundle is missing, so look inside a packaged app first.
        let packaged = Bundle.main.resourceURL.flatMap { Bundle(url: $0.appendingPathComponent(name)) }
        guard let url = (packaged ?? Bundle.module).url(forResource: "stations", withExtension: "sqlite") else {
            throw StationCatalogError.databaseMissing
        }
        return try StationCatalog(databaseURL: url)
    }

    public init(databaseURL: URL) throws {
        let db = try Database(url: databaseURL)
        let version = try db.rows("SELECT value FROM meta WHERE key = 'schema_version'") { $0.text(0) }
        guard version == ["2"] else { throw StationCatalogError.unreadable("schema version \(version.first ?? "missing")") }

        operators = try db.rows("SELECT id, name_ja, name_en, short_ja, short_en, kind, mark, sort, long_vowels FROM operator ORDER BY sort, id") {
            Operator(id: $0.int(0), nameJa: $0.text(1), nameEn: $0.text(2), shortJa: $0.text(3), shortEn: $0.text(4),
                     kind: $0.text(5), mark: $0.text(6), sort: $0.int(7), usesLongVowels: $0.int(8) != 0)
        }
        lines = try db.rows("SELECT id, operator_id, name_ja, name_kana, name_en, type, color, loop, sort FROM line ORDER BY sort, id") {
            Line(id: $0.int(0), operatorID: $0.int(1), name: NameText(kanji: $0.text(2), kana: $0.text(3), romaji: $0.text(4)),
                 type: LineType(rawValue: $0.int(5)) ?? .other, color: try $0.value(6, RGB.init(hex:)), isLoop: $0.int(7) != 0, sort: $0.int(8))
        }
        stations = try db.rows("""
            SELECT s.id, group_id, line_id, sign_operator_id, kanji, kana, romaji, symbol, number, code, badge_shape, badge_color,
                   pref, locality, lat, lon, seq, romaji_long
            FROM station s JOIN line l ON l.id = line_id ORDER BY l.sort, l.id, seq
            """) { row in
            let number = row.text(8).isEmpty ? nil : StationNumber(
                symbol: row.text(7), number: row.text(8), code: row.text(9),
                shape: try row.value(10, BadgeShape.init(rawValue:)), color: try row.value(11, RGB.init(hex:)))
            return Station(
                id: row.int(0), groupID: row.int(1), lineID: row.int(2), signOperatorID: row.int(3),
                name: NameText(kanji: row.text(4), kana: row.text(5), romaji: row.text(6)), number: number,
                prefecture: row.int(12), locality: row.text(13), latitude: row.double(14), longitude: row.double(15), seq: row.int(16),
                romajiLong: row.text(17))
        }
        let styleRows = try db.rows("""
            SELECT operator_id, line_id, line_type, template, sign_color, brand_color, accent_color, background, text_color,
                   mark_color, lead, shows_number FROM style
            """) { row in
            (row.int(0), StyleRow(
                lineID: row.optionalInt(1), lineType: row.optionalInt(2), template: try row.value(3, TemplateID.init(rawValue:)),
                usesLineColor: row.text(4) == "line", brand: try row.value(5, RGB.init(hex:)), accent: row.optionalText(6),
                background: try row.value(7, RGB.init(hex:)), text: try row.value(8, RGB.init(hex:)),
                mark: row.optionalText(9).flatMap(RGB.init(hex:)), lead: try row.value(10, LeadScript.init(rawValue:)),
                showsNumber: row.int(11) != 0))
        }
        styles = Dictionary(grouping: styleRows, by: \.0).mapValues { $0.map(\.1) }

        operatorIndex = Dictionary(uniqueKeysWithValues: operators.enumerated().map { ($1.id, $0) })
        lineIndex = Dictionary(uniqueKeysWithValues: lines.enumerated().map { ($1.id, $0) })
        stationIndex = Dictionary(uniqueKeysWithValues: stations.enumerated().map { ($1.id, $0) })
        linesByOperator = Dictionary(grouping: lines, by: \.operatorID)
        groups = Dictionary(grouping: stations.indices, by: { [stations] in stations[$0].groupID })

        var ranges: [Int: Range<Int>] = [:]
        var linePrefectures: [Int: Set<Int>] = [:]
        for (i, s) in stations.enumerated() {
            ranges[s.lineID] = (ranges[s.lineID]?.lowerBound ?? i)..<(i + 1)
            linePrefectures[s.prefecture, default: []].insert(s.lineID)
        }
        stationsByLine = ranges
        linesByPrefecture = linePrefectures.mapValues { [lines] ids in lines.filter { ids.contains($0.id) } }

        // Edges run in line order; `through` ones lead on to another line and may apply to one end only (see build_db.py).
        var before: [Int: [Int]] = [:], after: [Int: [Int]] = [:]
        let stations = stations, index = stationIndex
        func link(_ id: Int, to other: Int, through: Bool, in side: inout [Int: [Int]]) {
            if through {
                // The junction is often on both lines already: don't show it twice.
                guard let me = index[id].map({ stations[$0] }), let new = index[other].map({ stations[$0] }) else { return }
                let shown = [me] + side[id, default: []].compactMap { index[$0].map { stations[$0] } }
                if shown.contains(where: { $0.groupID == new.groupID || $0.name.kanji == new.name.kanji }) { return }
            }
            side[id, default: []].append(other)
        }
        for (from, to, through) in try db.rows("SELECT from_id, to_id, through FROM edge ORDER BY through <> 0, from_id, to_id", { ($0.int(0), $0.int(1), $0.int(2)) }) {
            if through == 0 || through & 1 != 0 { link(from, to: to, through: through != 0, in: &after) }
            if through == 0 || through & 2 != 0 { link(to, to: from, through: through != 0, in: &before) }
        }
        self.before = before
        self.after = after
        search = SearchIndex(stations)
    }

    // MARK: Lookup

    public func operatorBy(id: Int) -> Operator? { operatorIndex[id].map { operators[$0] } }
    public func lineBy(id: Int) -> Line? { lineIndex[id].map { lines[$0] } }
    public func stationBy(id: Int) -> Station? { stationIndex[id].map { stations[$0] } }

    public func lines(operatorID: Int) -> [Line] { linesByOperator[operatorID] ?? [] }
    /// Lines with at least one station in the prefecture.
    public func lines(prefecture: Int) -> [Line] { linesByPrefecture[prefecture] ?? [] }
    public func stations(lineID: Int) -> [Station] { stationsByLine[lineID].map { Array(stations[$0]) } ?? [] }

    /// Neighbours in the direction of the line's first station: those on the line itself, then through services.
    public func previous(of station: Station) -> [Station] { (before[station.id] ?? []).compactMap(stationBy) }
    public func next(of station: Station) -> [Station] { (after[station.id] ?? []).compactMap(stationBy) }
    /// The same interchange on other lines.
    public func siblings(of station: Station) -> [Station] {
        (groups[station.groupID] ?? []).map { stations[$0] }.filter { $0.lineID != station.lineID }
    }

    /// English name, with the end stations when the operator has several lines called that.
    public func lineLabel(_ line: Line) -> String {
        let name = line.name.romaji
        guard lines(operatorID: line.operatorID).contains(where: { $0.id != line.id && $0.name.romaji == name }),
              let range = stationsByLine[line.id] else { return name }
        return "\(name) (\(stations[range.lowerBound].name.romaji) – \(stations[range.upperBound - 1].name.romaji))"
    }

    // MARK: Search

    /// Stations by kanji, kana, romaji or number ("JY17"). Best match first, then busier interchanges;
    /// lines at one interchange stay together.
    public func search(_ query: String, limit: Int = 60) -> [Station] {
        struct Hit { var best: SearchIndex.Match; var members: [(SearchIndex.Match, Int)] }
        var hits: [Int: Hit] = [:]
        for (i, match) in search.matches(query) {
            let group = stations[i].groupID
            hits[group, default: Hit(best: match, members: [])].members.append((match, i))
            hits[group]!.best = min(hits[group]!.best, match)
        }
        let ordered = hits.sorted { a, b in
            if a.value.best != b.value.best { return a.value.best < b.value.best }
            let sizes = (groups[a.key]!.count, groups[b.key]!.count)
            return sizes.0 != sizes.1 ? sizes.0 > sizes.1 : a.key < b.key
        }
        var result: [Station] = []
        for (_, hit) in ordered {
            guard result.count < limit else { break }
            result += hit.members.sorted { $0 < $1 }.map { stations[$0.1] }
        }
        return Array(result.prefix(max(limit, 0)))
    }

    // MARK: Signs

    public func style(for station: Station) -> SignStyle {
        let rows = styles[station.signOperatorID] ?? [], line = lineBy(id: station.lineID)
        // The build script guarantees a default row for every operator.
        let row = rows.first { $0.lineID == station.lineID }
            ?? rows.first { $0.lineID == nil && $0.lineType != nil && $0.lineType == line?.type.rawValue }
            ?? rows.first { $0.lineID == nil && $0.lineType == nil }!
        let lineColor = line?.color ?? row.brand
        let band = row.usesLineColor ? lineColor : row.brand
        let accent = row.accent == "line" ? lineColor : row.accent.flatMap(RGB.init(hex:)) ?? band
        let op = operatorBy(id: station.signOperatorID)
        let mark: OperatorMark = switch op?.mark {
        case "jr": .jr
        case "text": .text(op!.shortEn)
        default: .none
        }
        // An operator name in its own brand colour would vanish on a panel of that colour.
        let surface = row.template == .panel || row.template == .topBand ? band : row.background
        let brandMark = row.mark ?? row.brand
        let markColor = brandMark.contrast(with: surface) >= 2.5 ? brandMark : surface.readableInk
        return SignStyle(
            template: row.template,
            palette: Palette(background: row.background, text: row.text, band: band, bandText: band.readableInk,
                             accent: accent, mark: markColor),
            mark: mark, lead: row.lead, showsNumber: row.showsNumber)
    }

    /// `longVowels` picks between Tōkyō and Tokyo; nil follows the operator's own signs.
    public func design(for station: Station, size: SignSize, longVowels: Bool? = nil) -> SignDesign {
        let style = style(for: station)
        let long = longVowels ?? operatorBy(id: station.signOperatorID)?.usesLongVowels ?? false
        func neighbors(_ list: [Station]) -> [Neighbor] {
            list.prefix(2).map { Neighbor(name: $0.name(longVowels: long), number: $0.number) }
        }
        return SignDesign(
            template: style.template, name: station.name(longVowels: long), left: neighbors(previous(of: station)), right: neighbors(next(of: station)),
            arrows: .both, lead: style.lead, number: station.number, showsNumber: style.showsNumber, mark: style.mark,
            lineName: lineBy(id: station.lineID)?.name ?? NameText(), locality: station.locality, palette: style.palette, size: size)
    }
}

private extension RGB {
    /// WCAG contrast ratio, 1 to 21.
    func contrast(with other: RGB) -> Double {
        (max(luminance, other.luminance) + 0.05) / (min(luminance, other.luminance) + 0.05)
    }
}
