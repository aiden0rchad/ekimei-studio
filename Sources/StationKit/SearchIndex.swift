import Foundation

/// Every searchable spelling of every station in one byte buffer, separated by zeros, so a query is a single scan.
struct SearchIndex: Sendable {
    enum Match: Int, Comparable {
        case exact, prefix, substring
        static func < (a: Match, b: Match) -> Bool { a.rawValue < b.rawValue }
    }

    private var bytes: [UInt8] = [0]
    private var starts: [Int32] = []    // where each key begins
    private var stations: [Int32] = []  // which station it belongs to

    init(_ stations: [Station]) {
        bytes.reserveCapacity(stations.count * 64)
        for (i, s) in stations.enumerated() {
            var keys = [s.name.kanji, s.name.kana, s.name.romaji]
            if let n = s.number { keys.append(n.symbol + n.number) }
            var seen: [[UInt8]] = []
            for key in keys.map(Self.normalize) where !key.isEmpty && !seen.contains(key) {
                seen.append(key)
                starts.append(Int32(bytes.count))
                self.stations.append(Int32(i))
                bytes += key
                bytes.append(0)
            }
        }
    }

    /// Best match per station index.
    func matches(_ query: String) -> [Int: Match] {
        let needle = Self.normalize(query)
        guard !needle.isEmpty else { return [:] }
        var found: [Int: Match] = [:]
        bytes.withUnsafeBytes { all in
            needle.withUnsafeBytes { n in
                guard let base = all.baseAddress else { return }
                var at = 0, key = 0
                while let hit = memmem(base + at, all.count - at, n.baseAddress!, n.count) {
                    let position = UnsafeRawPointer(hit) - base
                    // Keys are in order, and so are hits.
                    while key + 1 < starts.count, Int(starts[key + 1]) <= position { key += 1 }
                    let match: Match = position != Int(starts[key]) ? .substring : all[position + n.count] == 0 ? .exact : .prefix
                    let station = Int(stations[key])
                    found[station] = min(found[station] ?? match, match)
                    at = position + 1
                }
            }
        }
        return found
    }

    /// Lower case, hiragana for katakana, no accents, spaces, hyphens, apostrophes or middle dots.
    static func normalize(_ text: String) -> [UInt8] {
        var s = text
        // Full- and half-width forms, separate accents and kana voicing marks: only typed text has these.
        if s.unicodeScalars.contains(where: { (0x300...0x36F).contains($0.value) || (0x3099...0x309A).contains($0.value) || $0.value >= 0xF900 }) {
            s = s.precomposedStringWithCompatibilityMapping
        }
        var out: [UInt8] = []
        out.reserveCapacity(s.utf8.count)
        func add(_ scalar: Unicode.Scalar) {
            switch scalar.value {
            case 0x41...0x5A: out.append(UInt8(scalar.value + 32))
            case 0x30...0x39, 0x61...0x7A: out.append(UInt8(scalar.value))
            case 0..<0x80, 0x300...0x36F, 0x2010...0x2019, 0x3000, 0x30FB, 0x2212, 0xA0: break
            case 0xC0...0x24F: String(scalar).decomposedStringWithCanonicalMapping.unicodeScalars.forEach { if $0.isASCII { add($0) } }
            case 0x30F6, 0x3096: out += Array("け".utf8)  // 市ヶ谷 = 市ケ谷
            case 0x30A1...0x30F5: out += Array(String(Unicode.Scalar(scalar.value - 0x60)!).utf8)
            default: out += Array(String(scalar).utf8)
            }
        }
        s.unicodeScalars.forEach(add)
        return out
    }
}
