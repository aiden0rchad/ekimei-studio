import CoreGraphics
import Foundation

// The shared contract between database, renderer and app.
// A SignDesign is everything needed to draw one sign; it never refers back to the database.

public struct RGB: Codable, Hashable, Sendable {
    public var r: Double, g: Double, b: Double  // 0...1, sRGB

    public init(_ r: Double, _ g: Double, _ b: Double) { self.r = r; self.g = g; self.b = b }

    /// Accepts "#RRGGBB" or "RRGGBB".
    public init?(hex: String) {
        let s = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        self.init(Double(v >> 16 & 255) / 255, Double(v >> 8 & 255) / 255, Double(v & 255) / 255)
    }

    public var hex: String {
        func c(_ v: Double) -> Int { Int((min(max(v, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", c(r), c(g), c(b))
    }

    public var cgColor: CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: 1) }

    /// WCAG relative luminance.
    public var luminance: Double {
        func l(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * l(r) + 0.7152 * l(g) + 0.0722 * l(b)
    }

    /// Black or white, whichever is readable on this colour. Biased to white, as real signs are.
    public var readableInk: RGB { luminance > 0.45 ? RGB(0.1, 0.1, 0.1) : .white }

    public static let white = RGB(1, 1, 1)
    public static let ink = RGB(0.1, 0.1, 0.1)
}

/// One name in up to three scripts. For non-Japanese custom signs any field may be empty;
/// templates must reflow rather than leave holes.
public struct NameText: Codable, Hashable, Sendable {
    public var kanji: String   // the main name as written: 福井
    public var kana: String    // ふくい
    public var romaji: String  // Fukui
    public init(kanji: String = "", kana: String = "", romaji: String = "") {
        self.kanji = kanji; self.kana = kana; self.romaji = romaji
    }
    public var isEmpty: Bool { kanji.isEmpty && kana.isEmpty && romaji.isEmpty }
}

public enum BadgeShape: String, Codable, CaseIterable, Sendable {
    case ring          // white disc, thick coloured ring, dark letters over number (metros, JR Hokkaido)
    case square        // white rounded square, thick coloured outline, dark letters over number (JR East)
    case filledSquare  // coloured rounded square, light text (Tokyu)
    case header        // rounded square: coloured top with light letters, white bottom with dark number (JR Central, JR Kyushu)
    case filledCircle  // coloured disc, light text (Keio)
    case rect          // solid coloured rectangle, square corners, one line "M11" (Osaka Metro, Kintetsu)
    case split         // one box: coloured left half with letters, white right half with number (Nishitetsu, Keihan)
}

/// Which script is set largest.
public enum LeadScript: String, Codable, CaseIterable, Sendable { case kanji, kana, romaji }

/// Direction arrows, as seen on the sign.
public enum Arrows: String, Codable, CaseIterable, Sendable {
    case both, left, right, none
    public var flipped: Arrows { self == .left ? .right : self == .right ? .left : self }
}

public struct StationNumber: Codable, Hashable, Sendable {
    public var symbol: String   // "JY", may be empty
    public var number: String   // "17", may be empty
    public var code: String     // three-letter code "SJK", may be empty
    public var shape: BadgeShape
    public var color: RGB
    public init(symbol: String, number: String, code: String = "", shape: BadgeShape, color: RGB) {
        self.symbol = symbol; self.number = number; self.code = code; self.shape = shape; self.color = color
    }
}

public struct Neighbor: Codable, Hashable, Sendable {
    public var name: NameText
    public var number: StationNumber?
    public init(name: NameText, number: StationNumber? = nil) { self.name = name; self.number = number }
}

/// The operator's identity on the sign.
public enum OperatorMark: Codable, Hashable, Sendable {
    case none
    case jr                 // the JR monogram, drawn as vector
    case text(String)       // operator name set in type
    case image(Data)        // user-supplied PNG, JPEG, PDF or SVG
}

public struct Palette: Codable, Hashable, Sendable {
    public var background: RGB
    public var text: RGB
    public var band: RGB        // main coloured area
    public var bandText: RGB
    public var accent: RGB      // position marker or secondary stripe
    public var mark: RGB        // operator mark
    public init(background: RGB, text: RGB, band: RGB, bandText: RGB, accent: RGB, mark: RGB) {
        self.background = background; self.text = text; self.band = band
        self.bandText = bandText; self.accent = accent; self.mark = mark
    }
}

/// Finished (trimmed) size of the acrylic piece.
public struct SignSize: Codable, Hashable, Sendable {
    public var width: Double, height: Double, cornerRadius: Double  // mm
    public init(width: Double, height: Double, cornerRadius: Double) {
        self.width = width; self.height = height; self.cornerRadius = cornerRadius
    }
}

public struct SignFonts: Codable, Hashable, Sendable {
    public var japanese: String  // font family names; renderer falls back to Hiragino Sans / Helvetica Neue
    public var latin: String
    public init(japanese: String = "Hiragino Sans", latin: String = "Kohinoor Devanagari") {
        self.japanese = japanese; self.latin = latin
    }
}

public struct SignDesign: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var template: TemplateID
    public var name: NameText
    /// Neighbours as they appear on the sign. Empty = end of the line on that side; two = a junction.
    public var left: [Neighbor]
    public var right: [Neighbor]
    /// Which way trains go. An arrow is never drawn on a side that has no neighbour.
    public var arrows: Arrows
    public var lead: LeadScript
    public var number: StationNumber?
    public var showsNumber: Bool
    public var mark: OperatorMark
    public var lineName: NameText
    public var locality: String     // "東京都新宿区", drawn only by templates that show it
    public var palette: Palette
    public var size: SignSize
    public var fonts: SignFonts

    public init(
        id: UUID = UUID(), template: TemplateID, name: NameText, left: [Neighbor] = [], right: [Neighbor] = [],
        arrows: Arrows = .both, lead: LeadScript = .kanji, number: StationNumber? = nil, showsNumber: Bool = true, mark: OperatorMark = .none, lineName: NameText = NameText(),
        locality: String = "", palette: Palette, size: SignSize, fonts: SignFonts = SignFonts()
    ) {
        self.id = id; self.template = template; self.name = name; self.left = left; self.right = right
        self.arrows = arrows; self.lead = lead; self.number = number; self.showsNumber = showsNumber; self.mark = mark; self.lineName = lineName; self.locality = locality
        self.palette = palette; self.size = size; self.fonts = fonts
    }

    /// The same sign as seen from the opposite platform.
    public var flipped: SignDesign {
        var d = self
        swap(&d.left, &d.right)
        d.arrows = arrows.flipped
        return d
    }
}
