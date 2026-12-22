import CoreGraphics
import CoreText
import Foundation

/// Station number badges. `height` is the height of the badge itself, without JR East's black wrapper.
enum Badge {
    static func size(_ n: StationNumber, height h: Double) -> CGSize {
        switch n.shape {
        case .rect: CGSize(width: max(1.25, textAspect(n.symbol + n.number) * 0.62 + 0.42) * h, height: h)
        case .split: CGSize(width: (n.symbol.isEmpty || n.number.isEmpty ? 1.1 : 1.75) * h, height: h)
        default: CGSize(width: h, height: h)
        }
    }

    static func draw(_ n: StationNumber, centre c: CGPoint, height h: Double, ringStroke: Double, backdrop: RGB) -> ([SignElement], CGRect) {
        var out: [SignElement] = []
        let s = size(n, height: h)
        let r = CGRect(x: c.x - s.width / 2, y: c.y - s.height / 2, width: s.width, height: s.height)
        let dark = RGB.ink

        func round(_ rect: CGRect, _ radius: Double) -> CGPath {
            CGPath(roundedRect: rect, cornerWidth: min(radius, rect.width / 2, rect.height / 2), cornerHeight: min(radius, rect.width / 2, rect.height / 2), transform: nil)
        }
        func fill(_ p: CGPath, _ color: RGB) { out.append(.fill(p, color, evenOdd: false)) }
        func text(_ t: String, _ color: RGB, x: Double = 0, y: Double, cap: Double, width: Double) {
            if let p = glyphs(t, cap: cap * h, maxWidth: width * h, centre: CGPoint(x: c.x + x * h, y: c.y + y * h)) { fill(p, color) }
        }
        /// Letters over number, or the one that exists, centred.
        func stacked(_ a: RGB, _ b: RGB, letter: Double, digit: Double, width: Double, gap: Double = 0.075) {
            if n.symbol.isEmpty || n.number.isEmpty {
                text(n.symbol + n.number, a, y: 0, cap: max(letter, digit) * 1.15, width: width)
            } else {
                let total = letter + gap + digit
                text(n.symbol, a, y: -total / 2 + letter / 2, cap: letter, width: width * 0.92)
                text(n.number, b, y: total / 2 - digit / 2, cap: digit, width: width)
            }
        }

        switch n.shape {
        case .ring:
            fill(CGPath(ellipseIn: r, transform: nil), n.color)
            fill(CGPath(ellipseIn: r.insetBy(dx: ringStroke * h, dy: ringStroke * h), transform: nil), .white)
            let inner = 1 - 2 * ringStroke
            stacked(dark, dark, letter: 0.29 * inner, digit: 0.38 * inner, width: 0.70 * inner, gap: 0.09 * inner)
        case .square:
            fill(round(r, 0.2 * h), n.color)
            fill(round(r.insetBy(dx: 0.1 * h, dy: 0.1 * h), 0.11 * h), .white)
            stacked(dark, dark, letter: 0.24, digit: 0.34, width: 0.64)
        case .filledSquare:
            fill(round(r, 0.2 * h), .white)
            fill(round(r.insetBy(dx: 0.055 * h, dy: 0.055 * h), 0.15 * h), n.color)
            stacked(n.color.readableInk, n.color.readableInk, letter: 0.24, digit: 0.36, width: 0.68)
        case .header:
            fill(round(r, 0.14 * h), n.color)
            if n.symbol.isEmpty || n.number.isEmpty {
                text(n.symbol + n.number, n.color.readableInk, y: 0, cap: 0.42, width: 0.76)
            } else {
                let split = r.minY + 0.42 * h, inset = 0.055 * h, radius = 0.085 * h
                let lower = CGMutablePath()
                let box = CGRect(x: r.minX + inset, y: split, width: r.width - 2 * inset, height: r.maxY - inset - split)
                lower.move(to: CGPoint(x: box.minX, y: box.minY))
                lower.addLine(to: CGPoint(x: box.maxX, y: box.minY))
                lower.addArc(tangent1End: CGPoint(x: box.maxX, y: box.maxY), tangent2End: CGPoint(x: box.minX, y: box.maxY), radius: radius)
                lower.addArc(tangent1End: CGPoint(x: box.minX, y: box.maxY), tangent2End: CGPoint(x: box.minX, y: box.minY), radius: radius)
                lower.closeSubpath()
                fill(lower, .white)
                text(n.symbol, n.color.readableInk, y: -0.28, cap: 0.25, width: 0.72)
                text(n.number, dark, y: 0.182, cap: 0.36, width: 0.7)
            }
        case .filledCircle:
            // On a panel of its own colour the disc turns white.
            let inverted = n.color.isClose(to: backdrop) || n.color.contrast(backdrop) < 1.35
            fill(CGPath(ellipseIn: r, transform: nil), inverted ? .white : n.color)
            let color = inverted ? n.color : n.color.readableInk
            stacked(color, color, letter: 0.23, digit: 0.32, width: 0.66)
        case .rect:
            fill(CGPath(rect: r, transform: nil), n.color)
            text(n.symbol + n.number, n.color.readableInk, y: 0, cap: 0.62, width: s.width / h - 0.3)
        case .split:
            let edge = 0.07 * h, whole = n.symbol.isEmpty || n.number.isEmpty
            fill(CGPath(rect: r, transform: nil), n.color)
            if whole {
                text(n.symbol + n.number, n.color.readableInk, y: 0, cap: 0.55, width: s.width / h - 0.25)
            } else {
                let half = s.width / 2
                fill(CGPath(rect: CGRect(x: c.x, y: r.minY + edge, width: half - edge, height: h - 2 * edge), transform: nil), .white)
                text(n.symbol, n.color.readableInk, x: -half / 2 / h, y: 0, cap: 0.52, width: half / h - 0.2)
                text(n.number, dark, x: (half - edge) / 2 / h, y: 0, cap: 0.52, width: half / h - 0.24)
            }
        }
        return (out, r)
    }

    /// JR East: the badge in a black box with the three-letter code above it. `height` is the whole box.
    static func codeWrapped(_ n: StationNumber, centre c: CGPoint, height h: Double) -> ([SignElement], CGRect) {
        let w = h * codeAspect, box = CGRect(x: c.x - w / 2, y: c.y - h / 2, width: w, height: h)
        let pad = w * 0.075, inner = w - 2 * pad
        var out: [SignElement] = [.fill(CGPath(roundedRect: box, cornerWidth: w * 0.17, cornerHeight: w * 0.17, transform: nil), .ink, evenOdd: false)]
        let band = h - pad - inner
        if let p = glyphs(n.code, cap: band * 0.62, maxWidth: inner * 0.92, centre: CGPoint(x: c.x, y: box.minY + band / 2 + band * 0.04)) {
            out.append(.fill(p, .white, evenOdd: false))
        }
        out += draw(n, centre: CGPoint(x: c.x, y: box.maxY - pad - inner / 2), height: inner, ringStroke: 0.16, backdrop: .ink).0
        return (out, box)
    }
    static let codeAspect = 0.78

    // MARK: Text

    private static func textAspect(_ t: String) -> Double {
        let (path, cap) = outline(t)
        return path.isEmpty || cap <= 0 ? 0 : path.boundingBoxOfPath.width / cap
    }

    private static func outline(_ t: String) -> (CGPath, Double) {
        let face = Typography.badgeFont
        return (Typography.outline(t, font: face, tracking: 0).path, Double(CTFontGetCapHeight(face)))
    }

    /// Condensed bold figures, optically centred on their real ink; squeezed, then scaled, to the width.
    private static func glyphs(_ t: String, cap: Double, maxWidth: Double, centre: CGPoint) -> CGPath? {
        let (path, height) = outline(t)
        guard !path.isEmpty, height > 0 else { return nil }
        let box = path.boundingBoxOfPath
        let unit = cap / max(height, Typography.isCJK(t) ? box.height : 0)
        let squeeze = min(1, maxWidth / (box.width * unit))
        let sx = unit * squeeze, sy = unit * max(squeeze, min(1, squeeze * 1.25))
        var m = CGAffineTransform(a: sx, b: 0, c: 0, d: -sy, tx: centre.x - box.midX * sx, ty: centre.y + (Typography.isCJK(t) ? box.midY : height / 2) * sy)
        return path.copy(using: &m)
    }
}
