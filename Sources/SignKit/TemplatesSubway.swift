import CoreGraphics

extension Canvas {
    /// Strip along the top edge with the line name, and the mark at its right end.
    mutating func titleStrip(_ height: Double, _ color: RGB) {
        bar(0, height, color)
        let y = height * 0.53
        var x0 = m
        let title = lineTitle
        if title.isEmpty {
            mark(x: m, y: y - height * 0.3, h: height * 0.6, color: onBand, maxWidth: W - 2 * m)
            return
        }
        mark(x: W - m, y: y - height * 0.27, h: height * 0.54, align: .right, color: onBand)
        if let box = put(Line(title, .lineName, y: y, h: height * 0.52, cap: height * 0.42, color: onBand, track: 0.06), align: .left, from: x0, to: W * 0.6, area: 0...height) {
            x0 = box.maxX + 0.05
        }
        let latin = design.lineName.romaji
        if !latin.isEmpty, latin != title {
            put(Line(latin, .lineName, y: y + height * 0.03, h: height * 0.35, cap: height * 0.3, color: onBand, weight: .medium), align: .left, from: x0, to: W - m, area: 0...height)
        }
    }

    /// Real metro headers: ring, kanji, then kana over romaji in one row, neighbours at the outer edges.
    private mutating func metroRow(_ cy: Double, below top: Double, ringStroke: Double, arrowSize: Double) {
        let style = NeighbourStyle(script: .kanji, y1: cy - 0.055, h1: 0.115, y2: cy + 0.09, cap2: 0.055, area: (cy - 0.27)...(cy + 0.27),
                                   inset: m + arrowSize * 1.15 + 0.07, color: ink, badge: 0.21, ringStroke: ringStroke, oneLine: false)
        // The row stands in the middle of what the neighbours leave free, as close to the sign's centre as possible.
        let air = 0.15
        let lo = max(m, need(style, .left) + air), hi = W - max(m, need(style, .right) + air)

        func parts(_ k: Double) -> (ring: CGSize, name: Line, lines: [Line]) {
            var lines = [secondLine(cy - 0.115 * k, 0.095 * k, track: 0.08), thirdLine(cy + 0.07 * k, cap: 0.12 * k)].filter { !$0.text.isEmpty }
            if lines.count == 1 { lines[0].y = cy; lines[0].h *= 1.15; lines[0].cap *= 1.15 }
            return (number.map { Badge.size($0, height: 0.44 * k) } ?? .zero,
                    Line(lead.text, lead.region, y: cy, h: 0.29 * k, color: ink, weight: .lead, track: lines.isEmpty ? nil : 0.14), lines)
        }
        func natural(_ p: (ring: CGSize, name: Line, lines: [Line]), gap: Double) -> Double {
            (number == nil ? 0 : p.ring.width + gap) + (shape(p.name)?.width ?? 0) + (p.lines.compactMap { shape($0)?.width }.max().map { $0 + gap } ?? 0)
        }
        // The whole row may get a little smaller. Longer names go on two storeys, the neighbours below.
        let k = min(1, (hi - lo) / natural(parts(1), gap: 0.11)), gap = 0.11 * k
        if k < 0.76 {
            stack([big(top + 0.19, 0.25), .pair(secondLine(top + 0.42, 0.085), thirdLine(top + 0.42, cap: 0.078))], area: (top + 0.035)...0.67,
                  badge: BadgeSlot(side: .left, size: 0.30, ringStroke: ringStroke, grouped: true))
            let style = below(.kanji, 0.80, 0.10, 0.905, 0.048, from: 0.70)
            arrows(.solid, y: style.mid, inset: m, w: 0.18, h: 0.16, ink)
            neighbours(style.with { $0.inset = m + 0.24; $0.badge = 0.19; $0.ringStroke = ringStroke })
            return
        }
        let (ring, name, lines) = parts(k)
        let ringRoom = number == nil ? 0 : ring.width + gap
        let column = lines.compactMap { shape($0)?.width }.max() ?? 0
        guard let run = shape(name) else { return }
        let total = ringRoom + run.width + (column > 0 ? gap + column : 0)
        var x = min(max((W - total) / 2, lo), hi - total)
        if let number {
            drawBadge(number, x: x + ring.width / 2, y: cy, size: ring.height, ringStroke: ringStroke, region: .number)
            x += ringRoom
        }
        emit(run, name, x: x, y: cy)
        x += run.width + gap
        for line in lines { if let r = shape(line) { emit(r, line, x: x, y: line.y) } }

        arrows(.solid, y: style.mid, inset: m, w: arrowSize * 1.15, h: arrowSize, ink)
        neighbours(style)
    }

    mutating func tokyoMetro() {
        background()
        if long {
            bar(0, 0.09, band)
            metroRow(0.545, below: 0.09, ringStroke: 0.16, arrowSize: 0.2)
            markIfRoom(x: W / 2, y: 0.875, h: 0.075, align: .center)
            return
        }
        bar(0.64, 0.70, band)
        stack([big(0.24, 0.215), .line(secondLine(0.435, 0.062)), .line(thirdLine(0.545, cap: 0.075))], area: 0.05...0.625,
              badge: BadgeSlot(side: .left, size: 0.27, grouped: true))
        let style = below(.kanji, 0.80, 0.085, 0.905, 0.042, from: 0.725)
        arrows(.solid, y: style.mid, inset: m * 0.8, w: 0.098, h: 0.088, ink)
        neighbours(style.with { $0.inset = m * 0.8 + 0.135; $0.badge = 0.145 })
        markIfRoom(x: m, y: 0.055, h: 0.06)
    }

    mutating func toei() {
        background()
        if long {
            titleStrip(0.18, band)
            metroRow(0.59, below: 0.18, ringStroke: 0.105, arrowSize: 0.22)
            return
        }
        titleStrip(0.13, band)
        stack([big(0.31, 0.205), .pair(secondLine(0.52, 0.068), thirdLine(0.52, cap: 0.062))], area: 0.16...0.625,
              badge: BadgeSlot(side: .left, size: 0.26, ringStroke: 0.105, grouped: true))
        bar(0.64, 0.655, band)
        let style = below(.kanji, 0.775, 0.088, 0.885, 0.043, from: 0.685)
        arrows(.solid, y: style.mid, inset: m * 0.8, w: 0.13, h: 0.12, ink)
        neighbours(style.with { $0.inset = m * 0.8 + 0.17; $0.badge = 0.145; $0.ringStroke = 0.105 })
    }

    mutating func osakaMetro() {
        background()
        let y0 = v(0.475, 0.45), y1 = v(0.645, 0.62), mid = (y0 + y1) / 2
        bar(y0, y1, band)
        let dot = (y1 - y0) * 0.6, cx = v(0.10 * W, m + 0.12)
        for side in Side.allCases where !neighbours(side).isEmpty {
            disc(x(side, cx), mid, d: dot, onBand)
            block(CGRect(x: x(side, cx) - dot / 2, y: mid - dot / 2, width: dot, height: dot))
        }
        arrows(.chevrons(2), y: mid, inset: cx + dot / 2 + 0.05, w: v(0.105, 0.12), h: v(0.08, 0.09), onBand)
        stack([big(v(0.205, 0.185), v(0.21, 0.225)), .line(secondLine(v(0.39, 0.365), v(0.065, 0.075)))], area: 0.05...(y0 - 0.02),
              badge: BadgeSlot(side: .right, size: v(0.12, 0.15)))
        caption(y0, y1, cap: v(0.08, 0.088))
        neighbours(below(.kana, v(0.765, 0.755), v(0.078, 0.095), v(0.88, 0.885), v(0.044, 0.052), from: y1 + 0.03).with { $0.badge = v(0.085, 0.1) })
        markIfRoom(x: m, y: 0.06, h: v(0.07, 0.1))
    }
}
