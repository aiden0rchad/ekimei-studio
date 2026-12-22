import CoreGraphics

extension Canvas {
    private mutating func cornerMark() { nameplate(top: 0.055, h: v(0.07, 0.10)) }

    /// Whether a line can stand between the two neighbours at close to full size.
    private func fitsMiddle(_ line: Line, between style: NeighbourStyle) -> Bool {
        guard let run = shape(line, width: W * 0.26) else { return true }
        return run.shrink > 0.9 && max(need(style, .left), need(style, .right)) + run.width / 2 < W / 2 + 0.05
    }

    mutating func tokyu() {
        background()
        cornerMark()
        let y0 = v(0.53, 0.515), y1 = v(0.665, 0.645), mid = (y0 + y1) / 2, size = v(0.25, 0.29)
        bar(y0, y1, band)
        if let number {
            drawBadge(number, x: W / 2, y: mid, size: size, region: .number)
        }
        // Own kana under the badge, unless it is too long to stand between the neighbours.
        let style = below(.kanji, v(0.80, 0.79), v(0.085, 0.105), v(0.90, 0.905), v(0.042, 0.05), from: y1 + 0.05).with { $0.inset = m + v(0.16, 0.22) }
        let kana = secondLine(v(0.85, 0.87), v(0.052, 0.08), track: v(0.03, 0.06)), kanaFits = fitsMiddle(kana, between: style)
        stack([big(v(0.238, 0.185), v(0.215, 0.225)), .line(thirdLine(v(0.405, 0.385), cap: v(0.066, 0.078)))] + (kanaFits ? [] : [.line(kana)]), area: 0.05...(mid - size / 2 - 0.02))
        if kanaFits { put(kana, from: W * 0.37, to: W * 0.63, area: (mid + size / 2 + 0.02)...0.96) }
        for side in Side.allCases where design.showsNumber {
            let list = neighbours(side), n = Double(max(1, list.count))
            let small = min(v(0.15, 0.17), (W / 2 - size / 2 - 0.05 - m - (n - 1) * 0.03) / n)
            for (i, n) in list.enumerated() {
                guard let number = n.number, !(number.symbol + number.number).isEmpty else { continue }
                drawBadge(number, x: x(side, m + small / 2 + Double(i) * (small + 0.03)), y: mid, size: small, region: side.region)
            }
        }
        arrows(.thin, y: style.mid, inset: m, w: v(0.13, 0.17), h: v(0.09, 0.115), ink)
        neighbours(style)
    }

    mutating func odakyu() {
        background()
        cornerMark()
        let y0 = v(0.55, 0.56), y1 = v(0.68, 0.69), mid = (y0 + y1) / 2
        bar(y0, y1, band)
        let marker = accent.isClose(to: band) ? onBand : accent, half = (y1 - y0) / 2
        bar(y0, y1, marker, from: W / 2 - half, to: W / 2 + half)
        arrows(.thin, y: mid, inset: m, w: v(0.115, 0.13), h: v(0.075, 0.08), onBand)
        let style = below(.kanji, v(0.795, 0.80), v(0.088, 0.105), v(0.90, 0.915), v(0.042, 0.05), from: y1 + 0.03).with { $0.badge = v(0, 0.17) }
        let kana = secondLine(v(0.795, 0.80), v(0.056, 0.085), track: 0.06), kanaFits = fitsMiddle(kana, between: style)
        stack([big(v(0.243, 0.205), v(0.22, 0.24)), .line(thirdLine(v(0.43, 0.42), cap: v(0.07, 0.08)))] + (kanaFits ? [] : [.line(kana)]), area: 0.05...(y0 - 0.025),
              badge: BadgeSlot(size: v(0.21, 0.25), nameCentredWhenLong: true))
        if kanaFits { put(kana, from: W * 0.37, to: W * 0.63) }
        neighbours(style)
    }

    /// Wide signs where the name shares a row with its neighbours: whether it fits between them.
    private func standsBetween(_ name: Row, _ others: Row, side: Double, badge: Double, _ style: NeighbourStyle) -> Bool {
        guard long, let run = shape(name.parts[0]) else { return false }
        let badge = number == nil ? 0 : badge
        guard run.width + badge < 1.15 * (W - 2 * side) else { return false }
        let half = others.parts.compactMap { shape($0)?.width }.reduce(0) { $0 + $1 + 0.05 } / 2, name = run.width / 2
        return need(style, .left) + max(name + badge, half) < W / 2 + 0.08 && need(style, .right) + max(name, half) < W / 2 + 0.08
    }

    mutating func keio() {
        background()
        // On the wide sign the neighbours stand above their markers, so the name keeps to the middle. Long names need the width.
        let side = design.left.isEmpty && design.right.isEmpty ? m : 0.25 * W
        let row = NeighbourStyle(script: .kanji, y1: 0.34, h1: 0.115, y2: 0.475, cap2: 0.055, area: 0.10...0.55, inset: m, color: ink, badge: 0.17)
        let between = standsBetween(big(0.225, 0.26), .pair(secondLine(0.455, 0.09), thirdLine(0.455, cap: 0.08)), side: side, badge: 0.37, row)
        let lift = long && !between ? 0.045 : 0
        let y0 = v(0.565, 0.60) - lift, y1 = v(0.72, 0.78) - lift * 1.3, mid = (y0 + y1) / 2, slant = v(0.045, 0.05), inset = 0.03 * W
        polygon([(inset + slant, y0), (W - inset, y0), (W - inset - slant / 2, mid), (inset + slant / 2, mid)], band)
        polygon([(inset + slant / 2, mid), (W - inset - slant / 2, mid), (W - inset - slant, y1), (inset, y1)], accent)
        let quiet = ink.mixed(with: bg, 0.55), w = v(0.07, 0.085), h = y1 - y0 + v(0.05, 0.06), cx = v(0.13 * W, 0.36)
        for side in Side.allCases where !neighbours(side).isEmpty {
            // Dark marker = where trains go next.
            let r = CGRect(x: x(side, cx) - w / 2, y: mid - h / 2, width: w, height: h)
            fill(CGPath(roundedRect: r.insetBy(dx: -0.014, dy: -0.014), cornerWidth: w * 0.45, cornerHeight: w * 0.45, transform: nil), bg)
            fill(CGPath(roundedRect: r, cornerWidth: w * 0.35, cornerHeight: w * 0.35, transform: nil), isLive(side) ? ink : quiet)
            if isLive(side) { arrowSides.insert(side.region) }
        }
        let badge = BadgeSlot(size: v(0.23, 0.27), nameCentredWhenLong: true)
        if between {
            stack([big(0.225, 0.26), .pair(secondLine(0.455, 0.09), thirdLine(0.455, cap: 0.08))], area: 0.05...(mid - h / 2 - 0.02), badge: badge, from: side, to: W - side)
            neighbours(row)
            if let title = Optional(lineTitle), !title.isEmpty {
                put(Line(title, .lineName, y: 0.895, h: 0.07, cap: 0.06, color: ink, weight: .medium))
            }
            markIfRoom(x: W - m, y: 0.86, h: 0.09, align: .right)
        } else {
            cornerMark()
            stack([big(v(0.243, 0.235), v(0.22, 0.25)), .pair(secondLine(0.445, 0.072), thirdLine(0.445, cap: 0.066))], area: 0.05...(mid - h / 2 - 0.02), badge: badge)
            neighbours(below(.kanji, v(0.82, 0.865), 0.084, v(0.92, 0.95), 0.042, from: mid + h / 2 + 0.012, to: v(0.96, 0.975)))
        }
    }

    mutating func seibu() {
        background()
        cornerMark()
        let split = v(0.47, 0.455), line = v(0.515, 0.505)
        bar(split, line, accent)
        bar(line, 1, band)
        stack([.line(secondLine(v(0.085, 0.075), v(0.05, 0.06), track: 0.3)), big(v(0.285, 0.265), v(0.225, 0.255))], area: 0.05...(split - 0.02),
              badge: BadgeSlot(size: v(0.23, 0.27), nameCentredWhenLong: true))
        caption(v(0.55, 0.535), v(0.68, 0.685), cap: v(0.072, 0.085))
        let bare = third.text.isEmpty && lineTitle.isEmpty   // nothing above the neighbours: move them up
        let up = bare ? 0.05 : 0
        let style = NeighbourStyle(script: .kanji, y1: v(0.79, 0.785) - up, h1: v(0.09, 0.11), y2: v(0.895, 0.905) - up, cap2: v(0.043, 0.052),
                                  area: v(0.70, 0.70) - up * 2...0.95, inset: m + v(0.205, 0.30), color: onBand)
        arrows(.solid, y: style.mid, inset: m, w: v(0.17, 0.24), h: v(0.15, 0.19), onBand)
        neighbours(style)
    }

    mutating func tobu() {
        background()
        cornerMark()
        let y0 = v(0.57, 0.585), y1 = v(0.68, 0.69), slant = v(0.07, 0.08), inset = 0.04 * W
        // Slanted cut where the trains leave. With both directions the two cuts are parallel.
        func edge(_ side: Side, _ y: Double) -> Double {
            guard isLive(side) else { return x(side, -Self.overflow) }
            let along = (y - y0) / (y1 - y0) * slant
            return side == .left && isLive(.right) ? inset + slant * 1.35 - along : x(side, inset + along)
        }
        for (a, b, color) in [(y0, y1, band), (y1 + 0.014, y1 + 0.036, accent)] {
            polygon([(edge(.left, a), a), (edge(.right, a), a), (edge(.right, b), b), (edge(.left, b), b)], color)
        }
        for side in Side.allCases where isLive(side) { arrowSides.insert(side.region) }
        disc(W / 2, (y0 + y1) / 2, d: (y1 - y0) * 0.76, onBand)
        stack([big(v(0.242, 0.225), v(0.22, 0.25)), .pair(secondLine(v(0.45, 0.46), v(0.084, 0.10)), thirdLine(v(0.45, 0.46), cap: v(0.066, 0.078)))],
              area: 0.05...(y0 - 0.025), badge: BadgeSlot(size: v(0.21, 0.26), nameCentredWhenLong: true))
        neighbours(below(.kana, v(0.805, 0.815), v(0.078, 0.09), v(0.905, 0.92), v(0.042, 0.048), from: y1 + 0.05))
        locality(v(0.90, 0.82), v(0.0495, 0.06))
    }

    mutating func keikyu() {
        background()
        let y0 = v(0.615, 0.63), y1 = v(0.66, 0.68)
        bar(y0, y1, ink)
        bar(y1, y1 + v(0.014, 0.016), accent)
        cornerMark()
        stack([.line(secondLine(v(0.125, 0.115), v(0.06, 0.07), track: 0.3)), big(v(0.315, 0.32), v(0.225, 0.27)), .line(thirdLine(v(0.52, 0.54), cap: v(0.068, 0.075)))],
              area: 0.04...(y0 - 0.025), badge: BadgeSlot(size: v(0.21, 0.26), ringStroke: 0.11, nameCentredWhenLong: true))
        if long {
            // One arrow in the middle of the lower half, as on the real sign.
            let live = Side.allCases.filter(isLive), w = 0.24, h = 0.135
            for side in live {
                let shift = live.count == 2 ? w + 0.035 : w / 2
                arrow(.solid, side, x0: side == .left ? W / 2 - shift : W / 2 + shift, y: 0.845, w: w, h: h, ink)
            }
            neighbours(below(.kanji, 0.805, 0.11, 0.92, 0.05, from: y1 + 0.035).with { $0.badge = 0.18; $0.ringStroke = 0.11 })
        } else {
            let style = below(.kanji, 0.79, 0.09, 0.90, 0.043, from: y1 + 0.03)
            arrows(.solid, y: style.mid, inset: m, w: 0.115, h: 0.10, ink)
            neighbours(style.with { $0.inset = m + 0.15 })
        }
    }

    mutating func keisei() {
        background()
        cornerMark()
        // On the wide sign the line is broken by the badge and the name, and the neighbours stand on it. Names too long for
        // that go above the line, as on the magnet.
        let side = design.left.isEmpty && design.right.isEmpty ? m : 0.27 * W
        let row = NeighbourStyle(script: .kanji, y1: 0.345, h1: 0.14, y2: 0.67, cap2: 0.065, area: 0.08...0.92, inset: m + 0.2, bareInset: m, color: ink, badge: 0.2,
                                 ringStroke: 0.12, singleY: 0.345)
        if standsBetween(big(0.445, 0.32), .line(thirdLine(0.755, cap: 0.095)), side: side, badge: 0.47, row) {
            let y = 0.49, t = 0.055, ring = 0.38
            let widest = [big(0.45, 0.32).parts[0], secondLine(0.17, 0.085, track: 0.3), thirdLine(0.77, cap: 0.095)].compactMap { shape($0, width: W - 2 * side - 0.5)?.width }.max() ?? 0
            let badgeWidth = number == nil ? 0 : ring + 0.03
            let rightGap = min(W / 2 - side, max(widest / 2 + 0.09, 0.25)), leftGap = rightGap + badgeWidth
            for s in Side.allCases {
                let end = s == .left ? W / 2 - leftGap : W / 2 + rightGap
                bar(y - t / 2, y + t / 2, band, from: s == .left ? nil : end, to: s == .left ? end : nil)
                block(CGRect(x: s == .left ? -1 : end, y: y - t / 2, width: s == .left ? end + 1 : W - end + 1, height: t))
            }
            if let number {
                drawBadge(number, x: W / 2 - leftGap + ring / 2, y: y, size: ring, ringStroke: 0.12, region: .number)
            }
            stack([.line(secondLine(0.175, 0.085, track: 0.3)), big(0.445, 0.32), .line(thirdLine(0.755, cap: 0.095))], area: 0.05...0.95, from: side, to: W - side)
            arrows(.solid, y: 0.345, inset: m, w: 0.15, h: 0.13, band)
            neighbours(row)
            return
        }
        let y = v(0.625, 0.615), t = v(0.036, 0.05), ring = v(0.20, 0.22)
        let gap = number == nil ? 0 : ring / 2 + 0.03
        for s in Side.allCases { bar(y - t / 2, y + t / 2, band, from: s == .left ? nil : W / 2 + gap, to: s == .left ? W / 2 - gap : nil) }
        if let number { drawBadge(number, x: W / 2, y: y, size: ring, ringStroke: 0.12, region: .number) }
        stack([.line(secondLine(v(0.085, 0.09), v(0.055, 0.076), track: 0.3)), big(0.27, v(0.22, 0.235)), .line(thirdLine(0.44, cap: 0.064))], area: 0.04...(y - ring / 2 - 0.022))
        let style = below(.kanji, v(0.785, 0.77), v(0.088, 0.11), v(0.895, 0.90), v(0.043, 0.055), from: 0.675)
        arrows(.solid, y: style.mid, inset: m, w: 0.1, h: 0.088, band)
        neighbours(style.with { $0.inset = m + 0.135 })
    }

    mutating func kintetsu() {
        background()
        cornerMark()
        let y0 = v(0.525, 0.53), y1 = v(0.68, 0.685)
        bar(y0, y1, band)
        arrows(.thin, y: (y0 + y1) / 2, inset: m, w: v(0.13, 0.15), h: v(0.09, 0.095), onBand)
        stack([big(v(0.24, 0.215), v(0.22, 0.245)), .line(secondLine(v(0.433, 0.425), v(0.068, 0.085)))], area: 0.05...(y0 - 0.025),
              badge: BadgeSlot(side: .right, size: v(0.13, 0.16), nameCentredWhenLong: true))
        caption(y0, y1, cap: v(0.078, 0.085))
        neighbours(below(.kanji, v(0.795, 0.795), v(0.09, 0.105), v(0.90, 0.915), v(0.043, 0.05), from: y1 + 0.03).with { $0.badge = v(0.085, 0.10) })
    }

    mutating func hankyu() {
        background()
        // Pale frame that follows the corners.
        let mm = 1 / design.size.height, inset = v(0.028, 0.035), t = max(v(0.013, 0.016), 0.3 * mm)
        let square = design.size.cornerRadius <= 0, radius = max(design.size.cornerRadius * mm - inset, v(0.04, 0.06))
        let frame = CGMutablePath()
        for d in [inset, inset + t] {
            let r = CGRect(x: d, y: d, width: W - 2 * d, height: 1 - 2 * d)
            if square { frame.addRect(r); continue }
            frame.addRoundedRect(in: r, cornerWidth: max(0.01, radius - (d - inset)), cornerHeight: max(0.01, radius - (d - inset)))
        }
        fill(frame, ink.mixed(with: bg, 0.25), evenOdd: true)
        let y = v(0.65, 0.665), t2 = v(0.012, 0.014), side = m + 0.03
        bar(y - t2 / 2, y + t2 / 2, ink, from: side, to: W - side)
        // The name stands alone on the axis, the badge lower right in the space beside the shorter lines. Lines too long for that
        // send it up beside the name.
        let rows = [secondLine(v(0.425, 0.42), v(0.082, 0.095), track: 0.35), thirdLine(v(0.555, 0.565), cap: v(0.064, 0.07))], size = v(0.18, 0.22)
        let longest = rows.compactMap { shape($0)?.width }.max() ?? 0, width = number.map { Badge.size($0, height: size).width } ?? 0
        let cx = 0.855 * W, roomy = longest > 0 && W / 2 + longest * 0.85 / 2 + 0.05 < cx - width / 2
        if roomy, let number { drawBadge(number, x: cx, y: v(0.465, 0.47), size: size, ringStroke: 0.11, region: .number) }
        nameplate(x: side, top: 0.075, h: v(0.065, 0.08), y: v(0.07, 0.085))
        stack([big(v(0.243, 0.225), v(0.20, 0.215)), .line(rows[0]), .line(rows[1])],
              area: 0.075...(y - 0.035), badge: roomy ? nil : BadgeSlot(side: .right, size: v(0.19, 0.23), ringStroke: 0.11), from: side, to: W - side)
        let style = below(.kana, v(0.775, 0.775), v(0.08, 0.09), v(0.88, 0.888), v(0.043, 0.048), from: y + 0.03, to: 0.94)
        arrows(.dart, y: style.mid, inset: side + 0.02, w: v(0.13, 0.16), h: v(0.09, 0.11), accent, outline: ink)
        neighbours(style.with { $0.inset = side + v(0.20, 0.245); $0.bareInset = side })
    }

    mutating func hanshin() {
        background()
        cornerMark()
        let y = v(0.49, 0.54), t = v(0.016, 0.018), h = v(0.085, 0.10), w = v(0.15, 0.19)
        let live = Side.allCases.map(isLive)
        bar(y - t / 2, y + t / 2, ink, from: live[0] ? m + w + 0.02 : nil, to: live[1] ? W - m - w - 0.02 : nil)
        arrows(.chevrons(3), y: y, inset: m, w: w, h: h, ink)
        stack([.line(secondLine(v(0.095, 0.095), v(0.055, 0.065), track: 0.3)), big(v(0.285, 0.31), v(0.225, 0.265))], area: 0.04...(y - 0.045),
              badge: BadgeSlot(size: v(0.21, 0.24), nameCentredWhenLong: true))
        let nothing = third.text.isEmpty && lineTitle.isEmpty
        caption(y + 0.03, y + v(0.17, 0.17), cap: v(0.072, 0.08), ink)
        let up = nothing ? 0.06 : 0
        neighbours(below(.kana, v(0.785, 0.815) - up, v(0.085, 0.09), v(0.895, 0.92) - up, v(0.045, 0.048), from: v(0.69, 0.735) - up))
    }

    mutating func keihan() {
        background()
        let y0 = v(0.56, 0.575), y1 = v(0.69, 0.70)
        let stripe = bg.mixed(with: .white, 0.08), n = v(16, 18)
        for i in 0..<Int(n) {
            let y = Double(i) / n * y0
            bar(i == 0 ? 0.0001 : y, y + y0 / n * 0.42, stripe)
        }
        bar(y0, y1, ink)
        // The band is cut by panel-coloured chevrons that point where trains go.
        let h = y1 - y0, o = 0.004
        for side in Side.allCases where isLive(side) {
            for k in 0..<2 {
                let tip = v(0.05, 0.10) * W + Double(k) * v(0.085, 0.11), t = v(0.034, 0.04)
                polygon([(tip, (y0 + y1) / 2), (tip + h / 2 + o, y0 - o), (tip + h / 2 + t + o, y0 - o), (tip + t, (y0 + y1) / 2), (tip + h / 2 + t + o, y1 + o), (tip + h / 2 + o, y1 + o)]
                    .map { (x(side, $0.0), $0.1) }, bg)
            }
            let end = v(0.05, 0.10) * W + v(0.085, 0.11) + h / 2 + 0.05
            block(CGRect(x: side == .left ? 0 : W - end, y: y0, width: end, height: h))
            arrowSides.insert(side.region)
        }
        cornerMark()
        stack([big(v(0.243, 0.23), v(0.22, 0.245)), .line(secondLine(v(0.44, 0.44), v(0.07, 0.08)))], area: 0.05...(y0 - 0.03),
              badge: BadgeSlot(size: v(0.125, 0.15), nameCentredWhenLong: true))
        caption(y0, y1, cap: v(0.07, 0.075), bg)
        neighbours(below(.kanji, v(0.80, 0.80), v(0.088, 0.10), v(0.905, 0.91), v(0.043, 0.05), from: y1 + 0.03).with { $0.badge = v(0, 0.10) })
    }

    mutating func nankai() {
        background()
        let y0 = v(0.565, 0.585), y1 = v(0.625, 0.645), foot = v(0.915, 0.905)
        bar(y0, y1, band)
        for side in Side.allCases where isLive(side) {
            // A diagonal gap near the end the trains leave by.
            let a = v(0.16, 0.13) * W, g = 0.035, h = y1 - y0, o = 0.004
            polygon([(a + h + o, y0 - o), (a + h + g + o, y0 - o), (a + g - o, y1 + o), (a - o, y1 + o)].map { (x(side, $0.0), $0.1) }, bg)
            arrowSides.insert(side.region)
        }
        bar(foot, 1, .white)
        mark(x: W / 2, y: foot + 0.012, h: 1 - foot - 0.024, align: .center)
        if let number { drawBadge(number, x: W / 2, y: v(0.768, 0.775), size: v(0.19, 0.2), region: .number, on: number.color) }
        stack([big(v(0.225, 0.225), v(0.22, 0.245)), .pair(secondLine(v(0.45, 0.46), v(0.07, 0.08)), thirdLine(v(0.45, 0.46), cap: v(0.064, 0.07)), divider: accent)],
              area: 0.05...(y0 - 0.025))
        neighbours(below(.kanji, v(0.735, 0.74), v(0.088, 0.095), v(0.84, 0.845), v(0.043, 0.048), from: y1 + 0.025, to: foot - 0.02).with { $0.badge = v(0, 0.17) })
    }

    mutating func meitetsu() {
        background()
        let y0 = v(0.635, 0.655), y1 = v(0.71, 0.73), h = y1 - y0, s = h * 0.75, inset = 0.04 * W, gap = 0.016
        // Always the same bar, cut "/" everywhere: a company motif, not an arrow.
        func segment(_ a: Double, _ b: Double) -> [(Double, Double)] { [(a + s, y0), (b + s, y0), (b, y1), (a, y1)] }
        let start = inset, end = W - inset - s, fifth = (end - start) / 5
        polygon(segment(start, start + 2 * fifth - gap), band)
        polygon(segment(start + 2 * fifth, start + 3 * fifth), accent)
        polygon(segment(start + 3 * fifth + gap, end), band.mixed(with: RGB(0, 0.18, 0.55), 0.62))
        cornerMark()
        let badge = cornerBadge(top: v(0.05, 0.07), size: v(0.17, 0.24))
        stack([big(v(0.262, 0.215), v(0.205, 0.24)), .line(secondLine(v(0.435, 0.425), v(0.072, 0.082), track: 0.2)), .line(thirdLine(v(0.55, 0.555), cap: v(0.06, 0.068), caps: true))],
              area: 0.05...(y0 - 0.025), badge: badge)
        let style = below(.kanji, v(0.805, 0.815), v(0.088, 0.10), v(0.91, 0.925), v(0.040, 0.046), from: y1 + 0.03, to: 0.96)
        arrows(.solid, y: style.mid, inset: m, w: v(0.085, 0.10), h: v(0.075, 0.09), ink)
        neighbours(style.with { $0.inset = m + v(0.12, 0.14); $0.caps = true })
    }

    mutating func nishitetsu() {
        background()
        cornerMark()
        let y0 = v(0.44, 0.45), y1 = v(0.595, 0.62), reach = v(0.24, 0.25) * W, mid = (y0 + y1) / 2
        for side in Side.allCases {
            bar(y0, y1, band, from: side == .left ? nil : W - reach, to: side == .left ? reach : nil)
            block(CGRect(x: side == .left ? -1 : W - reach, y: y0, width: reach + 1, height: y1 - y0))
        }
        arrows(.slimTriangle, y: mid, inset: v(0.09, 0.2), w: v(0.12, 0.17), h: v(0.09, 0.1), onBand)
        let badge = v(0.10, 0.125)
        if let number { drawBadge(number, x: W / 2, y: v(0.677, 0.755), size: badge, region: .number) }
        stack([big(v(0.232, 0.215), v(0.215, 0.24)), .line(secondLine(v(0.422, 0.44), v(0.09, 0.11), track: 0.2)), .line(thirdLine(v(0.545, 0.58), cap: v(0.062, 0.068)))],
              area: 0.05...(second.text.isEmpty && third.text.isEmpty ? y0 - v(0.08, 0.075) : number == nil ? v(0.66, 0.70) : v(0.605, 0.68)))
        if second.text.isEmpty && third.text.isEmpty, !lineTitle.isEmpty {
            put(Line(lineTitle, .lineName, y: mid, h: 0.075, cap: 0.062, color: ink))
        }
        neighbours(below(.kana, v(0.80, 0.775), v(0.08, 0.095), v(0.90, 0.895), v(0.044, 0.05), from: y1 + 0.06))
    }
}
