import CoreGraphics

// Layouts per operator. `v(magnet, long)` picks the value for the format; y and heights are fractions of the sign's height,
// x values are in the same unit, so `0.3 * W` is 30 % of the width. Sources for the numbers: docs/research/sign-styles.md.

extension Canvas {
    // MARK: Building blocks

    func big(_ y: Double, _ h: Double, _ color: RGB? = nil) -> Row {
        .line(Line(lead.text, lead.region, y: y, h: h, color: color ?? ink, weight: .lead, track: nil))
    }
    func secondLine(_ y: Double, _ h: Double, _ color: RGB? = nil, track: Double = 0.12, justify: Bool = false) -> Line {
        Line(second.text, second.region, y: y, h: h, color: color ?? ink, track: track, justify: justify)
    }
    func thirdLine(_ y: Double, cap: Double, _ color: RGB? = nil, caps: Bool = false) -> Line {
        Line(caps ? third.text.uppercased() : third.text, third.region, y: y, h: cap * 1.25, cap: cap, color: color ?? ink)
    }

    /// The name's third script inside a band; the line name takes the place if there is none.
    mutating func caption(_ y0: Double, _ y1: Double, cap: Double, _ color: RGB? = nil, from x0: Double? = nil, to x1: Double? = nil) {
        var line = thirdLine((y0 + y1) / 2, cap: cap, color ?? onBand)
        if line.text.isEmpty {
            line.text = lineTitle
            line.region = .lineName
        }
        let pad = (y1 - y0) * 0.1
        put(line, from: x0, to: x1, area: (y0 + pad)...(y1 - pad))
    }

    /// Line name in the script of the station name.
    var lineTitle: String {
        let n = design.lineName
        let order = Typography.isCJK(lead.text) ? [n.kanji, n.romaji, n.kana] : [n.romaji, n.kanji, n.kana]
        return order.first { !$0.isEmpty } ?? ""
    }

    /// Address in parentheses, between the neighbours, if there's room.
    mutating func locality(_ y: Double, _ h: Double, always: Bool = false) {
        let t = design.locality
        guard !t.isEmpty else { return }
        let line = Line(Typography.isCJK(t) ? "（\(t)）" : "(\(t))", .locality, y: y, h: h, cap: h * 0.75, color: ink, weight: .medium, track: 0.02)
        if always { put(line) } else { putIfRoom(line) }
    }

    /// Band whose live ends are points; other ends are square.
    mutating func pointedBand(_ y0: Double, _ y1: Double, inset: Double, _ color: RGB, depth: Double = 0.5) {
        let mid = (y0 + y1) / 2, d = (y1 - y0) * depth
        let l = isLive(.left) ? d : 0, r = isLive(.right) ? d : 0
        polygon([(inset, mid), (inset + l, y0), (W - inset - r, y0), (W - inset, mid), (W - inset - r, y1), (inset + l, y1)]
            .map { p in p }, color)
        if l == 0 { bar(y0, y1, color, from: inset, to: inset + d) }
        if r == 0 { bar(y0, y1, color, from: W - inset - d, to: W - inset) }
        for side in Side.allCases where isLive(side) { arrowSides.insert(side.region) }
    }

    /// Standard lower part: neighbours under the band, first line and romaji, optional arrows outside them.
    func below(_ script: LeadScript, _ y1: Double, _ h1: Double, _ y2: Double, _ cap2: Double, from top: Double, to bottom: Double = 0.955) -> NeighbourStyle {
        NeighbourStyle(script: script, y1: y1, h1: h1, y2: y2, cap2: cap2, area: top...bottom, inset: m, color: ink)
    }

    // MARK: JR

    private var isJR: Bool { if case .jr = design.mark { true } else { false } }

    mutating func jrWest() {
        background()
        let top = v(0.71, 0.75)
        bar(top, 1, band)
        let badge = v(0.155, 0.2)
        func corner() -> BadgeSlot? { isJR ? cornerBadge(inset: v(0.102, m), top: v(0.063, 0.075), size: badge) : cornerBadge(top: v(0.05, 0.07), size: badge) }
        if long {
            // The mark stands just left of the name if the name leaves room, else in the corner.
            let h = 0.15, w = h * Shapes.jrAspect
            let name = Line(lead.text, lead.region, y: 0.27, h: 0.31, color: ink, weight: .lead, track: nil)
            let half = (shape(name, width: W - 2 * m)?.width ?? 0) / 2
            let x = W / 2 - half - 0.3 - w
            let slot: BadgeSlot?
            if x >= m, isJR, number == nil { mark(x: x, y: 0.125, h: h); slot = nil } else { nameplate(top: 0.075, h: 0.14); slot = corner() }
            stack([big(0.27, 0.31), .pair(secondLine(0.585, 0.155), thirdLine(0.585, cap: 0.13))], area: 0.04...(top - 0.035), badge: slot)
        } else {
            nameplate(x: isJR ? 0.102 : m, top: 0.063, h: 0.089)
            let slot = corner()
            stack([big(0.357, 0.248), .pair(secondLine(0.584, 0.076, track: 0.2, justify: true), thirdLine(0.584, cap: 0.061))], area: 0.04...(top - 0.03), badge: slot)
        }
        arrows(.thin, y: v(0.832, 0.875), inset: v(0.09, m), w: v(0.139, 0.19), h: v(0.097, 0.135), onBand)
        neighbours(NeighbourStyle(y1: v(0.795, 0.832), h1: v(0.062, 0.085), y2: v(0.883, 0.935), cap2: v(0.040, 0.05), area: v(0.728, 0.768)...v(0.968, 0.975),
                                  inset: v(0.251, m + 0.25), bareInset: v(0.09, m), color: onBand, weight: .medium, track: 0.06))
    }

    mutating func jrEast() {
        background()
        let y0 = v(0.52, 0.50), y1 = v(0.71, 0.72), mid = (y0 + y1) / 2, inset = 0.04 * W, h = y1 - y0
        let forked = Side.allCases.contains { neighbours($0).count == 2 }
        // Own romaji and those of the neighbours stand on one baseline. Only if a neighbour's would become unreadable beside the own
        // name do they go on a row below it.
        var ownLine = thirdLine(v(forked ? 0.87 : 0.83, forked ? 0.88 : 0.855), cap: v(0.072, forked ? 0.077 : 0.085)), latinY = 0.0, latinScale = 1.0, twoRows = false
        func latinLine(_ side: Side) -> Line? {
            guard neighbours(side).count == 1, case let latin = neighbours(side)[0].name.neighbourLines(.kanji, caps: false).1, !latin.isEmpty else { return nil }
            return Line(latin, side.region, y: latinY, h: v(0.054, 0.075) * latinScale, cap: v(0.045, 0.06) * latinScale, color: ink)
        }
        func beside() -> Double { W / 2 - (shape(ownLine)?.width ?? 0) / 2 - 0.05 - inset - 0.02 }
        func tightness() -> Double { Side.allCases.compactMap { latinLine($0).flatMap { shape($0, width: max(0.01, beside()))?.shrink } }.min() ?? 1 }
        if !ownLine.text.isEmpty, tightness() < 0.95 { ownLine.h *= 0.85; ownLine.cap *= 0.85 }
        if !ownLine.text.isEmpty, tightness() < v(0.8, 0.75) {
            let k = forked ? 0.65 : 0.85
            twoRows = true
            ownLine.y = forked ? 0.85 : 0.795; ownLine.h *= k / 0.85; ownLine.cap *= k / 0.85
            latinY = forked ? 0.94 : 0.92; latinScale = forked ? 0.85 : 1
        } else {
            latinY = ownLine.y + ownLine.cap / 2 - v(0.045, 0.06) / 2
        }
        let title = ownLine.text.isEmpty ? lineTitle : ""
        // Without anything under the band the composition moves down to stay balanced.
        let nothingBelow = ownLine.text.isEmpty && title.isEmpty && (design.left + design.right).allSatisfy { $0.name.neighbourLines(.kanji, caps: false).1.isEmpty }
        let drop = nothingBelow ? 0.09 : 0
        func forks(_ side: Side) -> Bool { neighbours(side).count == 2 }

        // Band, forked towards a side with two neighbours: 45° branches, each with its own point.
        let branch = v(0.16, 0.175), spread = (branch + 0.028) / 2, forkX = v(0.405, 0.42) * W
        var whole: CGPath = CGMutablePath()
        for side in Side.allCases {
            let tip = isLive(side) ? 0.5 : 0
            func add(_ pts: [(Double, Double)]) { whole = whole.union(Shapes.polygon(pts.map { (x(side, $0.0), $0.1 + drop) })) }
            func arm(_ c: Double, _ height: Double, to end: Double) {
                let point = inset + height * tip
                add([(inset, c), (point, c - height / 2), (end, c - height / 2), (end, c + height / 2), (point, c + height / 2)])
                if tip == 0 { add([(inset, c - height / 2), (inset + 0.1, c - height / 2), (inset + 0.1, c + height / 2), (inset, c + height / 2)]) }
            }
            if forks(side) {
                let root = forkX + 0.02, flat = forkX - spread
                add([(root - 0.02, y0), (W / 2 + 0.01, y0), (W / 2 + 0.01, y1), (root - 0.02, y1)])
                for s in [-1.0, 1.0] {
                    let c = mid + s * spread
                    arm(c, branch, to: flat)
                    add([(flat - 0.001, c - branch / 2), (flat - 0.001, c + branch / 2), (root, s < 0 ? mid + 0.02 : y1), (root, s < 0 ? y0 : mid - 0.02)])
                }
            } else {
                arm(mid, h, to: W / 2 + 0.01)
            }
            if isLive(side) { arrowSides.insert(side.region) }
        }
        fill(whole, band)
        for side in Side.allCases where forks(side) {
            block(CGRect(x: min(x(side, inset), x(side, forkX - spread)), y: mid + drop - spread - branch / 2, width: forkX - spread - inset, height: 2 * spread + branch))
        }
        var centre = 0.02
        if !accent.isClose(to: band) {
            centre = h * 1.15 / 2
            bar(y0 + drop, y1 + drop, accent, from: W / 2 - centre, to: W / 2 + centre)
        }

        let code = !(number?.code ?? "").isEmpty
        nameplate(top: v(0.045, 0.07), h: v(0.072, 0.12))
        // Forks reach higher than the band: the name block moves up, clear of them.
        let ceiling = (forked ? min(y0, mid - spread - branch / 2 - 0.005) : y0) + drop - 0.02, k = forked ? v(0.94, 0.92) : 1
        stack([big(v(code ? 0.25 : 0.24, 0.20) + drop, v(0.25, 0.26) * k), .line(secondLine(v(0.437, 0.415) + drop, v(0.06, 0.075)))], area: 0.04...ceiling,
              badge: BadgeSlot(size: code ? (forks(.left) ? v(0.30, 0.34) : v(0.345, 0.385)) : v(0.215, 0.25), nameCentredWhenLong: true, wrapped: code,
                               drop: code ? (forks(.left) ? 0.02 : v(0.065, 0.045)) : 0))
        if title.isEmpty { put(ownLine, blocks: !twoRows) } else {
            var line = ownLine; line.text = title; line.region = .lineName
            put(line)
        }

        for side in Side.allCases {
            let list = neighbours(side), live = isLive(side)
            if list.count == 2 {
                for (i, n) in list.enumerated() {
                    let c = mid + drop + (i == 0 ? -spread : spread)
                    let (first, latin) = n.name.neighbourLines(.kanji, caps: false)
                    let a = x(side, inset + branch * (live ? 0.62 : 0.28)), b = x(side, forkX - spread)
                    let lines = latin.isEmpty
                        ? [Line(first, side.region, y: c, h: branch * 0.5, color: onBand)]
                        : [Line(first, side.region, y: c - branch * 0.16, h: branch * 0.40, color: onBand, track: 0.02),
                           Line(latin, side.region, y: c + branch * 0.265, h: branch * 0.28, cap: branch * 0.235, color: onBand)]
                    for line in lines {
                        if let run = shape(line, width: abs(b - a)) { emit(run, line, x: side == .left ? a : a - run.width, y: line.y) }
                    }
                }
            }
        }
        // Names inside the band: centred between the point and the square, in one size. Their romaji likewise share theirs.
        func alike(_ lines: [Side: (line: Line, from: Double, to: Double)], _ draw: (Line, Side, Double, Double) -> Void) {
            let sizes = lines.mapValues { shape($0.line, width: $0.to - $0.from)?.shrink ?? 1 }
            for (side, l) in lines {
                let k = Self.matched(sizes[side] ?? 1, sizes[side == .left ? .right : .left] ?? 1)
                var line = l.line
                line.h *= k; line.cap *= k
                line.y += l.line.cap * (1 - k) / 2 * (line.color == ink ? 1 : 0)   // same baseline
                draw(line, side, l.from, l.to)
            }
        }
        var names: [Side: (line: Line, from: Double, to: Double)] = [:], latins = names
        for side in Side.allCases {
            guard neighbours(side).count == 1, let n = neighbours(side).first else { continue }
            let a = x(side, inset + (isLive(side) ? h * 0.5 : 0.05)), b = x(side, W / 2 - centre - 0.045)
            names[side] = (Line(n.name.neighbourLines(.kanji, caps: false).0, side.region, y: mid + drop, h: v(0.092, 0.12), color: onBand, track: 0.04), min(a, b), max(a, b))
            if let line = latinLine(side) {
                let e = x(side, inset + 0.02), f = x(side, twoRows ? W / 2 - 0.05 : W / 2 - (shape(ownLine)?.width ?? 0) / 2 - 0.05)
                latins[side] = (line, min(e, f), max(e, f))
            }
        }
        alike(names) { put($0, at: ($2 + $3) / 2, from: $2, to: $3, area: y0 + drop + 0.01...y1 + drop - 0.01) }
        alike(latins) { put($0, align: $1 == .left ? .left : .right, from: $2, to: $3) }
    }

    mutating func jrCentral() {
        background()
        let y0 = v(0.56, 0.57), y1 = v(0.70, 0.72)
        bar(y0, y1, band)
        nameplate(top: v(0.06, 0.09), h: v(0.095, 0.15))
        let badge = cornerBadge(top: v(0.06, 0.09), size: v(0.17, 0.24))
        stack([big(v(0.235, 0.225), v(0.21, 0.27)), .line(secondLine(v(0.445, 0.46), v(0.115, 0.135), track: 0.45))], area: 0.04...(y0 - 0.025), badge: badge)
        caption(y0, y1, cap: v(0.075, 0.085))
        neighbours(below(.kana, v(0.795, 0.80), v(0.078, 0.09), v(0.90, 0.905), v(0.042, 0.048), from: y1 + 0.02))
        locality(v(0.90, 0.80), v(0.0495, 0.065))
    }

    mutating func jrCentralShinkansen() {
        background()
        let y0 = v(0.655, 0.685), y1 = v(0.712, 0.745), rise = v(0.062, 0.07)
        for side in Side.allCases {
            // Half arrow: the line ends in a tip with a barb on its upper edge only.
            if isLive(side) {
                let tip = 0.045 * W, back = tip + v(0.15, 0.19)
                polygon([(tip, y1), (back, y0 - rise), (back, y0), (W / 2 + 0.01, y0), (W / 2 + 0.01, y1)].map { (x(side, $0.0), $0.1) }, band)
                arrowSides.insert(side.region)
                block(CGRect(x: min(x(side, tip), x(side, back)), y: y0 - rise, width: back - tip, height: rise))
            } else {
                polygon([(-Self.overflow, y0), (W / 2 + 0.01, y0), (W / 2 + 0.01, y1), (-Self.overflow, y1)].map { (x(side, $0.0), $0.1) }, band)
            }
        }
        let own = thirdLine(v(0.575, 0.585), cap: v(0.072, 0.085))
        nameplate(top: v(0.06, 0.09), h: v(0.095, 0.15))
        let badge = cornerBadge(top: v(0.06, 0.09), size: v(0.17, 0.22))
        stack([big(v(0.235, 0.215), v(0.23, 0.25)), .line(secondLine(v(0.445, 0.43), v(0.072, 0.095))), .line(own)], area: 0.04...(y0 - 0.02), badge: badge)
        neighbours(below(.kana, v(0.80, 0.83), v(0.078, 0.09), v(0.905, 0.93), v(0.042, 0.048), from: y1 + 0.02, to: 0.97))
    }

    mutating func jrHokkaido() {
        background()
        let y0 = v(0.52, 0.55), y1 = v(0.665, 0.72), inset = 0.04 * W, mid = (y0 + y1) / 2
        pointedBand(y0, y1, inset: inset, band)
        let dot = (y1 - y0) * 0.66
        for side in Side.allCases where !neighbours(side).isEmpty {
            let cx = x(side, long ? inset + 0.32 : 0.15 * W)
            disc(cx, mid, d: dot, onBand)
            block(CGRect(x: cx - dot / 2, y: mid - dot / 2, width: dot, height: dot))
        }
        nameplate(top: v(0.06, 0.08), h: v(0.09, 0.14))
        let badge = cornerBadge(top: v(0.06, 0.08), size: v(0.17, 0.24), ringStroke: 0.12)
        stack([big(v(0.21, 0.195), v(0.19, 0.23)), .line(secondLine(v(0.415, 0.44), v(0.105, 0.13), track: 0.4))], area: 0.04...(y0 - 0.025), badge: badge)
        caption(y0, y1, cap: v(0.075, 0.09))
        neighbours(below(.kana, v(0.775, 0.82), v(0.078, 0.09), v(0.885, 0.925), v(0.044, 0.048), from: y1 + 0.025))
        locality(0.90, v(0.0495, 0.058))
    }

    mutating func jrShikoku() {
        background()
        let foot = design.locality.isEmpty ? lineTitle : ""
        let open = design.locality.isEmpty && foot.isEmpty   // nothing for the footer: the band takes its place
        let y0 = v(0.575, 0.60) + (open ? 0.05 : 0), y1 = open ? 1 : v(0.83, 0.84), dy = open ? 0.115 : 0
        bar(y0, y1, band)
        nameplate(top: 0.06, h: v(0.09, 0.14))
        let badge = cornerBadge(top: 0.06, size: v(0.17, 0.24), ringStroke: 0.12)
        stack([.line(secondLine(v(0.125, 0.105), v(0.062, 0.08), track: 0.3)), big(v(0.305, 0.30), v(0.21, 0.235)), .line(thirdLine(v(0.49, 0.505), cap: v(0.066, 0.075)))],
              area: 0.04...(y0 - 0.025), badge: badge)
        arrows(.slimTriangle, y: v(0.7025, 0.72) + dy, inset: v(0.035, 0.05), w: v(0.06, 0.075), h: v(0.09, 0.11), onBand)
        neighbours(NeighbourStyle(y1: v(0.66, 0.685) + dy, h1: v(0.074, 0.088), y2: v(0.768, 0.785) + dy, cap2: v(0.042, 0.048), area: (y0 + 0.02)...(y1 - (open ? 0.05 : 0.018)),
                                  inset: v(0.125, 0.17), bareInset: v(0.1, 0.12), color: onBand, badge: v(0.12, 0.15), ringStroke: 0.12))
        if foot.isEmpty { locality(0.918, v(0.05, 0.062), always: true) } else {
            put(Line(foot, .lineName, y: 0.918, h: v(0.05, 0.062), cap: v(0.04, 0.05), color: ink, weight: .medium))
        }
    }

    mutating func jrKyushu() {
        background()
        let dark = band.contrast(bg) < 2 ? onBand : band
        let badge = cornerBadge(.left, top: 0.06, size: v(0.17, 0.24))
        mark(x: W - m, y: 0.06, h: v(0.09, 0.14), align: .right)
        let address = design.locality.isEmpty ? "" : Typography.isCJK(design.locality) ? "（\(design.locality)）" : "(\(design.locality))"
        stack([big(v(0.185, 0.175), v(0.175, 0.20)), .line(thirdLine(v(0.345, 0.355), cap: v(0.056, 0.065), caps: true)),
               .line(secondLine(v(0.46, 0.49), v(0.092, 0.115), track: 0.4)),
               .line(Line(address, .locality, y: v(0.563, 0.615), h: v(0.052, 0.058), color: ink, weight: .medium, track: 0.02))],
              area: 0.04...v(0.62, 0.66), badge: badge)
        arrows(.slimTriangle, y: v(0.69, 0.66), inset: m, w: v(0.27 * W, 0.62), h: v(0.082, 0.1), dark)
        neighbours(below(.kana, v(0.81, 0.80), v(0.082, 0.10), v(0.91, 0.915), v(0.040, 0.046), from: v(0.75, 0.73)).with { $0.caps = true })
    }
}

extension Canvas.NeighbourStyle {
    func with(_ change: (inout Self) -> Void) -> Self { var s = self; change(&s); return s }
}
