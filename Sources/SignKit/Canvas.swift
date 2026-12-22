import CoreGraphics
import Foundation

enum Side: CaseIterable {
    case left, right
    var region: SignRegion { self == .left ? .left : .right }
}

/// Layout engine. Units: 1 = the sign's height, so the sign is `W` wide and 1 tall. Origin top-left, y down.
///
/// Everything placed becomes an obstacle; text placed later makes itself narrower to stay clear of it. So templates place
/// fixed things first and never need to work out collisions themselves.
struct Canvas {
    let design: SignDesign
    let W: Double
    let long: Bool
    var elements: [SignElement] = []
    var inks: [SignArtwork.Ink] = []
    var warnings: [SignWarning] = []
    var arrowSides: Set<SignRegion> = []
    private(set) var obstacles: [CGRect] = []
    private var small: [String] = []
    private var missing: [String] = []

    /// Text of the big slot and the two others, in the order kanji, kana, romaji. Repeats are blanked.
    /// Regions follow the field, not the slot: `.name` is always the kanji field.
    let lead: (text: String, region: SignRegion)
    let second: (text: String, region: SignRegion)
    let third: (text: String, region: SignRegion)

    init(_ design: SignDesign) {
        var d = design
        d.name = d.name.clean
        d.left = d.left.prefix(2).map { Neighbor(name: $0.name.clean, number: $0.number) }.filter { !$0.name.isEmpty }
        d.right = d.right.prefix(2).map { Neighbor(name: $0.name.clean, number: $0.number) }.filter { !$0.name.isEmpty }
        d.lineName = d.lineName.clean
        d.locality = d.locality.clean
        self.design = d
        W = d.size.width / d.size.height
        long = d.size.format == .long

        var scripts: [(script: LeadScript, text: String, region: SignRegion)] = [
            (.kanji, d.name.kanji, .name), (.kana, d.name.kana, .kana), (.romaji, d.name.romaji, .romaji),
        ]
        let wanted = scripts.firstIndex { $0.script == d.lead && !$0.text.isEmpty } ?? scripts.firstIndex { !$0.text.isEmpty } ?? 0
        let big = scripts.remove(at: wanted)
        for i in scripts.indices {
            let seen = [big.text] + scripts[..<i].map(\.text)
            if seen.contains(where: { $0.compare(scripts[i].text, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }) { scripts[i].text = "" }
        }
        lead = (big.text, big.region)
        second = (scripts[0].text, scripts[0].region)
        third = (scripts[1].text, scripts[1].region)
    }

    // MARK: Shorthand

    var bg: RGB { design.palette.background }
    var ink: RGB { design.palette.text }
    var band: RGB { design.palette.band }
    var onBand: RGB { design.palette.bandText }
    var accent: RGB { design.palette.accent }

    /// Magnet value, long-sign value.
    func v(_ magnet: Double, _ longSign: Double) -> Double { long ? longSign : magnet }
    /// Outer margin.
    var m: Double { long ? min(0.045 * W, 0.17) : min(0.06 * W, 0.1) }

    func neighbours(_ side: Side) -> [Neighbor] { side == .left ? design.left : design.right }
    func isLive(_ side: Side) -> Bool {
        !neighbours(side).isEmpty && (design.arrows == .both || design.arrows == (side == .left ? .left : .right))
    }
    var number: StationNumber? {
        guard design.showsNumber, let n = design.number, !(n.symbol + n.number).trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        return n
    }

    // MARK: Shapes

    static let overflow = 1.5   // how far edge colours run past the trim

    mutating func fill(_ path: CGPath, _ color: RGB, evenOdd: Bool = false) { elements.append(.fill(path, color, evenOdd: evenOdd)) }

    /// Horizontal band; nil edges run off the sign.
    mutating func bar(_ y0: Double, _ y1: Double, _ color: RGB, from x0: Double? = nil, to x1: Double? = nil) {
        let o = Self.overflow
        let left = x0 ?? -o, right = x1 ?? W + o, top = y0 <= 0 ? -o : y0, bottom = y1 >= 1 ? 1 + o : y1
        fill(CGPath(rect: CGRect(x: left, y: top, width: right - left, height: bottom - top), transform: nil), color)
    }
    mutating func background(_ color: RGB? = nil) { bar(0, 1, color ?? bg) }

    mutating func polygon(_ points: [(Double, Double)], _ color: RGB) { fill(Shapes.polygon(points), color) }
    mutating func disc(_ x: Double, _ y: Double, d: Double, _ color: RGB) {
        fill(CGPath(ellipseIn: CGRect(x: x - d / 2, y: y - d / 2, width: d, height: d), transform: nil), color)
    }

    mutating func block(_ rect: CGRect) { obstacles.append(rect) }

    /// Mirrors x for the right side.
    func x(_ side: Side, _ inset: Double) -> Double { side == .left ? inset : W - inset }

    /// Arrow on every live side, its outer end `inset` from the edge.
    mutating func arrows(_ kind: Shapes.Arrow, y: Double, inset: Double, w: Double, h: Double, _ color: RGB, outline: RGB? = nil) {
        for side in Side.allCases where isLive(side) { arrow(kind, side, x0: x(side, inset), y: y, w: w, h: h, color, outline: outline) }
    }

    /// `x0` is the arrow's outer end (its tip).
    mutating func arrow(_ kind: Shapes.Arrow, _ side: Side, x0: Double, y: Double, w: Double, h: Double, _ color: RGB, outline: RGB? = nil) {
        let rect = CGRect(x: side == .left ? x0 : x0 - w, y: y - h / 2, width: w, height: h)
        let path = Shapes.arrow(kind, in: rect, pointing: side)
        if let outline { fill(Shapes.grown(path, by: h * 0.085), outline) }
        fill(path, color)
        arrowSides.insert(side.region)
        block(rect)
    }

    // MARK: Text

    func shape(_ line: Line, width: Double = .infinity, scale: Double = 1) -> Run? {
        Typography.shape(line, fonts: design.fonts, width: width, scale: scale)
    }

    mutating func emit(_ run: Run, _ line: Line, x: Double, y: Double, blocks: Bool = true) {
        var t = CGAffineTransform(translationX: x, y: y)
        fill(run.path.copy(using: &t) ?? run.path, line.color)
        let box = CGRect(x: x, y: y + run.top, width: run.width, height: run.bottom - run.top)
        inks.append(.init(region: line.region, text: line.text, bounds: box))
        if blocks { block(box) }
        // 6 pt type: about 1.9 mm of ink for kanji, 1.5 mm for capitals.
        if run.size * design.size.height < (run.cjk ? 1.9 : 1.48) { small.append(line.text) }
        if run.missing { missing.append(line.text) }
    }

    /// The free stretch around `anchor` inside x0...x1, for something occupying y0...y1.
    func free(_ y0: Double, _ y1: Double, anchor: Double, _ x0: Double, _ x1: Double, gap: Double = 0.05) -> (Double, Double) {
        var a = x0, b = x1
        for o in obstacles where o.minY < y1 + 0.018 && o.maxY > y0 - 0.018 && o.minX < x1 + gap && o.maxX > x0 - gap {
            if o.midX < anchor { a = max(a, o.maxX + gap) } else { b = min(b, o.minX - gap) }
        }
        return (a, b)
    }

    enum Align { case left, center, right }

    /// Shapes a line so it clears everything already placed. Centred text stays on its anchor: it gets narrower, never slides.
    func fit(_ line: Line, align: Align, anchor: Double, _ x0: Double, _ x1: Double, scale: Double = 1) -> (run: Run, x: Double)? {
        func attempt(_ a: Double, _ b: Double) -> (run: Run, x: Double)? {
            switch align {
            case .left: shape(line, width: b - a, scale: scale).map { ($0, a) }
            case .right: shape(line, width: b - a, scale: scale).map { ($0, b - $0.width) }
            case .center: shape(line, width: 2 * max(0.05, min(anchor - a, b - anchor)), scale: scale).map { ($0, anchor - $0.width / 2) }
            }
        }
        guard let first = attempt(x0, x1) else { return nil }
        let anchorX = align == .left ? x0 : align == .right ? x1 : min(max(anchor, x0), x1)
        var (a, b) = free(line.y + first.run.top, line.y + first.run.bottom, anchor: anchorX, x0, x1)
        // Aligned text starts exactly where the template says unless something really is in the way.
        if align == .left, a <= x0 + 0.05 { a = x0 }
        if align == .right, b >= x1 - 0.05 { b = x1 }
        if first.x >= a - 1e-6 && first.x + first.run.width <= b + 1e-6 { return first }
        return attempt(a, b)
    }

    /// A single centred, left- or right-aligned line, kept inside `area` vertically.
    @discardableResult
    mutating func put(_ line: Line, align: Align = .center, at anchor: Double? = nil, from x0: Double? = nil, to x1: Double? = nil,
                      area: ClosedRange<Double> = 0.03...0.97, blocks: Bool = true) -> CGRect? {
        let anchor = anchor ?? W / 2
        guard let (run, x) = fit(line, align: align, anchor: anchor, x0 ?? m, x1 ?? W - m) else { return nil }
        let y = min(max(line.y, area.lowerBound - run.top), max(area.upperBound - run.bottom, area.lowerBound - run.top))
        emit(run, line, x: x, y: y, blocks: blocks)
        return inks.last?.bounds
    }

    /// Draws a line only if it fits between what is already there without shrinking.
    mutating func putIfRoom(_ line: Line, gap: Double = 0.08) {
        guard let natural = shape(line) else { return }
        let (a, b) = free(line.y + natural.top, line.y + natural.bottom, anchor: W / 2, m, W - m, gap: gap)
        let half = min(W / 2 - a, b - W / 2)
        guard half > 0, let run = shape(line, width: 2 * half), run.shrink == 1, run.condense > 0.8 else { return }
        emit(run, line, x: (W - run.width) / 2, y: line.y)
    }

    // MARK: Name block

    struct Row {
        var parts: [Line]
        var divider: RGB?
        static func line(_ l: Line) -> Row { Row(parts: [l]) }
        static func pair(_ a: Line, _ b: Line, divider: RGB? = nil) -> Row { Row(parts: [a, b], divider: divider) }
    }

    /// A number badge level with the name. The two are centred together as one group.
    struct BadgeSlot {
        var side: Side = .left
        var size: Double
        var ringStroke = 0.16
        /// The operator's wide signs centre the name alone. That is only done while the badge doesn't tip the sign over.
        var nameCentredWhenLong = false
        /// JR East's black box with the three-letter code; `size` is then the height of the box.
        var wrapped = false
        /// Centre of the badge below the centre of the name.
        var drop = 0.0
        var backdrop: RGB?
    }

    /// A name block, worked out but not drawn yet.
    private struct Block {
        var texts: [(run: Run, line: Line, x: Double, y: Double)] = []
        var badge: (rect: CGRect, size: Double)?
        var divider: (rect: CGRect, color: RGB)?
        var leadBox: CGRect?
        var score = 1.0
    }

    /// Stacks the lead name with its companion lines, all on the sign's axis. Rows without text give up their place and the rest
    /// closes up and re-centres. Next to something in a corner the block gets narrower or moves below it, whichever keeps it larger.
    @discardableResult
    mutating func stack(_ given: [Row], area: ClosedRange<Double>, badge: BadgeSlot? = nil, from left: Double? = nil, to right: Double? = nil) -> CGRect? {
        let air = Typography.isCJK(lead.text) || number != nil ? 0 : 0.04   // Latin names shouldn't run margin to margin
        let inset = max(left ?? m, W - (right ?? W - m), 0.05 * W) + air
        var kept = closedUp(given, width: W - 2 * inset)
        guard !kept.isEmpty else { return nil }
        let middle = (area.lowerBound + area.upperBound) / 2
        // A name all by itself moves towards the middle of its panel.
        if kept.count == 1, given.count > 1 { for j in kept[0].parts.indices { kept[0].parts[j].y = (kept[0].parts[j].y + middle) / 2 } }
        let corners = obstacles.filter { $0.maxY < middle && $0.maxX > inset && $0.minX < W - inset }
        let starts: [Double] = [area.lowerBound] + corners.map { Double($0.maxY) + 0.028 }.filter { $0 > area.lowerBound }
        var best: Block?
        for start in starts {
            // The tall code badge may reach down beside the second line, if that is short enough.
            for reaching in badge?.wrapped ?? false ? [true, false] : [false] {
                guard let block = layout(kept, area: start...area.upperBound, badge: badge, reaching: reaching, inset: inset) else { continue }
                if block.score > (best?.score ?? 0) * 1.04 { best = block }
            }
        }
        guard let best else { return nil }
        if let badge, let number, let spot = best.badge {
            drawBadge(number, x: spot.rect.midX, y: spot.rect.midY, size: spot.size, ringStroke: badge.ringStroke, region: .number, on: badge.backdrop, wrapped: badge.wrapped)
        }
        for t in best.texts { emit(t.run, t.line, x: t.x, y: t.y) }
        if let d = best.divider { fill(CGPath(rect: d.rect, transform: nil), d.color) }
        return best.leadBox
    }

    /// The rows that have text, closed up around missing ones. Two long names don't share a line; they get one each.
    private func closedUp(_ given: [Row], width: Double) -> [Row] {
        let rows = given.flatMap { row -> [Row] in
            guard row.parts.count == 2, case let widths = row.parts.compactMap({ shape($0)?.width }), widths.count == 2,
                  widths[0] + widths[1] > 1.25 * width else { return [row] }
            return zip(row.parts, [-1.0, 1.0]).map { part, sign in
                var p = part
                p.h *= 0.85; p.cap *= 0.85; p.y += sign * p.h * 0.72
                return .line(p)
            }
        }
        func extent(_ row: Row) -> (Double, Double) {
            let half = (row.parts.map { Typography.isCJK($0.text) || $0.text.isEmpty ? $0.h : $0.cap }.max() ?? 0) / 2
            return (row.parts[0].y - half, row.parts[0].y + half)
        }
        let span = (rows.map { extent($0).0 }.min() ?? 0, rows.map { extent($0).1 }.max() ?? 1)
        var kept: [Row] = []
        var gaps: [Double] = []
        var pending = 0.0
        for (i, row) in rows.enumerated() {
            var r = row
            r.parts.removeAll { $0.text.isEmpty }
            if i > 0 { pending = max(pending, extent(rows[i]).0 - extent(rows[i - 1]).1) }
            if r.parts.isEmpty { continue }
            if !kept.isEmpty { gaps.append(pending) }
            pending = 0
            kept.append(r)
        }
        guard !kept.isEmpty, kept.count < rows.count else { return kept }
        let grow = kept.count == 1 ? 1.15 : 1.06
        for i in kept.indices { for j in kept[i].parts.indices { kept[i].parts[j].h *= grow; kept[i].parts[j].cap *= grow } }
        let heights = kept.map { extent($0).1 - extent($0).0 }
        var y = (span.0 + span.1 - heights.reduce(0, +) - gaps.reduce(0, +)) / 2
        for i in kept.indices {
            for j in kept[i].parts.indices { kept[i].parts[j].y = y + heights[i] / 2 }
            y += heights[i] + (i < gaps.count ? gaps[i] : 0)
        }
        return kept
    }

    /// Room to both sides of the axis for something occupying y0...y1. The block stays inside `area`, so nothing outside can be in the way.
    private func halfRoom(_ y0: Double, _ y1: Double, inset: Double, area: ClosedRange<Double>, also extra: CGRect? = nil) -> Double {
        var half = W / 2 - inset
        for o in obstacles + (extra.map { [$0] } ?? []) where o.maxY > area.lowerBound && o.minY < area.upperBound && o.minY < y1 + 0.018 && o.maxY > y0 - 0.018 {
            half = min(half, (o.midX < W / 2 ? W / 2 - o.maxX : o.minX - W / 2) - 0.05)
        }
        return half
    }

    private func layout(_ rows: [Row], area: ClosedRange<Double>, badge: BadgeSlot?, reaching: Bool, inset: Double) -> Block? {
        var block = Block(), tops: [Double] = [], bottoms: [Double] = []
        for row in rows {
            let runs = row.parts.compactMap { shape($0, width: W - 2 * inset) }
            guard let top = runs.map(\.top).min(), let bottom = runs.map(\.bottom).max() else { return nil }
            tops.append(top); bottoms.append(bottom)
        }
        var wanted = rows.map { $0.parts[0].y }
        var (ys, scale) = settle(wanted, tops: tops, bottoms: bottoms, area: area)
        let main = rows.firstIndex { $0.parts[0].weight == .lead }
        if let i = main {
            var line = rows[i].parts[0]
            let natural = (tops[i], bottoms[i]), home = wanted
            let slot = badge.flatMap { b in number.map { (b, b.wrapped ? CGSize(width: b.size * Badge.codeAspect, height: b.size) : Badge.size($0, height: b.size)) } }
            var placed: (run: Run, x: Double, badge: CGRect?)?
            for _ in 0..<6 {
                placed = group(line, y: ys[i], slot: slot, scale: scale, inset: inset, area: area)
                guard let placed else { return nil }
                if placed.run.lines == 2 { line.wraps = .always }   // settled, or the loop could go back and forth
                // A name that became smaller, or two lines, needs new places for all rows; the others stay as close as they were.
                var top = placed.run.top / scale, bottom = placed.run.bottom / scale
                wanted = home.enumerated().map { j, y in j < i ? y + (top - natural.0) * 0.8 : j > i ? y + (bottom - natural.1) * 0.8 : y }
                if let r = placed.badge, !reaching { top = min(top, (r.minY - ys[i]) / scale); bottom = max(bottom, (r.maxY - ys[i]) / scale) }
                if abs(top - tops[i]) < 0.002, abs(bottom - bottoms[i]) < 0.002 { break }
                tops[i] = top; bottoms[i] = bottom
                (ys, scale) = settle(wanted, tops: tops, bottoms: bottoms, area: area)
            }
            guard let placed = group(line, y: ys[i], slot: slot, scale: scale, inset: inset, area: area) else { return nil }
            block.texts.append((placed.run, line, placed.x, ys[i]))
            block.badge = placed.badge.map { ($0, $0.height) }
            block.leadBox = CGRect(x: placed.x, y: ys[i] + placed.run.top, width: placed.run.width, height: placed.run.bottom - placed.run.top)
            block.score = placed.run.size / (placed.run.cjk ? line.h : line.cap) * placed.run.condense.squareRoot()
        }
        var least = 1.0
        for (i, row) in rows.enumerated() where i != main {
            let runs = row.parts.compactMap { shape($0, scale: scale) }
            guard runs.count == row.parts.count, let top = runs.map(\.top).min(), let bottom = runs.map(\.bottom).max() else { continue }
            let y = ys[i], half = halfRoom(y + top, y + bottom, inset: inset, area: area, also: block.badge?.rect), room = 2 * max(half, 0.08)
            if half < 0.08 { least = 0.01 }   // something stands on the axis: no place for this row
            let first = row.parts[0]
            if runs.count == 1 {
                guard let run = shape(first, width: room, scale: scale) else { continue }
                block.texts.append((run, first, (W - run.width) / 2, y))
                least = min(least, run.shrink * scale)
                continue
            }
            let last = row.parts[1], total = runs[0].width + runs[1].width, gap = max(first.h, 0.05) * (row.divider == nil ? 0.95 : 1.1)
            if first.justify, block.badge == nil, let name = block.leadBox, total + gap <= name.width, name.width - total < 0.27 {
                block.texts.append((runs[0], first, name.minX, y))
                block.texts.append((runs[1], last, name.maxX - runs[1].width, y))
                continue
            }
            let share = max(0.2, min(0.8, runs[0].width / total)), free = room - gap
            guard free > 0, let a = total <= free ? runs[0] : shape(first, width: free * share, scale: scale),
                  let b = total <= free ? runs[1] : shape(last, width: free * (1 - share), scale: scale) else { continue }
            let x = (W - a.width - gap - b.width) / 2
            block.texts.append((a, first, x, y))
            block.texts.append((b, last, x + a.width + gap, y))
            least = min(least, a.shrink * scale, b.shrink * scale)
            if let color = row.divider {
                let w = 0.014
                block.divider = (CGRect(x: x + a.width + (gap - w) / 2, y: y - first.h * 0.6, width: w, height: first.h * 1.2), color)
            }
        }
        block.score *= least.squareRoot()
        return block
    }

    /// The name and the badge beside it, centred together. What doesn't fit is condensed, then both get smaller, or the name takes two lines.
    private func group(_ line: Line, y: Double, slot: (BadgeSlot, CGSize)?, scale: Double, inset: Double, area: ClosedRange<Double>) -> (run: Run, x: Double, badge: CGRect?)? {
        guard let natural = shape(line, scale: scale) else { return nil }
        guard let (badge, size) = slot else {
            guard let first = shape(line, width: W - 2 * inset, scale: scale) else { return nil }
            let room = 2 * max(0.08, halfRoom(y + first.top, y + first.bottom, inset: inset, area: area))
            return shape(line, width: room, scale: scale).map { ($0, (W - $0.width) / 2, nil) }
        }
        let gap = v(0.055, 0.09), drop = badge.drop * scale, half = size.height * scale / 2
        let room = 2 * max(0.08, halfRoom(y + min(natural.top, drop - half), y + max(natural.bottom, drop + half), inset: inset, area: area))
        func result(_ run: Run, _ k: Double, onAxis: Bool = false) -> (run: Run, x: Double, badge: CGRect?) {
            let w = size.width * k, g = gap * k, h = size.height * k
            let left = onAxis ? (W - run.width) / 2 - (badge.side == .left ? w + g : 0) : (W - run.width - w - g) / 2
            let x = badge.side == .left ? left + w + g : left
            return (run, x, CGRect(x: badge.side == .left ? left : left + run.width + g, y: y + badge.drop * k - h / 2, width: w, height: h))
        }
        if long, badge.nameCentredWhenLong, (size.width * scale + gap) / 2 <= 0.06 * W,
           let run = shape(line, width: room - 2 * (size.width * scale + gap), scale: scale), run.shrink == 1, run.condense > 0.9 {
            return result(run, scale, onAxis: true)
        }
        let pad = (size.width + gap) * scale
        if let run = shape(line, width: room - pad, scale: scale), run.shrink > 0.97 { return result(run, scale) }
        // Both smaller, in one line ...
        var single = line
        single.wraps = .never
        guard let tight = shape(single, width: 0.001, scale: scale) else { return nil }
        let least = tight.width / max(tight.shrink, 1e-9), k = min(1, room / (pad + least))
        let one = line.wraps == .always ? nil : shape(single, width: room - pad * k, scale: scale * k)
        // ... or the badge as it is and the name in two. That looks better than a tiny badge, even if the letters get a little smaller.
        var double = line
        double.wraps = .always
        if let two = shape(double, width: room - pad, scale: scale), two.lines == 2, two.size > (one?.size ?? 0) * (k < 0.72 ? 0.75 : 0.95) { return result(two, scale) }
        return one.map { result($0, scale * k) }
    }

    private mutating func pair(_ a: Line, _ b: Line, centre: Double, _ x0: Double, _ x1: Double, gap: Double) {
        guard let na = shape(a), let nb = shape(b) else { return }
        let (lo, hi) = free(a.y + min(na.top, nb.top), a.y + max(na.bottom, nb.bottom), anchor: centre, x0, x1)
        let x = min(max(centre - (na.width + gap + nb.width) / 2, lo), hi - na.width - gap - nb.width)
        emit(na, a, x: x, y: a.y)
        emit(nb, b, x: x + na.width + gap, y: b.y)
    }

    /// Moves lines apart until their ink clears, inside `area`; scales them down only if they can't all fit.
    func settle(_ centres: [Double], tops: [Double], bottoms: [Double], area: ClosedRange<Double>, gap: Double = 0.022) -> ([Double], Double) {
        let room = area.upperBound - area.lowerBound, gaps = gap * Double(centres.count - 1)
        let need = zip(tops, bottoms).reduce(0) { $0 + $1.1 - $1.0 }
        let scale = min(1, max(0.1, (room - gaps) / need))
        var y = centres
        var edge = area.lowerBound
        for i in y.indices { y[i] = max(y[i], edge - tops[i] * scale); edge = y[i] + bottoms[i] * scale + gap }
        edge = area.upperBound
        for i in y.indices.reversed() { y[i] = min(y[i], edge - bottoms[i] * scale); edge = y[i] + tops[i] * scale - gap }
        return (y, scale)
    }

    // MARK: Neighbours

    struct NeighbourStyle {
        var script = LeadScript.kana
        var y1: Double, h1: Double
        var y2: Double, cap2: Double
        var area: ClosedRange<Double>
        /// Outer edge of the text, with and without an arrow outside it.
        var inset: Double
        var bareInset: Double?
        var color: RGB
        var weight = Line.Weight.bold
        var caps = false
        var track = 0.02
        var badge = 0.0          // diameter; 0 = none
        var ringStroke = 0.16
        /// Centred in its half instead of aligned to the edge.
        var centred = false
        /// On the long sign, set each of two neighbours on one line if there is room.
        var oneLine = true
        /// How far from the edge the text may reach.
        var reach: Double?
        /// Where a name without a second line goes, if not in the middle.
        var singleY: Double?
        /// Vertical centre of the names; arrows beside them go here.
        var mid: Double { (y1 - h1 / 2 + y2 + cap2 / 2) / 2 }
    }

    /// Both sides in matching type: one size if the two can come close to it, else at most 1.3 times apart.
    mutating func neighbours(_ s: NeighbourStyle) {
        var probe = self
        let sizes = Side.allCases.map { probe.neighbours(s, $0) }
        for (i, side) in Side.allCases.enumerated() {
            let limits = zip(sizes[i], sizes[1 - i]).map { mine, theirs in
                Self.matched(mine, theirs, alike: neighbours(.left).count == neighbours(.right).count)
            }
            neighbours(s, side, limits: limits)
        }
    }

    /// Size for text whose counterpart on the other side fits at `theirs` only; both relative to the layout's full size.
    static func matched(_ mine: Double, _ theirs: Double, alike: Bool = true) -> Double {
        mine <= theirs ? mine : alike && theirs >= 0.75 * mine ? theirs : min(mine, theirs * 1.3)
    }

    /// Returns the size of the smallest first and second lines, relative to the layout's full size.
    @discardableResult
    private mutating func neighbours(_ s: NeighbourStyle, _ side: Side, limits: [Double] = []) -> [Double] {
        var sizes: [Double] = []
        let list = neighbours(side)
        guard !list.isEmpty else { return [] }
        let reach = s.reach ?? (s.centred ? W / 2 - 0.045 : self.reach(s, side))
        let extent = (s.y1 - s.h1 / 2, s.y2 + s.cap2 / 2)
        // Two names a side: each keeps its own two lines close together.
        let height = list.count == 2 ? min(extent.1 - extent.0, s.h1 + s.cap2 * 1.45) : extent.1 - extent.0
        let inset = isLive(side) ? s.inset : s.bareInset ?? m
        // The wide sign often has room to set each of two neighbours on one line, which keeps them readable.
        func slot(_ i: Int) -> ClosedRange<Double> {
            let gap = 0.035, slot = (s.area.upperBound - s.area.lowerBound - gap) / 2, lower = s.area.lowerBound + Double(i) * (slot + gap)
            return lower...(lower + slot)
        }
        func row(_ first: String, _ latin: String, _ area: ClosedRange<Double>) -> (Line, Line) {
            let y = (area.lowerBound + area.upperBound) / 2, h = min(s.h1, (area.upperBound - area.lowerBound) * 0.8)
            return (Line(first, side.region, y: y, h: h, cap: h * 0.8, color: s.color, weight: s.weight, track: s.track),
                    Line(latin, side.region, y: y, h: h * 0.72, cap: h * 0.6, color: s.color, weight: s.weight))
        }
        let oneLine = long && s.oneLine && !s.centred && list.count == 2 && list.indices.allSatisfy { i in
            let (first, latin) = list[i].name.neighbourLines(s.script, caps: s.caps)
            let (a, b) = row(first, latin, slot(i))
            guard !latin.isEmpty, let na = shape(a), let nb = shape(b) else { return false }
            let ring = s.badge > 0 && design.showsNumber ? list[i].number.map { Badge.size($0, height: s.badge * 0.8).width + 0.035 } ?? 0 : 0
            let near = x(side, inset + ring), far = x(side, reach)
            let (lo, hi) = free(a.y - a.h / 2, a.y + a.h / 2, anchor: near, min(near, far), max(near, far), gap: 0.12)
            return na.width + nb.width + a.h * 0.55 < (side == .left ? hi - near : near - lo)
        }
        for (i, neighbour) in list.enumerated() {
            var y0 = extent.0, k = 1.0, area = s.area
            if list.count == 2 {
                area = slot(i)
                let room = area.upperBound - area.lowerBound
                k = min(0.8, room * 0.93 / height)
                y0 = area.lowerBound + (room - height * k) / 2
            }
            var edge = inset
            let badge = s.badge * (list.count == 2 ? 0.8 : 1)
            if badge > 0, design.showsNumber, let number = neighbour.number, !(number.symbol + number.number).isEmpty {
                let size = Badge.size(number, height: min(badge, area.upperBound - area.lowerBound))
                drawBadge(number, x: x(side, edge + size.width / 2), y: y0 + height * k / 2, size: size.height, ringStroke: s.ringStroke, region: side.region)
                edge += size.width + 0.035
            }
            let (first, latin) = neighbour.name.neighbourLines(s.script, caps: s.caps)
            if oneLine {
                let (a, b) = row(first, latin, area)
                let near = x(side, edge)
                pair(a, b, centre: near, side == .left ? near : 0, side == .left ? W : near, gap: a.h * 0.55)
                continue
            }
            var lines: [Line] = []
            let singleHeight = min(height * k, s.h1 * 2.3)
            if latin.isEmpty {
                lines = [Line(first, side.region, y: list.count == 1 ? s.singleY ?? s.mid : y0 + height * k / 2, h: singleHeight * 0.56, cap: singleHeight * 0.44, color: s.color, weight: s.weight, track: s.track)]
            } else {
                lines = [Line(first, side.region, y: y0 + s.h1 * k / 2, h: s.h1 * k, cap: s.h1 * k * 0.85, color: s.color, weight: s.weight, track: s.track),
                         Line(latin, side.region, y: y0 + (height - s.cap2 / 2) * k, h: s.cap2 * 1.2 * k, cap: s.cap2 * k, color: s.color, weight: s.weight)]
            }
            let nominal = lines.map { (h: $0.h / k, cap: $0.cap / k) }
            for j in lines.indices where j < limits.count {
                let small = limits[j] / k
                guard small < 1 else { continue }
                lines[j].h *= small; lines[j].cap *= small
                // Smaller lines also stand closer.
                if list.count == 1 { lines[j].y = y0 + height / 2 + (lines[j].y - y0 - height / 2) * max(small, 0.85) }
            }
            let probes = lines.compactMap { shape($0) }
            guard probes.count == lines.count else { continue }
            let (ys, scale) = settle(lines.map(\.y), tops: probes.map(\.top), bottoms: probes.map(\.bottom), area: area, gap: 0.012)
            let firstInk = inks.count
            defer { for ink in inks[firstInk...] { block(ink.bounds) } }
            for j in lines.indices {
                lines[j].y = ys[j]
                let a = x(side, edge), b = x(side, reach)
                let align: Align = s.centred ? .center : side == .left ? .left : .right
                guard let (run, tx) = fit(lines[j], align: align, anchor: (a + b) / 2, min(a, b), max(a, b), scale: scale) else { continue }
                emit(run, lines[j], x: tx, y: lines[j].y, blocks: false)
                let size = run.size / (run.cjk ? nominal[j].h : nominal[j].cap)
                if j < sizes.count { sizes[j] = min(sizes[j], size) } else { sizes.append(size) }
                // The romaji stays the smaller of the two when a long name had to shrink.
                if j == 0, lines.count == 2, run.shrink < 0.8 { lines[1].h *= run.shrink * 1.25; lines[1].cap *= run.shrink * 1.25 }
            }
        }
        return sizes
    }

    /// How far a side's names may run: half the sign, or more if the other side doesn't need its half. If the two can't both
    /// have full size, they share the room so that both shrink alike.
    private func reach(_ s: NeighbourStyle, _ side: Side) -> Double {
        let other: Side = side == .left ? .right : .left, gap = 0.09
        let mine = textNeed(s, side), theirs = textNeed(s, other)
        let room = W - fixedNeed(s, side) - fixedNeed(s, other) - gap
        if mine + theirs > room, theirs > 0 { return fixedNeed(s, side) + room * mine / (mine + theirs) }
        return max(W / 2 - gap / 2, min(W * 0.72, W - need(s, other) - gap))
    }

    /// Width a side takes at full size, from the edge.
    func need(_ s: NeighbourStyle, _ side: Side) -> Double {
        neighbours(side).isEmpty ? 0 : fixedNeed(s, side) + textNeed(s, side)
    }

    /// Margin, arrow and badge.
    private func fixedNeed(_ s: NeighbourStyle, _ side: Side) -> Double {
        let list = neighbours(side)
        let badge = s.badge > 0 && design.showsNumber ? list.compactMap { $0.number.map { Badge.size($0, height: s.badge).width + 0.035 } }.max() ?? 0 : 0
        return (isLive(side) ? s.inset : s.bareInset ?? m) + badge
    }

    private func textNeed(_ s: NeighbourStyle, _ side: Side) -> Double {
        let list = neighbours(side)
        let widths = list.map { n -> Double in
            let (first, latin) = n.name.neighbourLines(s.script, caps: s.caps)
            let single = min(s.y2 + s.cap2 / 2 - s.y1 + s.h1 / 2, s.h1 * 2.3)
            let lines = latin.isEmpty
                ? [Line(first, side.region, y: 0, h: single * 0.56, cap: single * 0.44, color: s.color, weight: s.weight, track: s.track)]
                : [Line(first, side.region, y: 0, h: s.h1, cap: s.h1 * 0.85, color: s.color, weight: s.weight, track: s.track),
                   Line(latin, side.region, y: 0, h: s.cap2 * 1.2, cap: s.cap2, color: s.color, weight: s.weight)]
            return lines.compactMap { shape($0)?.width }.max() ?? 0
        }
        return (widths.max() ?? 0) * (list.count == 2 ? 0.82 : 1)
    }

    // MARK: Badge and mark

    @discardableResult
    mutating func drawBadge(_ number: StationNumber, x: Double, y: Double, size: Double, ringStroke: Double = 0.16, region: SignRegion,
                            on backdrop: RGB? = nil, wrapped: Bool = false) -> CGRect {
        let centre = CGPoint(x: x, y: y)
        let (shapes, rect) = wrapped ? Badge.codeWrapped(number, centre: centre, height: size)
            : Badge.draw(number, centre: centre, height: size, ringStroke: ringStroke, backdrop: backdrop ?? bg)
        elements += shapes
        inks.append(.init(region: region, text: number.symbol + number.number, bounds: rect))
        block(rect)
        return rect
    }

    /// Operator mark in a box of height `h`; x is its left edge, centre or right edge.
    @discardableResult
    mutating func mark(x: Double, y: Double, h: Double, align: Align = .left, color: RGB? = nil, maxWidth: Double? = nil) -> CGRect? {
        let color = color ?? design.palette.mark
        let limit = maxWidth ?? 0.24 * W
        func origin(_ w: Double) -> Double { align == .left ? x : align == .right ? x - w : x - w / 2 }
        switch design.mark {
        case .none: return nil
        case .jr:
            let w = h * Shapes.jrAspect
            let rect = CGRect(x: origin(w), y: y, width: w, height: h)
            fill(Shapes.jrMonogram(in: rect), color)
            inks.append(.init(region: .mark, text: "JR", bounds: rect))
            block(rect)
            return rect
        case let .text(text):
            let line = Line(text.clean, .mark, y: y + h / 2, h: h * 0.72, cap: h * 0.62, color: color, weight: .lead, track: 0)
            guard let run = shape(line, width: limit) else { return nil }
            emit(run, line, x: origin(run.width), y: line.y)
            return inks.last?.bounds
        case let .image(data):
            guard let image = MarkImage.load(data, heightInMM: h * design.size.height) else {
                warnings.append(SignWarning(message: "The logo file couldn't be read, so it was left out."))
                return nil
            }
            let aspect = Double(image.width) / Double(max(1, image.height))
            let w = min(limit, h * aspect), height = w / aspect
            let rect = CGRect(x: origin(w), y: y + (h - height) / 2, width: w, height: height)
            elements.append(.image(image, rect))
            inks.append(.init(region: .mark, text: "", bounds: rect))
            block(rect)
            return rect
        }
    }

    /// An operator's written name goes on a slim line of its own in the top left corner, the same on every sign, and the station name
    /// begins below it; `y` is the top of its capitals. Logos keep their usual box, `h` high from `top`.
    mutating func nameplate(x: Double? = nil, top: Double, h: Double, y: Double? = nil, color: RGB? = nil) {
        guard case let .text(text) = design.mark else {
            mark(x: x ?? m, y: top, h: h, color: color, maxWidth: 0.22 * W)
            return
        }
        let cap = v(0.043, 0.055), y = y ?? v(0.05, 0.07)
        put(Line(text.clean, .mark, y: y + cap / 2, h: cap * 1.2, cap: cap, color: color ?? design.palette.mark, track: 0), align: .left, from: x ?? m, to: (x ?? m) + v(0.5, 0.35) * W)
    }

    /// Number in the top corner opposite the mark, so the two make a pair. Without a mark there the sign would tip over: then the
    /// badge belongs beside the name, and this returns the slot for it.
    mutating func cornerBadge(_ side: Side = .right, inset: Double? = nil, top: Double, size: Double, ringStroke: Double = 0.16) -> BadgeSlot? {
        guard let number else { return nil }
        let visible = switch design.mark { case .none: false; case .image: true; case let .text(t): !t.clean.isEmpty && design.palette.mark.contrast(bg) > 1.25; case .jr: design.palette.mark.contrast(bg) > 1.25 }
        guard visible else { return BadgeSlot(size: size * 1.2, ringStroke: ringStroke) }
        drawBadge(number, x: x(side, (inset ?? m) + Badge.size(number, height: size).width / 2), y: top + size / 2, size: size, ringStroke: ringStroke, region: .number)
        return nil
    }

    /// The mark, only where it doesn't get in the way of anything.
    mutating func markIfRoom(x: Double, y: Double, h: Double, align: Align = .left, color: RGB? = nil, maxWidth: Double? = nil) {
        var copy = self
        guard let rect = copy.mark(x: x, y: y, h: h, align: align, color: color, maxWidth: maxWidth) else {
            warnings = copy.warnings
            return
        }
        if !obstacles.contains(where: { $0.insetBy(dx: -0.05, dy: -0.02).intersects(rect) }) { self = copy }
    }

    // MARK: Result

    func artwork() -> SignArtwork {
        let s = design.size.height
        var t = CGAffineTransform(scaleX: s, y: s)
        let scaled = elements.map { e -> SignElement in
            switch e {
            case let .fill(path, color, evenOdd): .fill(path.copy(using: &t) ?? path, color, evenOdd: evenOdd)
            case let .image(image, rect): .image(image, rect.applying(t))
            }
        }
        var regions: [SignRegion: CGRect] = [:]
        let mm = inks.map { SignArtwork.Ink(region: $0.region, text: $0.text, bounds: $0.bounds.applying(t)) }
        for ink in mm { regions[ink.region] = regions[ink.region]?.union(ink.bounds) ?? ink.bounds }
        var notes = warnings
        func list(_ items: [String]) -> String {
            var seen: [String] = []
            for i in items where !seen.contains(i) { seen.append(i) }
            return seen.prefix(3).map { "“\($0)”" }.joined(separator: ", ") + (seen.count > 3 ? " and \(seen.count - 3) more" : "")
        }
        if !missing.isEmpty { notes.append(SignWarning(message: "No font on this Mac has every character in \(list(missing)).")) }
        if !small.isEmpty { notes.append(SignWarning(message: "Smaller than 6 pt, so it may not print clearly: \(list(small)).")) }
        return SignArtwork(size: design.size, elements: scaled, regions: regions, warnings: notes, inks: mm, arrowSides: arrowSides)
    }
}

extension String {
    var clean: String {
        components(separatedBy: .controlCharacters.union(.newlines)).joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

extension NameText {
    var clean: NameText { NameText(kanji: kanji.clean, kana: kana.clean, romaji: romaji.clean) }

    /// The wanted script, or the best substitute, and the romaji if that isn't a repeat.
    func neighbourLines(_ script: LeadScript, caps: Bool) -> (String, String) {
        let wanted = switch script { case .kanji: kanji; case .kana: kana; case .romaji: romaji }
        let first = [wanted, kana, kanji, romaji].first { !$0.isEmpty } ?? ""
        let repeated = first.compare(romaji, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        return (first, repeated ? "" : caps ? romaji.uppercased() : romaji)
    }
}
