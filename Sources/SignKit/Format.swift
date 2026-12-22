import Foundation

public enum SignFormat: String, Codable, CaseIterable, Sendable { case magnet, long }

public extension SignSize {
    static let allowedAspect = 1.0...6.0
    static let allowedWidth = 20.0...400.0
    static let allowedHeight = 15.0...320.0

    static let magnet = SignSize(width: 60, height: 40, cornerRadius: 0)

    var aspect: Double { height > 0 ? width / height : 1 }
    /// Wide signs use the layout of the real overhead sign, others the magnet layout.
    var format: SignFormat { aspect >= 2.2 ? .long : .magnet }

    /// Long sign with the operator's real proportions; the height is rounded to 0.5 mm.
    static func long(for template: TemplateID, width: Double = 120) -> SignSize {
        SignSize(width: width, height: (width / template.longAspect * 2).rounded() / 2, cornerRadius: 0)
    }
}

public extension TemplateID {
    /// Width : height of the operator's real overhead sign.
    var longAspect: Double {
        switch self {
        case .jrWest: 3.6
        case .jrEast, .jrCentralShinkansen, .keikyu: 3.5
        case .jrCentral: 2.7
        case .jrHokkaido: 3.3
        case .jrShikoku, .jrKyushu, .tobu, .hanshin, .nishitetsu: 3.0
        case .tokyoMetro, .toei: 4.0
        case .osakaMetro, .odakyu, .seibu, .midBand, .thinLine, .topBand, .panel: 3.2
        case .tokyu: 3.7
        case .keio, .keisei: 4.3
        case .kintetsu: 2.9
        case .hankyu, .keihan, .nankai, .meitetsu, .jnr, .rural: 2.6
        }
    }
}
