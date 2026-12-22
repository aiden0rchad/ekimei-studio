import CoreText
import Foundation
import Synchronization

/// One line of text as a template asks for it. Sizes are fractions of the sign height.
struct Line {
    enum Weight { case lead, bold, medium }
    var text: String
    var region: SignRegion
    var y: Double             // centre of the ink
    var h: Double             // ink height of 国
    var cap: Double           // cap height, used when the text is not CJK
    var color: RGB
    var weight = Weight.bold
    var track: Double? = 0.12 // em between glyphs; nil = by number of characters (lead names)
    var justify = false       // pairs only: align with the edges of the lead name

    init(_ text: String, _ region: SignRegion, y: Double, h: Double, cap: Double? = nil, color: RGB,
         weight: Weight = .bold, track: Double? = 0.12, justify: Bool = false) {
        self.text = text; self.region = region; self.y = y; self.h = h
        self.cap = cap ?? h * (weight == .lead ? 0.78 : 0.8)
        self.color = color; self.weight = weight; self.track = track; self.justify = justify
    }
}

/// Outlined text: x runs from 0 to `width`, y is down with 0 at the optical centre line.
struct Run {
    var path: CGPath
    var width: Double
    var top: Double, bottom: Double
    var size: Double          // achieved cap or ink height
    var condense = 1.0, shrink = 1.0
    var cjk = false
    var missing = false

    func scaled(_ s: Double) -> Run {
        var t = CGAffineTransform(scaleX: s, y: s)
        var r = self
        r.path = path.copy(using: &t) ?? path
        r.width *= s; r.top *= s; r.bottom *= s; r.size *= s
        return r
    }
}

enum Typography {
    static func isCJK(_ text: String) -> Bool {
        text.unicodeScalars.contains {
            switch $0.value {
            case 0x1100...0x11FF, 0x2E80...0x9FFF, 0xA960...0xA97F, 0xAC00...0xD7FF, 0xF900...0xFAFF, 0xFF00...0xFFEF, 0x20000...0x3FFFF: true
            default: false
            }
        }
    }

    // MARK: Fonts

    private struct FontKey: Hashable { var family: String; var weight: Double; var cjk: Bool }
    private struct FontBox: @unchecked Sendable { let font: CTFont }   // CTFont is immutable
    private static let cache = Mutex<[FontKey: FontBox]>([:])

    static func font(_ fonts: SignFonts, cjk: Bool, weight: Line.Weight) -> CTFont {
        let w: Double = switch weight {
        case .lead: cjk ? 0.56 : 0.4
        case .bold: cjk ? 0.4 : 0.35
        case .medium: cjk ? 0.3 : 0.23
        }
        return font(family: cjk ? fonts.japanese : fonts.latin, weight: w, cjk: cjk)
    }

    /// Condensed bold, for the numbers in badges.
    static var badgeFont: CTFont {
        cache.withLock { cache in
            let key = FontKey(family: "badge", weight: 0, cjk: false)
            if let hit = cache[key] { return hit }
            let box = FontBox(font: CTFontCreateWithName("HelveticaNeue-CondensedBold" as CFString, 100, nil))
            cache[key] = box
            return box
        }.font
    }

    private static func font(family: String, weight: Double, cjk: Bool) -> CTFont {
        let key = FontKey(family: family, weight: weight, cjk: cjk)
        // Looked up inside the lock: many simultaneous first requests to the font server can block each other for good.
        return cache.withLock { cache in
            if let hit = cache[key] { return hit }
            let box = FontBox(font: make(family: family, weight: weight, cjk: cjk))
            cache[key] = box
            return box
        }.font
    }

    private static func make(family: String, weight: Double, cjk: Bool) -> CTFont {
        let base = member(of: family, weight: weight)
            ?? member(of: cjk ? "Hiragino Sans" : "Helvetica Neue", weight: weight)
            ?? CTFontDescriptorCreateWithNameAndSize("HelveticaNeue-Bold" as CFString, 100)
        // Other scripts fall back to faces of a similar weight instead of the system's regular ones.
        let japanese = weight > 0.5 ? "HiraginoSans-W7" : "HiraginoSans-W6"
        let cascade = [japanese, "HelveticaNeue-Bold", "AppleSDGothicNeo-Bold", "PingFangSC-Semibold", "PingFangTC-Semibold",
                       "Thonburi-Bold", "KohinoorDevanagari-Bold", "GeezaPro-Bold", "ArialHebrew-Bold"]
            .map { CTFontDescriptorCreateWithNameAndSize($0 as CFString, 100) }
        var attributes: [CFString: Any] = [kCTFontCascadeListAttribute: cascade]
        if cjk {
            attributes[kCTFontFeatureSettingsAttribute] = [[kCTFontOpenTypeFeatureTag: "palt", kCTFontOpenTypeFeatureValue: 1]]
        }
        return CTFontCreateWithFontDescriptor(CTFontDescriptorCreateCopyWithAttributes(base, attributes as CFDictionary), 100, nil)
    }

    /// The upright, normal-width member of a family closest to a weight.
    private static func member(of family: String, weight: Double) -> CTFontDescriptor? {
        let query = CTFontDescriptorCreateWithAttributes([kCTFontFamilyNameAttribute: family] as CFDictionary)
        let mandatory = [kCTFontFamilyNameAttribute] as NSSet as CFSet
        guard let all = CTFontDescriptorCreateMatchingFontDescriptors(query, mandatory) as? [CTFontDescriptor] else { return nil }
        func distance(_ d: CTFontDescriptor) -> Double {
            let traits = CTFontDescriptorCopyAttribute(d, kCTFontTraitsAttribute) as? [CFString: Any] ?? [:]
            func value(_ k: CFString) -> Double { (traits[k] as? NSNumber)?.doubleValue ?? 0 }
            return abs(value(kCTFontWeightTrait) - weight) + 5 * abs(value(kCTFontSlantTrait)) + 5 * abs(value(kCTFontWidthTrait))
        }
        return all.min { distance($0) < distance($1) }
    }

    // MARK: Outlines

    /// Text at 100 pt, y up, baseline at 0. Tracking in em.
    static func outline(_ text: String, font: CTFont, tracking: Double) -> (path: CGPath, missing: Bool) {
        let string = NSMutableAttributedString(string: text, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTLigatureAttributeName as String): 0,
        ])
        if tracking != 0 {
            // A leading ASCII run counts as one character (JR難波), so it isn't spaced out.
            let ascii = text.prefix { $0.isASCII }.count
            for (i, index) in text.indices.enumerated() where i >= ascii - 1 {
                let next = text.index(after: index)
                if next == text.endIndex { break }
                string.addAttribute(NSAttributedString.Key(kCTKernAttributeName as String), value: tracking * 100, range: NSRange(index..<next, in: text))
            }
        }
        let path = CGMutablePath()
        var missing = false
        for run in CTLineGetGlyphRuns(CTLineCreateWithAttributedString(string)) as! [CTRun] {
            let face = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont
            if (CTFontCopyPostScriptName(face) as String).contains("LastResort") { missing = true }
            let n = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: n), positions = [CGPoint](repeating: .zero, count: n)
            CTRunGetGlyphs(run, CFRange(), &glyphs)
            CTRunGetPositions(run, CFRange(), &positions)
            for (glyph, p) in zip(glyphs, positions) {
                if let shape = CTFontCreatePathForGlyph(face, glyph, nil) {
                    path.addPath(shape, transform: CGAffineTransform(translationX: p.x, y: p.y))
                } else {
                    var g = glyph
                    if glyph == 0 || CTFontGetBoundingRectsForGlyphs(face, .default, &g, nil, 1).width > 0 { missing = true }  // e.g. emoji
                }
            }
        }
        return (path, missing)
    }

    private static func nameTracking(_ text: String) -> Double {
        let ascii = text.prefix { $0.isASCII }.count
        switch text.count - max(0, ascii - 1) {
        case ...1: return 0
        case 2: return 0.69   // plus the glyphs' own side bearings
        case 3: return 0.38
        case 4: return 0.12
        default: return 0.02
        }
    }

    /// Fits a line into a width: natural tracking, then tighter, then condensed, then smaller.
    static func shape(_ line: Line, fonts: SignFonts, width: Double, scale: Double = 1) -> Run? {
        let cjk = isCJK(line.text)
        let face = font(fonts, cjk: cjk, weight: line.weight)
        let target = (cjk ? line.h : line.cap) * scale
        guard !line.text.isEmpty, target > 0, width > 0 else { return nil }
        // Reference box: 国 for CJK, H-height for everything else.
        var low = 0.0, high = Double(CTFontGetCapHeight(face))
        if cjk {
            let box = outline("国", font: face, tracking: 0).path.boundingBoxOfPath
            low = box.minY; high = box.maxY
        }
        guard high - low > 1 else { return nil }
        let unit = target / (high - low)
        // Squeezed Latin capitals look cheap long before kanji do.
        let minCondense = cjk ? 0.72 : line.weight == .lead ? 0.92 : 0.82

        func measure(_ text: String, tracking: Double) -> (path: CGPath, box: CGRect, missing: Bool) {
            let o = outline(text, font: face, tracking: tracking)
            return (o.path, o.path.isEmpty ? .zero : o.path.boundingBoxOfPath, o.missing)
        }
        func place(_ parts: [(path: CGPath, box: CGRect, missing: Bool)], unit: Double, leading: Double) -> Run {
            let widest = parts.map(\.box.width).max() ?? 0
            let natural = widest * unit
            let condense = max(minCondense, min(1, width / max(natural, 1e-9)))
            let shrink = min(1, width / max(natural * condense, 1e-9))
            let sx = unit * condense * shrink, sy = unit * shrink
            let path = CGMutablePath()
            for (i, p) in parts.enumerated() {
                let centre = (Double(i) - Double(parts.count - 1) / 2) * leading * (high - low) * sy
                let t = CGAffineTransform(a: sx, b: 0, c: 0, d: -sy, tx: ((widest - p.box.width) / 2 - p.box.minX) * sx, ty: centre + (low + high) / 2 * sy)
                path.addPath(p.path, transform: t)
            }
            let box = path.boundingBoxOfPath
            return Run(path: path, width: widest * sx, top: box.minY, bottom: box.maxY, size: (high - low) * sy,
                       condense: condense, shrink: shrink, cjk: cjk, missing: parts.contains { $0.missing })
        }

        let natural = cjk ? (line.track ?? nameTracking(line.text)) : 0
        var one = measure(line.text, tracking: natural)
        guard one.box.width > 0 else { return nil }
        if natural > 0, one.box.width * unit > width {
            // Tracking is linear in width, so the exact value that fits can be solved for.
            let tight = measure(line.text, tracking: 0)
            let slack = (width / unit - tight.box.width) / (one.box.width - tight.box.width)
            one = slack > 0 ? measure(line.text, tracking: natural * min(1, slack) * 0.999) : tight
        }
        let single = place([one], unit: unit, leading: 0)
        guard line.weight == .lead, single.shrink < (cjk ? 0.45 : 0.55), let halves = split(line.text, cjk: cjk) else { return single }
        let parts = halves.map { measure($0, tracking: cjk ? 0.02 : 0) }
        let double = place(parts, unit: unit * (cjk ? 0.48 : 0.5), leading: cjk ? 1.22 : 1.72)
        return double.size > single.size * 0.95 ? double : single
    }

    /// The most even two-line break: at a space or after a hyphen, or anywhere in CJK text without spaces.
    private static func split(_ text: String, cjk: Bool) -> [String]? {
        var cuts = text.indices.dropFirst().filter { i in
            let before = text[text.index(before: i)]
            return text[i] == " " || (before == "-" || before == "・" || before == "の")
        }
        if cuts.isEmpty && cjk { cuts = Array(text.indices.dropFirst(2).dropLast()) }
        guard let cut = cuts.min(by: { worst($0) < worst($1) }) else { return nil }
        func worst(_ i: String.Index) -> Int { max(text[..<i].count, text[i...].count) }
        return [text[..<cut], text[cut...]].map { $0.trimmingCharacters(in: .whitespaces) }
    }
}
