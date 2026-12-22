/// One case per sign layout. Raw values are stored in the database and in saved designs: never rename them.
public enum TemplateID: String, Codable, CaseIterable, Sendable, Identifiable {
    // JR
    case jrWest, jrEast, jrCentral, jrCentralShinkansen, jrHokkaido, jrShikoku, jrKyushu
    // Subways
    case tokyoMetro, toei, osakaMetro
    // Major private railways
    case tokyu, odakyu, keio, seibu, tobu, keikyu, keisei, kintetsu, hankyu, hanshin, keihan, nankai, meitetsu, nishitetsu
    // Generic layouts for smaller operators and custom signs
    case midBand, thinLine, topBand, panel
    // Historic
    case jnr, rural

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .jrWest: "JR West"
        case .jrEast: "JR East"
        case .jrCentral: "JR Central"
        case .jrCentralShinkansen: "Tokaido Shinkansen"
        case .jrHokkaido: "JR Hokkaido"
        case .jrShikoku: "JR Shikoku"
        case .jrKyushu: "JR Kyushu"
        case .tokyoMetro: "Tokyo Metro"
        case .toei: "Toei Subway"
        case .osakaMetro: "Osaka Metro"
        case .tokyu: "Tokyu"
        case .odakyu: "Odakyu"
        case .keio: "Keio"
        case .seibu: "Seibu"
        case .tobu: "Tobu"
        case .keikyu: "Keikyu"
        case .keisei: "Keisei"
        case .kintetsu: "Kintetsu"
        case .hankyu: "Hankyu"
        case .hanshin: "Hanshin"
        case .keihan: "Keihan"
        case .nankai: "Nankai"
        case .meitetsu: "Meitetsu"
        case .nishitetsu: "Nishitetsu"
        case .midBand: "Middle band"
        case .thinLine: "Thin line"
        case .topBand: "Top band"
        case .panel: "Solid panel"
        case .jnr: "Japanese National Railways"
        case .rural: "Country station"
        }
    }
}
