import CoreGraphics

extension Canvas {
    /// Strip along the top edge with the line name, and the operator at its right end. Every strip uses the same three sizes.
    mutating func titleStrip(_ height: Double, _ color: RGB) {
        bar(0, height, color)
        let y = height * 0.53, title = lineTitle, area = 0...height
        func small(_ text: String, _ region: SignRegion, _ weight: Line.Weight) -> Line {
            Line(text, region, y: y + height * 0.02, h: height * 0.38, cap: height * 0.31, color: onBand, weight: weight, track: 0.02)
        }
        if case let .text(text) = design.mark {
            put(small(text.clean, .mark, .bold), align: title.isEmpty ? .left : .right, from: title.isEmpty ? m : W * 0.55, to: W - m, area: area)
        } else {
            mark(x: title.isEmpty ? m : W - m, y: y - height * 0.27, h: height * 0.54, align: title.isEmpty ? .left : .right, color: onBand)
        }
        guard !title.isEmpty,
              let box = put(Line(title, .lineName, y: y, h: height * 0.52, cap: height * 0.42, color: onBand, track: 0.06), align: .left, from: m, to: W - m, area: area) else { return }
        // The romaji only if it can be read: at (almost) full size, and not under 5.5 pt.
        let latin = small(design.lineName.romaji, .lineName, .medium)
        guard !latin.text.isEmpty, latin.text != title,
              let (run, x) = fit(latin, align: .left, anchor: box.maxX, box.maxX + 0.05, W - m),
              run.shrink > 0.93, run.size * design.size.height >= 5.5 * 0.2469 else { return }
        emit(run, latin, x: x, y: latin.y)
    }

    /// Wide metro headers: ring and name in the middle, neighbours in the corners below.
    private mutating func metroHeader(below top: Double, ringStroke: Double) {
        stack([big(top + 0.195, 0.265), .pair(secondLine(top + 0.42, 0.085), thirdLine(top + 0.42, cap: 0.078))], area: (top + 0.035)...0.67,
              badge: BadgeSlot(size: 0.30, ringStroke: ringStroke))
        let style = below(.kanji, 0.79, 0.105, 0.905, 0.053, from: 0.70)
        arrows(.solid, y: style.mid, inset: m, w: 0.18, h: 0.16, ink)
        neighbours(style.with { $0.inset = m + 0.24; $0.badge = 0.19; $0.ringStroke = ringStroke })
    }

    mutating func tokyoMetro() {
        background()
        if long {
            bar(0, 0.09, band)
            nameplate(top: 0.15, h: 0.10, y: 0.15)
            metroHeader(below: 0.09, ringStroke: 0.16)
            return
        }
        bar(0.64, 0.70, band)
        nameplate(top: 0.05, h: 0.06)
        stack([big(0.262, 0.22), .line(secondLine(0.445, 0.06)), .line(thirdLine(0.55, cap: 0.072))], area: 0.05...0.625,
              badge: BadgeSlot(size: 0.25), from: m + 0.045, to: W - m - 0.045)
        let style = below(.kanji, 0.80, 0.085, 0.905, 0.042, from: 0.725)
        arrows(.solid, y: style.mid, inset: m * 0.8, w: 0.098, h: 0.088, ink)
        neighbours(style.with { $0.inset = m * 0.8 + 0.135; $0.badge = 0.145 })
    }

    mutating func toei() {
        background()
        if long {
            titleStrip(0.18, band)
            metroHeader(below: 0.18, ringStroke: 0.105)
            return
        }
        titleStrip(0.13, band)
        stack([big(0.31, 0.22), .pair(secondLine(0.52, 0.068), thirdLine(0.52, cap: 0.062))], area: 0.16...0.625,
              badge: BadgeSlot(size: 0.25, ringStroke: 0.105))
        bar(0.64, 0.655, band)
        let style = below(.kanji, 0.775, 0.088, 0.885, 0.043, from: 0.685)
        arrows(.solid, y: style.mid, inset: m * 0.8, w: 0.115, h: 0.106, ink)
        neighbours(style.with { $0.inset = m * 0.8 + 0.15; $0.badge = 0.145; $0.ringStroke = 0.105 })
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
        nameplate(top: v(0.055, 0.06), h: v(0.07, 0.1))
        stack([big(v(0.235, 0.185), v(0.21, 0.225)), .line(secondLine(v(0.403, 0.365), v(0.062, 0.075)))], area: 0.045...(y0 - 0.02),
              badge: BadgeSlot(side: .right, size: v(0.12, 0.15), nameCentredWhenLong: true))
        caption(y0, y1, cap: v(0.08, 0.088))
        neighbours(below(.kana, v(0.765, 0.755), v(0.078, 0.095), v(0.88, 0.885), v(0.044, 0.052), from: y1 + 0.03).with { $0.badge = v(0.085, 0.1) })
    }
}
