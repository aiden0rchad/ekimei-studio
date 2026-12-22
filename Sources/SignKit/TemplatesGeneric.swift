import CoreGraphics

extension Canvas {
    mutating func midBand() {
        background()
        let y0 = v(0.565, 0.57), y1 = v(0.70, 0.705), inset = 0.04 * W, h = y1 - y0
        pointedBand(y0, y1, inset: inset, band)
        if !accent.isClose(to: band) { disc(W / 2, (y0 + y1) / 2, d: h * 0.74, accent) }
        mark(x: m, y: v(0.055, 0.08), h: v(0.07, 0.10), maxWidth: 0.22 * W)
        generalName(v(0.23, 0.22), v(0.22, 0.25), v(0.445, 0.455), floor: y0 - 0.03)
        neighbours(below(.kana, v(0.80, 0.81), v(0.08, 0.095), v(0.905, 0.92), v(0.043, 0.05), from: y1 + 0.03))
    }

    mutating func thinLine() {
        background()
        let y = v(0.62, 0.625), t = v(0.035, 0.045), d = v(0.085, 0.10)
        bar(y - t / 2, y + t / 2, band)
        disc(W / 2, y, d: d * 1.45, bg)
        disc(W / 2, y, d: d, accent)
        mark(x: m, y: v(0.055, 0.08), h: v(0.07, 0.10), maxWidth: 0.22 * W)
        generalName(v(0.235, 0.225), v(0.22, 0.25), v(0.455, 0.465), floor: y - d * 0.75 - 0.015)
        let style = below(.kana, v(0.785, 0.785), v(0.08, 0.095), v(0.895, 0.905), v(0.043, 0.05), from: y + 0.06)
        arrows(.thin, y: style.mid, inset: m, w: v(0.13, 0.18), h: v(0.09, 0.12), band)
        neighbours(style.with { $0.inset = m + v(0.16, 0.23) })
    }

    /// Lead with badge, the other two scripts on one line.
    private mutating func generalName(_ y: Double, _ h: Double, _ y2: Double, floor: Double) {
        stack([big(y, h), .pair(secondLine(y2, v(0.074, 0.09)), thirdLine(y2, cap: v(0.066, 0.078)))], area: 0.05...floor,
              badge: BadgeSlot(side: .left, size: v(0.2, 0.25)))
    }

    mutating func topBand() {
        background()
        let top = v(0.17, 0.19), rule = v(0.67, 0.68)
        titleStrip(top, band)
        stack([big(v(0.36, 0.37), v(0.215, 0.235)), .pair(secondLine(v(0.56, 0.58), v(0.072, 0.082)), thirdLine(v(0.56, 0.58), cap: v(0.064, 0.072)))],
              area: (top + 0.03)...(rule - 0.03), badge: BadgeSlot(side: .left, size: v(0.2, 0.24)))
        bar(rule - 0.005, rule + 0.005, ink.mixed(with: bg, 0.55), from: m, to: W - m)
        let style = below(.kana, v(0.795, 0.79), v(0.08, 0.095), v(0.90, 0.905), v(0.043, 0.05), from: rule + 0.03)
        arrows(.thin, y: style.mid, inset: m, w: v(0.13, 0.18), h: v(0.09, 0.12), band)
        neighbours(style.with { $0.inset = m + v(0.16, 0.23) })
    }

    mutating func panel() {
        background(band)
        let rule = v(0.65, 0.66), t = v(0.012, 0.014)
        // Rounded rule: friendlier, like a tram stop.
        fill(CGPath(roundedRect: CGRect(x: m, y: rule - t / 2, width: W - 2 * m, height: t), cornerWidth: t / 2, cornerHeight: t / 2, transform: nil), onBand)
        disc(W / 2, rule, d: v(0.075, 0.085), band)
        disc(W / 2, rule, d: v(0.045, 0.05), onBand)
        mark(x: m, y: v(0.06, 0.085), h: v(0.07, 0.10), color: onBand, maxWidth: 0.22 * W)
        stack([big(v(0.265, 0.25), v(0.225, 0.255), onBand),
               .pair(secondLine(v(0.49, 0.495), v(0.076, 0.09), onBand), thirdLine(v(0.49, 0.495), cap: v(0.068, 0.078), onBand))],
              area: 0.05...(rule - 0.06), badge: BadgeSlot(side: .left, size: v(0.2, 0.25), backdrop: band))
        let style = below(.kana, v(0.785, 0.785), v(0.08, 0.095), v(0.895, 0.905), v(0.044, 0.05), from: rule + 0.045)
        arrows(.thin, y: style.mid, inset: m, w: v(0.13, 0.18), h: v(0.09, 0.12), onBand)
        neighbours(style.with { $0.inset = m + v(0.16, 0.23); $0.color = onBand })
    }

    // MARK: Historic

    mutating func jnr() {
        background()
        classic(inset: 0)
    }

    /// `inset` moves everything in, for the wooden frame.
    private mutating func classic(inset f: Double) {
        let k = 1 - 2 * f   // vertical scale inside the frame
        func y(_ v: Double) -> Double { f + v * k }
        let side = max(m * 0.95, f + 0.05), rule = y(v(0.70, 0.695)), t = 0.013, head = v(0.13, 0.17), hh = v(0.034, 0.04)
        for s in Side.allCases {
            let live = isLive(s)
            bar(rule - t / 2, rule + t / 2, ink, from: s == .left ? side + (live ? head * 0.7 : 0) : W / 2, to: s == .left ? W / 2 : W - side - (live ? head * 0.7 : 0))
            if live { arrow(.slimTriangle, s, x0: x(s, side), y: rule, w: head, h: hh, ink) }
        }
        if !(design.left + design.right).isEmpty {
            bar(rule, y(0.93), ink, from: W / 2 - t / 2, to: W / 2 + t / 2)
            block(CGRect(x: W / 2 - t / 2, y: rule, width: t, height: y(0.93) - rule))
        }
        if let number { drawBadge(number, x: W - side - 0.1 * k, y: y(0.17), size: 0.18 * k, region: .number) }
        markIfRoom(x: side, y: y(0.07), h: 0.075 * k)
        let address = design.locality.isEmpty ? "" : Typography.isCJK(design.locality) ? "（\(design.locality)）" : "(\(design.locality))"
        var lead = big(y(v(0.20, 0.195)), v(0.205, 0.215) * k)
        // Wider than usual: hand-lettered boards spread the name across the panel.
        if Typography.isCJK(lead.parts[0].text), lead.parts[0].text.count <= 4 { lead.parts[0].track = lead.parts[0].text.count == 2 ? v(1.15, 1.9) : lead.parts[0].text.count == 3 ? v(0.6, 1.1) : v(0.25, 0.6) }
        stack([lead, .line(secondLine(y(v(0.40, 0.395)), 0.09 * k, track: v(0.9, 1.2))), .line(thirdLine(y(v(0.515, 0.505)), cap: 0.06 * k, caps: true)),
               .line(Line(address, .locality, y: y(v(0.61, 0.605)), h: 0.05 * k, color: ink, weight: .medium, track: 0.05))],
              area: y(0.05)...(rule - 0.03), from: side, to: W - side)
        neighbours(NeighbourStyle(y1: y(0.80), h1: v(0.078, 0.085) * k, y2: y(v(0.905, 0.91)), cap2: v(0.042, 0.045) * k, area: (rule + 0.035)...y(0.965),
                                  inset: side, bareInset: side, color: ink, caps: true, centred: true, reach: W / 2 - 0.05))
    }

    mutating func rural() {
        background()
        // Wooden frame: posts and rails with simple grain.
        let f = v(0.055, 0.075), light = RGB(0.55, 0.38, 0.24), dark = RGB(0.40, 0.26, 0.15), o = Self.overflow
        bar(0, f, light); bar(1 - f, 1, light)
        for s in Side.allCases { bar(0, 1, light, from: s == .left ? nil : W - f, to: s == .left ? f : nil) }
        let g = 0.0055
        for (i, t) in [0.24, 0.52, 0.80].enumerated() {
            for (base, sign) in [(0.0, 1.0), (1.0, -1.0)] {
                // Rails: long, slightly wandering lines, broken at different places.
                let y = base + sign * f * t, cut = W * [0.63, 0.34, 0.78][i], bow = sign * f * [0.05, -0.05, 0.04][i]
                for (a, b) in [(f, cut), (cut + 0.05, W - f)] { grain(CGPoint(x: a, y: y), CGPoint(x: b, y: y), bend: CGVector(dx: 0, dy: bow), g, dark) }
            }
            for s in Side.allCases {
                let gx = x(s, f * t), cut = [0.55, 0.30, 0.72][i], bow = f * [0.05, -0.05, 0.04][i]
                for (a, b) in [(-o, cut), (cut + 0.04, 1 + o)] { grain(CGPoint(x: gx, y: a), CGPoint(x: gx, y: b), bend: CGVector(dx: bow, dy: 0), g, dark) }
            }
        }
        // Mitre-free joints and the shadow line where the board sits in the frame.
        for s in Side.allCases {
            for y in [f, 1 - f] { bar(y - g / 2, y + g / 2, dark, from: min(x(s, 0), x(s, f)), to: max(x(s, 0), x(s, f))) }
            bar(f, 1 - f, dark, from: x(s, f) - 0.005, to: x(s, f) + 0.005)
        }
        bar(f - 0.005, f + 0.005, dark, from: f, to: W - f)
        bar(1 - f - 0.005, 1 - f + 0.005, dark, from: f, to: W - f)
        classic(inset: f)
    }

    private mutating func grain(_ a: CGPoint, _ b: CGPoint, bend: CGVector, _ width: Double, _ color: RGB) {
        let p = CGMutablePath()
        p.move(to: a)
        p.addCurve(to: b, control1: CGPoint(x: a.x + (b.x - a.x) * 0.33 + bend.dx * 3, y: a.y + (b.y - a.y) * 0.33 + bend.dy * 3),
                   control2: CGPoint(x: a.x + (b.x - a.x) * 0.66 - bend.dx * 3, y: a.y + (b.y - a.y) * 0.66 - bend.dy * 3))
        fill(p.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 2), color)
    }
}
