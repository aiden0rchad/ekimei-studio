import Foundation

/// The shapes of Japan's prefectures and municipalities, and which municipality every station is in.
/// Built by scripts/build_map.py from National Land Numerical Information (administrative areas), MLIT.
public struct MapOutlines: Decodable, Sendable {
    /// Closed outlines as longitude, latitude pairs in whole `unit`s, each point relative to the one before.
    public typealias Rings = [[Int]]
    public struct Prefecture: Decodable, Sendable { public let id: Int; public let far, near: Rings }
    public struct City: Decodable, Sendable {
        public let id, pref: Int
        public let ja, en: String
        public let rings: Rings
    }
    /// Degrees per step.
    public let unit: Double
    public let prefectures: [Prefecture]
    public let cities: [City]
    /// Station id to city id.
    public let stations: [Int: Int]

    private enum Key: CodingKey { case unit, prefectures, cities, stations }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        unit = try c.decode(Double.self, forKey: .unit)
        prefectures = try c.decode([Prefecture].self, forKey: .prefectures)
        cities = try c.decode([City].self, forKey: .cities)
        stations = try c.decode([Int: Int].self, forKey: .stations)
    }

    public static func bundled() throws -> MapOutlines {
        guard let url = Bundle.stationKit.url(forResource: "map", withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
        return try JSONDecoder().decode(MapOutlines.self, from: Data(contentsOf: url))
    }
}

extension Bundle {
    /// Bundle.module traps when its bundle is missing, so look inside a packaged app first.
    static var stationKit: Bundle {
        Bundle.main.resourceURL.flatMap { Bundle(url: $0.appendingPathComponent("EkimeiStudio_StationKit.bundle")) } ?? .module
    }
}
