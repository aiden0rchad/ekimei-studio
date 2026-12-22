import Foundation
import SignKit

/// Size rules shared by the millimetre and ratio fields.
enum SizeMath {
    struct Result: Equatable { var size: SignSize; var note: String? }
    enum Side: String, Codable, CaseIterable { case width, height }

    static func round1(_ v: Double) -> Double { (v * 10).rounded() / 10 }

    /// "34.3", "60"
    static func text(_ v: Double) -> String { v.formatted(.number.precision(.fractionLength(0...1)).grouping(.never)) }
    static func label(_ s: SignSize) -> String { "\(text(s.width)) × \(text(s.height)) mm" }

    /// Accepts "34.3", "34,3" and "34.3 mm".
    static func parse(_ s: String) -> Double? {
        let t = s.lowercased().replacingOccurrences(of: "mm", with: "").replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        guard let v = Double(t), v.isFinite, v > 0 else { return nil }
        return v
    }

    private static func clamp(_ v: Double, _ r: ClosedRange<Double>) -> Double { min(max(v, r.lowerBound), r.upperBound) }
    private static let limits = "Signs can be from 20 × 15 mm up to 400 × 320 mm, the largest that fits the printer bed."

    /// Sets one side. With `ratio` (width / height) the other side follows; otherwise it moves only if the shape would be impossible.
    static func set(_ side: Side, to value: Double, of size: SignSize, ratio: Double?) -> Result {
        var s = size, note: String?
        if let ratio { return fit(ratio: ratio, side, value, corner: size.cornerRadius) }
        switch side {
        case .width:
            s.width = clamp(round1(value), SignSize.allowedWidth)
            if s.width != round1(value) { note = limits }
            let h = clamp(s.height, ceil1(s.width / 6)...max(ceil1(s.width / 6), s.width))
            if h != s.height { note = note ?? shapeNote("Height", h, wide: s.width > s.height); s.height = clamp(h, SignSize.allowedHeight) }
        case .height:
            s.height = clamp(round1(value), SignSize.allowedHeight)
            if s.height != round1(value) { note = limits }
            let w = clamp(s.width, s.height...(s.height * 6))
            if w != s.width { note = note ?? shapeNote("Width", w, wide: s.width > s.height); s.width = clamp(w, SignSize.allowedWidth) }
        }
        s.cornerRadius = corner(s.cornerRadius, in: s)
        return Result(size: s, note: note)
    }

    /// A size with an exact ratio from one side.
    static func fit(ratio: Double, _ side: Side, _ value: Double, corner radius: Double) -> Result {
        let r = clamp(ratio, SignSize.allowedAspect)
        var note = r == ratio ? nil : "Ratios can be from 1 : 1 to 6 : 1."
        // Every width in this range gives a height that is allowed too.
        let low = max(SignSize.allowedWidth.lowerBound, SignSize.allowedHeight.lowerBound * r)
        let high = min(SignSize.allowedWidth.upperBound, SignSize.allowedHeight.upperBound * r)
        let wanted = side == .width ? value : value * r, w = clamp(wanted, low...high)
        if abs(w - wanted) > 0.05 {
            note = w < wanted ? "Largest that fits the printer bed at this shape is \(text(w)) × \(text(w / r)) mm."
                : "Smallest at this shape is \(text(w)) × \(text(w / r)) mm."
        }
        var s = SignSize(width: round1(w), height: round1(w / r), cornerRadius: radius)
        s.cornerRadius = corner(radius, in: s)
        return Result(size: s, note: note)
    }

    static func corner(_ r: Double, in s: SignSize) -> Double { clamp(r.isFinite ? r : 0, 0...min(s.width, s.height) / 2) }

    private static func ceil1(_ v: Double) -> Double { (v * 10 - 1e-9).rounded(.up) / 10 }
    private static func shapeNote(_ what: String, _ v: Double, wide: Bool) -> String {
        "\(what) is now \(text(v)) mm: signs are at least as wide as they are tall, and at most 6 times as wide."
    }

    /// 60 × 40 reads better as 3 : 2 than 1.5 : 1.
    static func ratioPair(_ s: SignSize) -> (Double, Double) {
        for (a, b) in common where abs(s.aspect - a / b) < 0.006 { return (a, b) }
        return ((s.aspect * 100).rounded() / 100, 1)
    }
    static let common: [(Double, Double)] = [(1, 1), (3, 2), (16, 9), (2, 1), (3, 1), (3.5, 1), (4, 1)]
}
