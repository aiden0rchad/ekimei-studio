import CoreGraphics

/// Draws a design. Pure and safe to call from any thread.
public enum SignRenderer {
    public static func artwork(for design: SignDesign) -> SignArtwork {
        guard design.size.width.isFinite, design.size.height.isFinite, design.size.width > 0, design.size.height > 0 else {
            return SignArtwork(size: design.size, elements: [], regions: [:], warnings: [SignWarning(message: "The sign needs a size.")], inks: [], arrowSides: [])
        }
        var c = Canvas(design)
        switch design.template {
        case .jrWest: c.jrWest()
        case .jrEast: c.jrEast()
        case .jrCentral: c.jrCentral()
        case .jrCentralShinkansen: c.jrCentralShinkansen()
        case .jrHokkaido: c.jrHokkaido()
        case .jrShikoku: c.jrShikoku()
        case .jrKyushu: c.jrKyushu()
        case .tokyoMetro: c.tokyoMetro()
        case .toei: c.toei()
        case .osakaMetro: c.osakaMetro()
        case .tokyu: c.tokyu()
        case .odakyu: c.odakyu()
        case .keio: c.keio()
        case .seibu: c.seibu()
        case .tobu: c.tobu()
        case .keikyu: c.keikyu()
        case .keisei: c.keisei()
        case .kintetsu: c.kintetsu()
        case .hankyu: c.hankyu()
        case .hanshin: c.hanshin()
        case .keihan: c.keihan()
        case .nankai: c.nankai()
        case .meitetsu: c.meitetsu()
        case .nishitetsu: c.nishitetsu()
        case .midBand: c.midBand()
        case .thinLine: c.thinLine()
        case .topBand: c.topBand()
        case .panel: c.panel()
        case .jnr: c.jnr()
        case .rural: c.rural()
        }
        return c.artwork()
    }
}
