import AppKit
import SignKit
import StationKit

/// Which stations each line joins up, by interchange.
struct RailNetwork: Sendable {
    struct Link: Sendable { var line, to: Int }
    /// Kilometres, roughly, y downwards.
    var at: [Int: CGPoint] = [:]
    var stations: [Int: [Station]] = [:]
    var links: [Int: [Link]] = [:]
    var lines: [Int: Line] = [:]
    /// Lines that can share a track: all of JR, or one railway.
    var kin: [Int: Int] = [:]

    /// What an interchange is called by most of its lines.
    func name(_ group: Int) -> NameText {
        let names = (stations[group] ?? []).map(\.name), count = Dictionary(names.map { ($0.kanji, 1) }, uniquingKeysWith: +)
        return names.max { (count[$0.kanji]!, -$0.kanji.count) < (count[$1.kanji]!, -$1.kanji.count) } ?? NameText()
    }

    /// How many stripes these lines make side by side; lines of one colour share theirs.
    func colors(_ some: some Sequence<Int>) -> Int { Set(some.map { lines[$0]!.color.hex }).count }

    init(_ catalog: StationCatalog) {
        for line in catalog.lines {
            lines[line.id] = line
            kin[line.id] = catalog.operatorBy(id: line.operatorID)?.mark == "jr" ? 0 : line.operatorID
            for s in catalog.stations(lineID: line.id) {
                stations[s.groupID, default: []].append(s)
                for n in catalog.next(of: s) where n.lineID == line.id && n.groupID != s.groupID {
                    links[s.groupID, default: []].append(Link(line: line.id, to: n.groupID))
                    links[n.groupID, default: []].append(Link(line: line.id, to: s.groupID))
                }
            }
        }
        for (g, all) in stations {
            at[g] = CGPoint(x: all.reduce(0) { $0 + $1.longitude } / Double(all.count) * 91, y: -all.reduce(0) { $0 + $1.latitude } / Double(all.count) * 111)
        }
    }
}

typealias Vec = SIMD2<Double>
extension Vec {
    var length: Double { (x * x + y * y).squareRoot() }
    var unit: Vec { let l = length; return l > 1e-9 ? self / l : Vec(1, 0) }
    /// A quarter turn: to the right of someone walking this way, with y downwards.
    var right: Vec { Vec(-y, x) }
    func dot(_ o: Vec) -> Double { x * o.x + y * o.y }
    func cross(_ o: Vec) -> Double { x * o.y - y * o.x }
    var point: CGPoint { CGPoint(x: x, y: y) }
}

/// The railways around one station, straightened out the way printed rail maps are: only level, upright and diagonal lines.
struct RailMap: Sendable {
    struct Badge: Sendable { var station, line: Int; var symbol, number: String; var color: RGB; var frame: CGRect }
    struct Label: Sendable {
        /// Where the text starts (`side` 1), ends (-1) or has its middle (0).
        var anchor: Vec; var angle: Double; var side: Int; var size: CGSize
        var middle: Vec { anchor + Vec(cos(angle), sin(angle)) * (Double(side) * size.width / 2) }
    }
    struct Stop: Sendable {
        var group: Int; var name: NameText; var at: Vec
        var half: Vec  // of the mark
        var badges: [Badge]
        var lines: [Int]
        /// Black-edged plate, for places to change trains.
        var isPlate: Bool
        var label: Label
    }
    /// A stretch of track shared by `lines`, listed from left to right for someone going from `a` to `b`.
    struct Edge: Sendable { var a, b: Int; var path: [Vec]; var lines: [Int]; var thick: Double }
    /// The line goes on beyond the map.
    struct Stub: Sendable { var from, direction: Vec; var line: Int }

    var stops: [Stop] = []
    var edges: [Edge] = []
    var stubs: [Stub] = []
    /// Most present first.
    var lines: [Int] = []
    var bounds = CGRect.zero
    /// Stations where a line leaves the map: time for a new one.
    var rim: Set<Int> = []

    static let unit = 84.0, pitch = 6.5

    func stop(_ group: Int) -> Stop? { stops.first { $0.group == group } }
    /// Good for this station without drawing a new map.
    func covers(_ s: Station) -> Bool { !rim.contains(s.groupID) && stop(s.groupID)?.lines.contains(s.lineID) == true }

    // MARK: Drawing up the map

    private struct Pair: Hashable { var a, b: Int; init(_ x: Int, _ y: Int) { a = min(x, y); b = max(x, y) } }

    init(_ net: RailNetwork, around centre: Int, line own: Int, size: Int = 44) {
        guard let c = net.at[centre] else { return }
        func far(_ g: Int, _ h: Int) -> Double { let p = net.at[g]!, q = net.at[h]!; return hypot(p.x - q.x, p.y - q.y) }

        // The nearest stations, a good stretch of this line, and only what hangs together.
        var chosen = Set(net.at.filter { abs($0.value.x - c.x) < 30 && abs($0.value.y - c.y) < 30 }.map { (id: $0.key, d: hypot($0.value.x - c.x, $0.value.y - c.y)) }
            .sorted { ($0.d, $0.id) < ($1.d, $1.id) }.prefix(size).map(\.id))
        var ring = [centre]
        chosen.insert(centre)
        for _ in 0..<8 { ring = ring.flatMap { net.links[$0] ?? [] }.filter { $0.line == own }.map(\.to); chosen.formUnion(ring) }
        var joined: Set<Int> = [centre], queue = [centre]
        while let g = queue.popLast() { for l in net.links[g] ?? [] where chosen.contains(l.to) && joined.insert(l.to).inserted { queue.append(l.to) } }

        // Expresses run over the stops they skip: shortest hops first, then longer ones along them.
        var hops: [Pair: Set<Int>] = [:], cut: [Int: [RailNetwork.Link]] = [:]
        for g in joined { for l in net.links[g] ?? [] { if joined.contains(l.to) { hops[Pair(g, l.to), default: []].insert(l.line) } else { cut[g, default: []].append(l) } } }
        var track: [Pair: Set<Int>] = [:], beside: [Int: Set<Int>] = [:]
        for (hop, lines) in hops.sorted(by: { (far($0.key.a, $0.key.b), $0.key.a, $0.key.b) < (far($1.key.a, $1.key.b), $1.key.a, $1.key.b) }) {
            let direct = far(hop.a, hop.b), most = direct * 1.12 + 0.05
            let kin = Set(lines.map { net.kin[$0]! })
            var best = [hop.a: 0.0], from: [Int: Int] = [:], open = [hop.a]
            while let g = open.min(by: { (best[$0]!, $0) < (best[$1]!, $1) }), g != hop.b {
                open.removeAll { $0 == g }
                for n in (beside[g] ?? []).sorted() where !kin.isDisjoint(with: track[Pair(g, n)]!.map { net.kin[$0]! }) {
                    let d = best[g]! + far(g, n)
                    if d <= most, d < best[n] ?? .infinity { if !open.contains(n) { open.append(n) }; best[n] = d; from[n] = g }
                }
            }
            if from[hop.b] != nil {
                var g = hop.b
                while let p = from[g] { track[Pair(p, g), default: []].formUnion(lines); g = p }
            } else {
                track[hop, default: []].formUnion(lines)
                beside[hop.a, default: []].insert(hop.b); beside[hop.b, default: []].insert(hop.a)
            }
        }
        rim = Set(cut.filter { $0.value.contains { $0.line == own } }.keys)

        // The mark of every station.
        var marks: [Int: (half: Vec, badges: [Badge], plate: Bool, lines: [Int])] = [:]
        for g in joined {
            let stations = net.stations[g]!, served = stations.map(\.lineID)
            let thick = (beside[g] ?? []).map { net.colors(track[Pair(g, $0)]!) }.max() ?? 1
            var badges: [Badge] = []
            for s in stations { if let n = s.number, !badges.contains(where: { $0.symbol == n.symbol && $0.number == n.number }) {
                badges.append(Badge(station: s.id, line: s.lineID, symbol: n.symbol, number: n.number, color: n.color, frame: .zero))
            } }
            let plate = Set(served).count > 1
            let columns = badges.count <= 4 ? badges.count : badges.count <= 8 ? (badges.count + 1) / 2 : (badges.count + 2) / 3
            let rows = columns == 0 ? 0 : (badges.count + columns - 1) / columns
            for i in badges.indices {
                badges[i].frame = CGRect(x: (Double(i % columns) - Double(columns) / 2) * 19 + 0.5, y: (Double(i / columns) - Double(rows) / 2) * 23 + 0.5, width: 18, height: 22)
            }
            let through = Double(thick) * Self.pitch / 2 + 3
            let half = badges.isEmpty ? Vec(max(7, through), max(7, through)) : plate ? Vec(max(Double(columns) * 9.5 + 4, through), max(Double(rows) * 11.5 + 4, through)) : Vec(9, 11)
            marks[g] = (half, badges, plate, served)
        }

        // Only places where something happens are laid out; the stops between them share out the track.
        var nodes: Set<Int> = joined.filter { g in
            let n = Array(beside[g] ?? [])
            return n.count != 2 || track[Pair(g, n[0])] != track[Pair(g, n[1])] || cut[g] != nil || marks[g]!.badges.count > 3
        }
        if nodes.isEmpty { nodes.insert(centre) }
        var chains: [[Int]] = [], walked: Set<Pair> = []
        for start in nodes.sorted() { for next in (beside[start] ?? []).sorted() where !walked.contains(Pair(start, next)) {
            var chain = [start, next]; walked.insert(Pair(start, next))
            while !nodes.contains(chain.last!), let on = beside[chain.last!]?.first(where: { $0 != chain[chain.count - 2] }), walked.insert(Pair(chain.last!, on)).inserted { chain.append(on) }
            chains.append(chain)
        } }
        func split(_ chain: [Int], _ parts: Int) -> [[Int]] {
            let n = chain.count - 1
            return (0..<parts).map { i in Array(chain[(n * i / parts)...(n * (i + 1) / parts)]) }
        }
        chains = chains.flatMap { chain in chain.first == chain.last && chain.count > 3 ? split(chain, 3) : split(chain, max(1, (chain.count - 2 + 3) / 4)) }
        var seen: Set<Pair> = []
        chains = chains.sorted { $0.count < $1.count }.flatMap { chain in seen.insert(Pair(chain.first!, chain.last!)).inserted || chain.count < 3 ? [chain] : split(chain, 2) }

        let ids = Array(Set(chains.flatMap { [$0.first!, $0.last!] })).sorted(), index = Dictionary(uniqueKeysWithValues: ids.enumerated().map { ($1, $0) })
        guard let middle = index[centre] ?? ids.indices.min(by: { far(ids[$0], centre) < far(ids[$1], centre) }) else {
            stops = [Stop(group: centre, name: net.name(centre), at: .zero, half: marks[centre]!.half, badges: marks[centre]!.badges, lines: marks[centre]!.lines, isPlate: marks[centre]!.plate,
                          label: Label(anchor: Vec(marks[centre]!.half.x + 6, 0), angle: 0, side: 1, size: Self.measure(net.name(centre), big: true)))]
            lines = marks[centre]!.lines; bounds = CGRect(x: -100, y: -60, width: 300, height: 120)
            return
        }
        var plan = Plan(half: ids.map { marks[$0]!.half / Self.unit }, middle: middle)
        for chain in chains {
            let a = chain.first!, b = chain.last!, p = net.at[a]!, q = net.at[b]!, inside = chain.dropFirst().dropLast()
            let gaps = inside.reduce(0.62) { $0 + max(0.62, marks[$1]!.half.x * 2 / Self.unit + 0.3) }
            let ends = (marks[a]!.half + marks[b]!.half) / Self.unit
            plan.add(index[a]!, index[b]!, want: max(1, gaps + (ends.x + ends.y) / 2 - 0.2), toward: Vec(q.x - p.x, q.y - p.y).unit, lines: track[Pair(chain[0], chain[1])]!, own: own)
        }
        plan.solve()

        // Back to stations and track.
        let orders = Self.orders(plan.edges.map { ($0.a, $0.b, $0.lines) }, net)
        for (i, e) in plan.edges.enumerated() {
            let path = plan.path(i)
            edges.append(Edge(a: chains[i].first!, b: chains[i].last!, path: (plan.isStraight(i) ? [path.0, path.2] : [path.0, path.1, path.2]).map { $0 * Self.unit }, lines: orders[i], thick: Double(net.colors(e.lines)) * Self.pitch))
        }
        func add(_ g: Int, _ p: Vec) {
            let m = marks[g]!
            stops.append(Stop(group: g, name: net.name(g), at: p, half: m.half, badges: m.badges, lines: m.lines, isPlate: m.plate, label: Label(anchor: p, angle: 0, side: 0, size: Self.measure(net.name(g), big: g == centre))))
        }
        for (i, g) in ids.enumerated() { add(g, plan.at[i] * Self.unit) }
        for (chain, e) in zip(chains, edges) where chain.count > 2 {
            func reach(_ g: Int, _ d: Vec) -> Double { let h = marks[g]!.half; return min(h.x / max(abs(d.x), 1e-6), h.y / max(abs(d.y), 1e-6)) }
            let total = zip(e.path, e.path.dropFirst()).reduce(0) { $0 + ($1.1 - $1.0).length }
            let start = reach(e.a, (e.path[1] - e.path[0]).unit) - 7, end = total - reach(e.b, (e.path[e.path.count - 1] - e.path[e.path.count - 2]).unit) + 7
            for (i, g) in chain.dropFirst().dropLast().enumerated() {
                var left = start + (end - start) * Double(i + 1) / Double(chain.count - 1), p = e.path.last!
                for (u, v) in zip(e.path, e.path.dropFirst()) { let l = (v - u).length; if left <= l { p = u + (v - u).unit * left; break }; left -= l }
                add(g, p)
            }
        }

        // Lines that go on: straight ahead if that's free, otherwise the nearest free direction to the real one.
        for (g, links) in cut.sorted(by: { $0.key < $1.key }) {
            let p = stop(g)!.at
            var used = edges.flatMap { e in (e.a == g ? [(e.path[1] - e.path[0]).unit] : []) + (e.b == g ? [(e.path[e.path.count - 2] - e.path.last!).unit] : []) }
            for (line, on) in Dictionary(grouping: links, by: \.line).sorted(by: { $0.key < $1.key }) {
                let q = net.at[on[0].to]!, real = Vec(q.x - net.at[g]!.x, q.y - net.at[g]!.y).unit
                let ahead = edges.first { $0.lines.contains(line) && ($0.a == g || $0.b == g) }.map { $0.a == g ? ($0.path[0] - $0.path[1]).unit : ($0.path.last! - $0.path[$0.path.count - 2]).unit }
                let choices = (0..<8).map { Vec(cos(Double($0) * .pi / 4), sin(Double($0) * .pi / 4)) }.filter { d in !used.contains { $0.dot(d) > 0.9 } }
                guard let d = choices.max(by: { $0.dot(real) + (ahead?.dot($0) ?? 0) < $1.dot(real) + (ahead?.dot($1) ?? 0) }) else { continue }
                let h = marks[g]!.half, edge = min(h.x / max(abs(d.x), 1e-6), h.y / max(abs(d.y), 1e-6))
                used.append(d); stubs.append(Stub(from: p + d * (edge - 4), direction: d, line: line))
            }
        }

        let present = edges.reduce(into: [Int: Int]()) { n, e in for l in e.lines { n[l, default: 0] += 1 } }
        lines = present.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map(\.key)
        placeLabels()
        bounds = stops.reduce(CGRect.null) { box, s in
            let c = cos(s.label.angle), n = sin(s.label.angle), w = abs(c) * s.label.size.width + abs(n) * s.label.size.height, h = abs(n) * s.label.size.width + abs(c) * s.label.size.height, m = s.label.middle
            return box.union(CGRect(x: m.x - w / 2, y: m.y - h / 2, width: w, height: h)).union(CGRect(x: s.at.x - s.half.x, y: s.at.y - s.half.y, width: 2 * s.half.x, height: 2 * s.half.y))
        }
    }

    /// `big`: room for the red plate.
    static func measure(_ name: NameText, big: Bool = false) -> CGSize {
        func size(_ text: String, _ font: String, _ points: Double) -> CGSize {
            NSAttributedString(string: text, attributes: [.font: NSFont(name: font, size: points) ?? .systemFont(ofSize: points)]).size()
        }
        if big { return CGSize(width: max(size(name.romaji, "KohinoorDevanagari-Semibold", 17).width, size(name.kanji, "HiraginoSans-W7", 12).width) + 34, height: 44) }
        return CGSize(width: ceil(max(size(name.romaji, "KohinoorDevanagari-Semibold", 13).width, size(name.kanji, "HiraginoSans-W3", 10).width)) + 2, height: 26)
    }

    /// Lines that run together keep their places from one stretch to the next.
    private static func orders(_ edges: [(a: Int, b: Int, lines: Set<Int>)], _ net: RailNetwork) -> [[Int]] {
        func plain(_ lines: Set<Int>) -> [Int] { lines.sorted { (net.lines[$0]!.sort, $0) < (net.lines[$1]!.sort, $1) } }
        var result = [[Int]?](repeating: nil, count: edges.count)
        for first in edges.indices.sorted(by: { (edges[$1].lines.count, $0) < (edges[$0].lines.count, $1) }) where result[first] == nil {
            result[first] = plain(edges[first].lines)
            var queue = [first]
            while !queue.isEmpty {
                let i = queue.removeFirst()
                for j in edges.indices where result[j] == nil {
                    guard edges[i].lines.intersection(edges[j].lines).count > 1, let node = [edges[i].a, edges[i].b].first(where: { $0 == edges[j].a || $0 == edges[j].b }) else { continue }
                    let arriving = edges[i].b == node ? result[i]! : result[i]!.reversed()
                    let leaving = arriving.filter(edges[j].lines.contains) + plain(edges[j].lines.subtracting(edges[i].lines))
                    result[j] = edges[j].a == node ? leaving : leaving.reversed()
                    queue.append(j)
                }
            }
        }
        return result.map { $0! }
    }
}

// MARK: - Names

extension RailMap {
    private struct Tilted {
        var middle, half: Vec; var angle: Double
        private var axes: [Vec] { [Vec(cos(angle), sin(angle)), Vec(-sin(angle), cos(angle))] }
        func meets(_ o: Tilted) -> Bool {
            let d = o.middle - middle, all = axes + o.axes
            return all.allSatisfy { axis in abs(d.dot(axis)) < reach(axis) + o.reach(axis) }
        }
        private func reach(_ axis: Vec) -> Double { let a = axes; return half.x * abs(a[0].dot(axis)) + half.y * abs(a[1].dot(axis)) }
        func meets(_ a: Vec, _ b: Vec, _ width: Double) -> Bool {
            let x = axes, p = Vec((a - middle).dot(x[0]), (a - middle).dot(x[1])), q = Vec((b - middle).dot(x[0]), (b - middle).dot(x[1])), h = half + Vec(width, width), d = q - p
            var from = 0.0, to = 1.0
            for (s, v, m) in [(p.x, d.x, h.x), (p.y, d.y, h.y)] {
                if abs(v) < 1e-9 { if abs(s) > m { return false } } else { let u = (-m - s) / v, w = (m - s) / v; from = max(from, min(u, w)); to = min(to, max(u, w)) }
            }
            return from < to
        }
    }

    /// Twelve places for every name; the ones that cover the least win.
    private mutating func placeLabels() {
        var segments: [(Vec, Vec, Double)] = stubs.map { ($0.from, $0.from + $0.direction * 36, 3) }
        for e in edges { for (a, b) in zip(e.path, e.path.dropFirst()) { segments.append((a, b, e.thick / 2 + 1)) } }
        let marks = stops.map { Tilted(middle: $0.at, half: $0.half, angle: 0) }
        var choices: [[(label: Label, box: Tilted, cost: Double)]] = []
        for (i, s) in stops.enumerated() {
            // Which way the track runs here.
            var along = [0.0, 0, 0, 0]
            for (a, b, w) in segments where marks[i].meets(a, b, 0.5) { along[(Int((atan2(b.y - a.y, b.x - a.x) / (.pi / 4)).rounded()) + 8) % 4] += w }
            let level = along[0], falling = along[1], upright = along[2], rising = along[3], sum = max(along.reduce(0, +), 1), h = s.half, q = Double.pi / 4
            let beside: Double = level * 3 + (falling + rising) * 0.3
            let above: Double = upright * 3 + falling + rising + level * 0.5
            let up: Double = rising * 3 + upright * 1.2 + sum * 0.2, down: Double = falling * 3 + upright * 1.2 + sum * 0.45
            let corner: Double = level * 0.6 + upright * 0.5 + (falling + rising) * 0.6, lift = s.label.size.height / 2 - 6
            let options: [(Vec, Double, Int, Double)] = [
                (Vec(h.x + 5, 0), 0, 1, beside), (Vec(-h.x - 5, 0), 0, -1, beside + sum * 0.15),
                (Vec(0, -h.y - 2 - s.label.size.height / 2), 0, 0, above), (Vec(0, h.y + 2 + s.label.size.height / 2), 0, 0, above + sum * 0.05),
                (Vec(4, -h.y - 7), -q, 1, up), (Vec(-4, h.y + 7), -q, -1, up + sum * 0.1),
                (Vec(4, h.y + 7), q, 1, down), (Vec(-4, -h.y - 7), q, -1, down + sum * 0.05),
                // Level, off a corner: clear of a track that runs straight through.
                (Vec(h.x + 4, -h.y - lift), 0, 1, corner), (Vec(h.x + 4, h.y + lift), 0, 1, corner + sum * 0.05),
                (Vec(-h.x - 4, -h.y - lift), 0, -1, corner + sum * 0.1), (Vec(-h.x - 4, h.y + lift), 0, -1, corner + sum * 0.15),
            ]
            choices.append(options.map { offset, angle, side, taste in
                let l = Label(anchor: s.at + offset, angle: angle, side: side, size: s.label.size)
                let box = Tilted(middle: l.middle, half: Vec(l.size.width / 2, l.size.height / 2 - 1), angle: angle)
                var cost = taste / sum
                for (a, b, w) in segments where box.meets(a, b, w) { cost += 3 }
                for j in marks.indices where j != i && box.meets(marks[j]) { cost += 6 }
                return (l, box, cost)
            })
        }
        var picked = choices.map { c in c.indices.min { c[$0].cost < c[$1].cost }! }
        for _ in 0..<6 {
            var moved = false
            for i in stops.indices {
                func cost(_ k: Int) -> Double {
                    var sum = choices[i][k].cost
                    for j in stops.indices where j != i && choices[i][k].box.meets(choices[j][picked[j]].box) { sum += 8 }
                    return sum
                }
                let best = choices[i].indices.min { cost($0) < cost($1) }!
                if best != picked[i], cost(best) < cost(picked[i]) - 1e-6 { picked[i] = best; moved = true }
            }
            if !moved { break }
        }
        for i in stops.indices { stops[i].label = choices[i][picked[i]].label }
    }
}

// MARK: - Straightening out

/// Places stations on a grid so that lines run level, upright or diagonal, with few bends and crossings.
private struct Plan {
    struct Edge { var a, b: Int; var want: Double; var toward: Vec; var lines: Set<Int>; var weight: Double; var diagonalFirst = true }
    typealias Path = (Vec, Vec, Vec)
    var at: [Vec]
    var half: [Vec]
    var middle: Int
    var edges: [Edge] = []
    private var touching: [[Int]]
    private var paths: [Path] = []

    init(half: [Vec], middle: Int) { self.half = half; self.middle = middle; at = Array(repeating: .zero, count: half.count); touching = Array(repeating: [], count: half.count) }

    mutating func add(_ a: Int, _ b: Int, want: Double, toward: Vec, lines: Set<Int>, own: Int) {
        touching[a].append(edges.count)
        if a != b { touching[b].append(edges.count) }
        edges.append(Edge(a: a, b: b, want: want, toward: toward, lines: lines, weight: lines.contains(own) ? 1.6 : 1))
    }

    func path(_ i: Int) -> Path { paths[i] }
    func isStraight(_ i: Int) -> Bool { let p = paths[i]; return abs((p.1 - p.0).cross(p.2 - p.0)) < 1e-6 }

    private func route(_ e: Edge) -> Path {
        let a = at[e.a], b = at[e.b], d = b - a, short = min(abs(d.x), abs(d.y))
        if short < 1e-9 || abs(abs(d.x) - abs(d.y)) < 1e-9 { return (a, (a + b) / 2, b) }
        let slant = Vec(d.x < 0 ? -short : short, d.y < 0 ? -short : short)
        return (a, e.diagonalFirst ? a + slant : b - slant, b)
    }

    mutating func solve() {
        // Every stretch pulls towards its real direction and the length its stops need.
        for round in 0..<600 {
            for i in at.indices where i != middle && !touching[i].isEmpty {
                var sum = Vec.zero
                for j in touching[i] {
                    let e = edges[j], angle = (atan2(e.toward.y, e.toward.x) / (.pi / 4)).rounded() * .pi / 4
                    let step = (round < 300 ? e.toward : Vec(cos(angle), sin(angle))) * e.want
                    sum += e.a == i ? at[e.b] - step : at[e.a] + step
                }
                at[i] = sum / Double(touching[i].count)
            }
        }
        var used: Set<Vec> = []
        for i in at.indices.sorted(by: { ((at[$0] - at[middle]).length, $0) < ((at[$1] - at[middle]).length, $1) }) {
            let p = at[i], x = p.x.rounded(), y = p.y.rounded()
            let spots = (-5...5).flatMap { dx in (-5...5).map { Vec(x + Double(dx), y + Double($0)) } }.filter { !used.contains($0) }
            at[i] = spots.min { ($0 - p).length < ($1 - p).length } ?? Vec(x + 6, y)
            used.insert(at[i])
        }
        paths = edges.map(route)

        for reach in [3, 3, 2, 2, 2, 1, 1, 1, 1, 1] {
            var better = false
            for i in at.indices {
                let start = at[i], mine = touching[i]
                var least = cost(mine, [i]) - 1e-6, best = start
                for dx in -reach...reach { for dy in -reach...reach where dx != 0 || dy != 0 {
                    at[i] = start + Vec(Double(dx), Double(dy))
                    for j in mine { paths[j] = route(edges[j]) }
                    let c = cost(mine, [i])
                    if c < least { least = c; best = at[i] }
                } }
                at[i] = best
                for j in mine { paths[j] = route(edges[j]) }
                if best != start { better = true }
            }
            for j in edges.indices where !isStraight(j) {
                let before = cost([j], [])
                edges[j].diagonalFirst.toggle(); paths[j] = route(edges[j])
                if cost([j], []) < before - 1e-6 { better = true } else { edges[j].diagonalFirst.toggle(); paths[j] = route(edges[j]) }
            }
            // Open up or close a whole row or column.
            for upright in [false, true] {
                for cut in Set(at.map { upright ? $0.y : $0.x }).sorted() {
                    for by in [-1.0, 1] {
                        let before = cost(Array(edges.indices), Array(at.indices)), old = (at, paths)
                        for i in at.indices where (upright ? at[i].y : at[i].x) >= cut { at[i] += upright ? Vec(0, by) : Vec(by, 0) }
                        paths = edges.map(route)
                        if cost(Array(edges.indices), Array(at.indices)) < before - 1e-6 { better = true } else { (at, paths) = old }
                    }
                }
            }
            if !better, reach == 1 { break }
        }
    }

    // MARK: What makes a bad map

    /// Everything that involves these stretches or stations.
    private func cost(_ some: [Int], _ nodes: [Int]) -> Double {
        var sum = 0.0, mine = [Bool](repeating: false, count: edges.count), ends: Set<Int> = []
        for i in some { mine[i] = true; ends.insert(edges[i].a); ends.insert(edges[i].b) }
        for i in some {
            let e = edges[i], p = paths[i], length = (p.1 - p.0).length + (p.2 - p.1).length, off = length - e.want
            sum += off < 0 ? off * off * 9 : off * off * 0.5 + off * 0.3
            if !isStraight(i) { sum += 1.3 * e.weight }
            let turn = acos(min(1, max(-1, (p.2 - p.0).unit.dot(e.toward)))) / (.pi / 4)
            sum += turn * turn * 0.9
            for j in edges.indices where j != i && (!mine[j] || j > i) { sum += clash(i, j) }
            for n in at.indices where n != e.a && n != e.b { sum += crowd(n, i) }
        }
        for n in nodes {
            for j in edges.indices where !mine[j] && edges[j].a != n && edges[j].b != n { sum += crowd(n, j) }
            for m in at.indices where m != n && (!nodes.contains(m) || m > n) {
                let d = at[m] - at[n], need = half[m] + half[n] + Vec(0.35, 0.35)
                if abs(d.x) < need.x, abs(d.y) < need.y { sum += 14 }
                if d.length < 0.9 { sum += 20 }
            }
        }
        for n in ends { sum += bends(n) }
        return sum
    }

    private func leaving(_ i: Int, _ n: Int) -> Vec { let p = paths[i]; return edges[i].a == n ? (p.1 - p.0).unit : (p.1 - p.2).unit }

    /// Lines should run straight through their stations.
    private func bends(_ n: Int) -> Double {
        var sum = 0.0
        let t = touching[n]
        for x in t.indices { for y in t.indices where y > x {
            let common = edges[t[x]].lines.intersection(edges[t[y]].lines).count
            guard common > 0 else { continue }
            let d = leaving(t[x], n).dot(leaving(t[y], n))
            sum += (d < -0.9 ? 0 : d < -0.5 ? 0.7 : d < 0.1 ? 2.2 : 6) * min(edges[t[x]].weight, edges[t[y]].weight) * (common > 1 ? 1.4 : 1)
        } }
        return sum
    }

    private func clash(_ i: Int, _ j: Int) -> Double {
        let e = edges[i], f = edges[j], p = paths[i], q = paths[j]
        var sum = 0.0, shared = false
        for n in [e.a, e.b] where n == f.a || n == f.b { shared = true; if leaving(i, n).dot(leaving(j, n)) > 0.95 { sum += 12 } }
        let low = pointwiseMin(p.0, pointwiseMin(p.1, p.2)), high = pointwiseMax(p.0, pointwiseMax(p.1, p.2))
        let low2 = pointwiseMin(q.0, pointwiseMin(q.1, q.2)), high2 = pointwiseMax(q.0, pointwiseMax(q.1, q.2))
        if low.x > high2.x + 0.5 || low2.x > high.x + 0.5 || low.y > high2.y + 0.5 || low2.y > high.y + 0.5 { return sum }
        for (a, b) in [(p.0, p.1), (p.1, p.2)] { for (c, d) in [(q.0, q.1), (q.1, q.2)] {
            let s1 = (b - a).cross(c - a), s2 = (b - a).cross(d - a), s3 = (d - c).cross(a - c), s4 = (d - c).cross(b - c)
            if s1 * s2 < -1e-9, s3 * s4 < -1e-9 { sum += 4 }
        } }
        if !shared { for x in [p.0, p.1, p.2] where away(x, q) < 0.4 { sum += 5 }; if away(q.1, p) < 0.4 { sum += 5 } }
        return sum
    }

    private func away(_ x: Vec, _ p: Path) -> Double {
        func from(_ a: Vec, _ b: Vec) -> Double { let d = b - a, l = d.dot(d); return l < 1e-12 ? (x - a).length : (x - a - d * min(1, max(0, (x - a).dot(d) / l))).length }
        return min(from(p.0, p.1), from(p.1, p.2))
    }
    private func crowd(_ n: Int, _ i: Int) -> Double {
        let need = 0.5 + (half[n].x + half[n].y) / 2, d = away(at[n], paths[i])
        return d < need ? 6 * (1 + need - d) : 0
    }
}
