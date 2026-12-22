import SignKit
import StationKit

/// The sidebar's trees and the menu of railway looks, built once from the catalog.
@MainActor final class Outline {
    struct Group: Identifiable { var id: String; var railways: [Railway] }
    struct Railway: Identifiable {
        var railway: Operator
        var lines: [Line]
        var id: Int { railway.id }
    }
    struct LookGroup: Identifiable { var id: String; var looks: [RailwayLook] }
    /// One look, or one per line where the colours or layout differ.
    struct RailwayLook: Identifiable { var id: Int; var name: String; var looks: [Look] }

    let groups: [Group]
    /// Line names as shown under their railway: "Ginza Line" rather than "Tokyo Metro Ginza Line".
    let names: [Int: String]
    /// "Toride – Iwaki", where a railway has several lines of the same name.
    let ranges: [Int: String]
    private let catalog: StationCatalog

    init(_ catalog: StationCatalog) {
        self.catalog = catalog
        var names: [Int: String] = [:], ranges: [Int: String] = [:]
        for o in catalog.operators {
            let lines = catalog.lines(operatorID: o.id), words = lines.map { $0.name.romaji.split(separator: " ") }
            var shared = 0
            // Drop what every line repeats, as long as "Oedo Line" and not just "Line" is left.
            if lines.count > 1 { while words.allSatisfy({ $0.count > shared + 2 && $0[shared] == words[0][shared] }) { shared += 1 } }
            for (line, w) in zip(lines, words) {
                names[line.id] = w.dropFirst(shared).joined(separator: " ")
                let label = catalog.lineLabel(line)
                if label != line.name.romaji { ranges[line.id] = String(label.dropFirst(line.name.romaji.count + 2).dropLast()) }
            }
        }
        self.names = names; self.ranges = ranges
        let titles = ["JR", "Subways", "Private railways", "Trams and monorails", "Local railways"]
        func title(_ o: Operator) -> String {
            if o.mark == "jr" { return titles[0] }
            return switch o.kind {
            case "subway": titles[1]
            case "tram", "monorail-agt": titles[3]
            case "third-sector": titles[4]
            default: titles[2]
            }
        }
        let byTitle = Dictionary(grouping: catalog.operators.filter { !catalog.lines(operatorID: $0.id).isEmpty }, by: title)
        groups = titles.compactMap { t in byTitle[t].map { Group(id: t, railways: $0.map { Railway(railway: $0, lines: catalog.lines(operatorID: $0.id)) }) } }
    }

    func name(_ line: Line) -> String { names[line.id] ?? line.name.romaji }
    func detail(_ line: Line) -> String { ranges[line.id].map { "\($0) · \(line.name.kanji)" } ?? line.name.kanji }

    func groupID(operatorID: Int) -> String? { groups.first { $0.railways.contains { $0.id == operatorID } }?.id }

    /// One look of every kind: a real railway's where there is one, otherwise the layout's own example.
    lazy var kinds: [LookOption] = TemplateID.allCases.map { t in
        if let look = looks.lazy.flatMap(\.looks).flatMap(\.looks).first(where: { $0.template == t }) { return LookOption(id: t.rawValue, look: look, name: t.displayName) }
        let d = t.defaultDesign
        return LookOption(id: t.rawValue, look: Look(name: t.displayName, template: t, palette: d.palette, mark: d.mark, lead: d.lead, showsNumber: d.showsNumber,
                                                     badgeShape: d.number?.shape, badgeColor: d.number?.color))
    }

    lazy var looks: [LookGroup] = groups.map { group in
        LookGroup(id: group.id, looks: group.railways.map { r in
            var seen: [Look] = []
            for line in r.lines {
                let stations = catalog.stations(lineID: line.id)
                guard let station = stations.first(where: { $0.signOperatorID == r.id }) else { continue }
                let s = catalog.style(for: station)
                let badge = stations.first { $0.number != nil }?.number
                let look = Look(name: line.name.romaji, template: s.template, palette: s.palette, mark: s.mark, lead: s.lead, showsNumber: s.showsNumber,
                                badgeShape: badge?.shape, badgeColor: badge?.color)
                if !seen.contains(where: { $0.template == look.template && $0.palette == look.palette }) { seen.append(look) }
            }
            return RailwayLook(id: r.id, name: r.railway.shortEn, looks: seen)
        }.filter { !$0.looks.isEmpty })
    }
}

/// A look to choose from a picture.
struct LookOption: Identifiable {
    var id: String
    var look: Look
    var name: String
    init(id: String, look: Look, name: String? = nil) { self.id = id; self.look = look; self.name = name ?? look.name }
}
