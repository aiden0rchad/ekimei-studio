import CoreText
import Foundation
import Synchronization

/// One line of text as a template asks for it. Sizes are fractions of the sign height.
struct Line {
    enum Weight { case lead, bold, medium }
    enum Wrap { case never, needed, always }
    var text: String
    var region: SignRegion
    var y: Double             // centre of the ink
    var h: Double             // ink height of 国
    var cap: Double           // cap height, used when the text is not CJK
    var color: RGB
    var weight = Weight.bold
    var track: Double? = 0.12 // em between glyphs; nil = by number of characters (lead names)
    var wraps = Wrap.needed   // lead names only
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
    var lines = 1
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
        let minCondense = cjk ? 0.72 : line.weight == .lead ? 0.92 : 0.78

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
                       condense: condense, shrink: shrink, lines: parts.count, cjk: cjk, missing: parts.contains { $0.missing })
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
        guard line.weight == .lead, line.wraps == .always || line.wraps == .needed && single.shrink < (cjk ? 0.45 : 0.55), let halves = split(line.text, cjk: cjk) else { return single }
        let parts = halves.map { measure($0, tracking: cjk ? 0.02 : 0) }
        let double = place(parts, unit: unit * (cjk ? 0.48 : 0.5), leading: cjk ? 1.22 : 1.72)
        return line.wraps == .always || double.size > single.size * 0.95 ? double : single
    }

    /// The best two-line break, or nil if there is none: Latin text at a space or after a hyphen, Japanese by `cost`.
    static func split(_ text: String, cjk: Bool) -> [String]? {
        guard text.count > 1 else { return nil }
        let chars = Array(text), words = cjk ? wordStarts(chars) : []
        let costs = (1..<chars.count).compactMap { i -> (cut: Int, cost: Double)? in
            let balance = max(em(chars[..<i]), em(chars[i...]))
            if chars[i] == " " || chars[i - 1] == "-" { return (i, balance) }
            return cjk ? cost(of: i, in: chars, words: words).map { (i, balance + $0) } : nil
        }
        guard let cut = costs.min(by: { $0.cost < $1.cost })?.cut else { return nil }
        return [chars[..<cut], chars[cut...]].map { String($0).trimmingCharacters(in: .whitespaces) }
    }

    private static func em(_ s: ArraySlice<Character>) -> Double { s.reduce(0) { $0 + ($1.isASCII ? 0.55 : 1) } }

    private enum Script { case kanji, hiragana, katakana, other }

    private static func script(_ c: Character) -> Script {
        switch c.unicodeScalars.first!.value {
        case 0x3041...0x309F: .hiragana
        case 0x30A0...0x30FA, 0x30FC...0x30FF, 0xFF66...0xFF9F: "ヶヵ".contains(c) ? .kanji : .katakana   // 霞ヶ関 is one word
        case 0x3005...0x3007, 0x3400...0x9FFF, 0xF900...0xFAFF, 0x20000...0x3FFFF: .kanji
        default: .other
        }
    }

    /// Characters that never begin a line, and those that never end one.
    static let noStart = Set("ーぁぃぅぇぉっゃゅょゎァィゥェォッャュョヮヵヶ々ゝゞヽヾ、。，．・：；！？!?,.:;)]}）］｝〕〉》」』】〜～゛゜")
    static let noEnd = Set("([{（［｛〔〈《「『【")

    /// Price of a break before character `i`, in characters of imbalance; nil where it is forbidden. Breaks inside a kana word cost so
    /// much that they only happen when there is no other.
    private static func cost(of i: Int, in s: [Character], words: Set<Int>) -> Double? {
        let a = s[i - 1], b = s[i]
        if noStart.contains(b) || noEnd.contains(a) { return nil }
        if a == "・" || a == " " { return 0 }
        // A single character, or a bare まえ, looks lost on its own line.
        let lonely = i == 1 || i == s.count - 1 ? 3.0 : String(s[i...]) == "まえ" ? 1 : 0
        if words.contains(i) { return lonely }
        switch (script(a), script(b)) {
        case (.kanji, .kanji): return lonely + 1.5
        case (.kanji, .hiragana): return lonely + 4        // mostly an ending or の
        case (.hiragana, .kanji), (.hiragana, .katakana), (.kanji, .katakana), (.katakana, .kanji): return lonely
        case (.katakana, .hiragana): return lonely + 2
        case (.hiragana, .hiragana) where a == "の" && i > 2: return lonely + 6
        case (.hiragana, .hiragana), (.katakana, .katakana):
            // Not in the middle of a syllable: before ん, or before the second half of a long vowel.
            return 100 + ("んンうウ".contains(b) ? 20 : "いイ".contains(b) || "っッ".contains(a) ? 5 : 0)
        default: return lonely + 1
        }
    }

    /// Words that station names are commonly built from. Read from the end, because that's where they pile up (…市役所前, …こうこうまえ).
    private static let endings = [
        "まえ", "こうこう", "ちゅうがっこう", "しょうがっこう", "がっこう", "だいがく", "がくえん", "がくいん", "こうえん", "どうぶつえん", "びょういん", "しやくしょ", "くやくしょ",
        "やくば", "けんちょう", "としょかん", "びじゅつかん", "はくぶつかん", "たいいくかん", "おんせん", "くうこう", "えき", "ちゅうおう", "いりぐち", "じんじゃ", "じんぐう",
        "だんち", "ニュータウン", "タウン", "センター", "パーク", "ターミナル", "スタジアム", "ドーム", "ランド", "ひがし", "みなみ", "おおはし", "どおり", "かいがん", "まち", "ちょう",
        "前", "駅", "高校", "中学校", "小学校", "学校", "大学", "学園", "学院", "公園", "動物園", "病院", "市役所", "区役所", "役場", "県庁", "図書館", "美術館", "博物館", "体育館",
        "温泉", "空港", "中央", "入口", "神社", "神宮", "団地", "海岸", "工業団地", "競技場", "運動公園", "総合運動公園", "うんどうこうえん", "そうごううんどうこうえん",
    ].map(Array.init).sorted { $0.count > $1.count }

    private static func wordStarts(_ s: [Character]) -> Set<Int> {
        var starts: Set<Int> = [], end = s.count
        while end > 0 {
            var word = endings.first { end > $0.count && Array(s[(end - $0.count)..<end]) == $0 }
            // ひろさきひがしこうまえ: こう is short for こうこう, but only in front of まえ.
            if word == nil, end == s.count - 2, String(s[end...]) == "まえ", String(s[..<end]).hasSuffix("こう") { word = Array("こう") }
            guard let word else { break }
            end -= word.count
            starts.insert(end)
        }
        return starts
    }
}
