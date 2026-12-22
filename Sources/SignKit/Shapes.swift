import CoreGraphics
import Foundation

/// Arrows and marks as filled paths, y down.
enum Shapes {
    static func polygon(_ points: [(Double, Double)]) -> CGPath {
        let p = CGMutablePath()
        p.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
        p.closeSubpath()
        return p
    }

    enum Arrow {
        case thin                 // stem + open 90° head, traced from the magnet
        case solid                // heavy stem + filled head (metros)
        case slimTriangle         // JR Kyushu
        case dart                 // Hankyu: triangle with a notched back
        case chevrons(Int)        // open chevrons
    }

    static func arrow(_ kind: Arrow, in r: CGRect, pointing side: Side) -> CGPath {
        let path = CGMutablePath()
        // Drawn pointing left, tip at x = 0, in units of the box height.
        let l = r.width / r.height
        func add(_ pts: [(Double, Double)]) { path.addPath(polygon(pts)) }
        switch kind {
        case .thin:
            add([(0, 0.5), (0.48, 0), (0.735, 0), (0.385, 0.397), (l, 0.397), (l, 0.603), (0.385, 0.603), (0.735, 1), (0.48, 1)])
        case .solid:
            add([(0, 0.5), (0.56, 0), (0.56, 0.32), (l, 0.32), (l, 0.68), (0.56, 0.68), (0.56, 1)])
        case .slimTriangle:
            add([(0, 0.5), (l, 0), (l, 1)])
        case .dart:
            add([(0, 0.5), (l, 0), (l * 0.74, 0.5), (l, 1)])
        case let .chevrons(n):
            let head = 0.5, thick = 0.26
            let step = n > 1 ? (l - head - thick) / Double(n - 1) : 0
            for i in 0..<n {
                let x = Double(i) * step
                add([(x, 0.5), (x + head, 0), (x + head + thick, 0), (x + thick, 0.5), (x + head + thick, 1), (x + head, 1)])
            }
        }
        var t = side == .left
            ? CGAffineTransform(a: r.height, b: 0, c: 0, d: r.height, tx: r.minX, ty: r.minY)
            : CGAffineTransform(a: -r.height, b: 0, c: 0, d: r.height, tx: r.maxX, ty: r.minY)
        return path.copy(using: &t) ?? path
    }

    /// A straight-edged outline moved outwards by `d`, corners kept sharp.
    static func grown(_ path: CGPath, by d: Double) -> CGPath {
        var p: [CGPoint] = []
        path.applyWithBlock { e in
            if e.pointee.type == .moveToPoint || e.pointee.type == .addLineToPoint { p.append(e.pointee.points[0]) }
        }
        guard p.count > 2 else { return path }
        let area = p.indices.reduce(0) { $0 + p[$1].x * p[($1 + 1) % p.count].y - p[($1 + 1) % p.count].x * p[$1].y }
        let sign = area > 0 ? 1.0 : -1.0
        func normal(_ a: CGPoint, _ b: CGPoint) -> (Double, Double) {
            let l = max(1e-9, hypot(b.x - a.x, b.y - a.y))
            return (sign * (b.y - a.y) / l, -sign * (b.x - a.x) / l)
        }
        return polygon(p.indices.map { i in
            let m = normal(p[(i + p.count - 1) % p.count], p[i]), n = normal(p[i], p[(i + 1) % p.count])
            let k = d / max(0.05, 1 + m.0 * n.0 + m.1 * n.1)
            return (p[i].x + k * (m.0 + n.0), p[i].y + k * (m.1 + n.1))
        })
    }

    static let jrAspect = 1.85

    /// JR monogram, traced from the reference photo (1305 x 705 units).
    static func jrMonogram(in r: CGRect) -> CGPath {
        let p = CGMutablePath()
        func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: r.minX + x / 1305 * r.width, y: r.minY + y / 705 * r.height) }
        p.move(to: pt(0, 285))
        p.addLine(to: pt(165, 285))
        p.addLine(to: pt(165, 495))
        p.addCurve(to: pt(335, 550), control1: pt(165, 530), control2: pt(235, 550))
        p.addCurve(to: pt(505, 495), control1: pt(435, 550), control2: pt(505, 530))
        p.addLine(to: pt(505, 0))
        p.addLine(to: pt(1130, 0))
        p.addCurve(to: pt(1305, 226), control1: pt(1240, 0), control2: pt(1305, 95))
        p.addCurve(to: pt(1113, 455), control1: pt(1305, 360), control2: pt(1235, 455))
        p.addLine(to: pt(1305, 705))
        p.addLine(to: pt(1098, 705))
        p.addLine(to: pt(770, 292))
        p.addLine(to: pt(1095, 292))
        p.addCurve(to: pt(1135, 226), control1: pt(1122, 292), control2: pt(1135, 265))
        p.addCurve(to: pt(1095, 160), control1: pt(1135, 187), control2: pt(1122, 160))
        p.addLine(to: pt(670, 160))
        p.addLine(to: pt(670, 510))
        p.addCurve(to: pt(335, 705), control1: pt(670, 635), control2: pt(545, 705))
        p.addCurve(to: pt(0, 510), control1: pt(125, 705), control2: pt(0, 635))
        p.closeSubpath()
        return p
    }
}

extension RGB {
    func mixed(with other: RGB, _ t: Double) -> RGB { RGB(r + (other.r - r) * t, g + (other.g - g) * t, b + (other.b - b) * t) }
    func isClose(to o: RGB) -> Bool { abs(r - o.r) + abs(g - o.g) + abs(b - o.b) < 0.18 }
    /// Contrast ratio, WCAG.
    func contrast(_ o: RGB) -> Double { (max(luminance, o.luminance) + 0.05) / (min(luminance, o.luminance) + 0.05) }
}
