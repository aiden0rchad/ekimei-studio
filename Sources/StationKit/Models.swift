import SignKit

public struct Operator: Identifiable, Hashable, Sendable {
    public let id: Int
    public let nameJa, nameEn, shortJa, shortEn: String
    public let kind: String  // "jr", "private", "subway", "third-sector", ...
    public let mark: String  // "jr", "text" or "none"
    public let sort: Int
    public let usesLongVowels: Bool  // its signs print Tōkyō rather than Tokyo
}

public enum LineType: Int, Sendable { case other = 0, shinkansen, rail, subway, tram, monorail }

public struct Line: Identifiable, Hashable, Sendable {
    public let id, operatorID: Int
    public let name: NameText
    public let type: LineType
    public let color: RGB
    public let isLoop: Bool
    public let sort: Int
}

/// One station on one line. An interchange is several stations sharing a `groupID`.
public struct Station: Identifiable, Hashable, Sendable {
    public let id, groupID, lineID: Int
    /// Whose sign stands here. Differs from the line's operator on jointly run lines.
    public let signOperatorID: Int
    public let name: NameText
    public let number: StationNumber?
    public let prefecture: Int
    public let locality: String
    public let latitude, longitude: Double
    public let seq: Int
    /// The romaji with long vowels marked: Tōkyō. `name.romaji` is always the plain spelling.
    public let romajiLong: String

    public func name(longVowels: Bool) -> NameText {
        NameText(kanji: name.kanji, kana: name.kana, romaji: longVowels ? romajiLong : name.romaji)
    }
}

public struct SignStyle: Hashable, Sendable {
    public let template: TemplateID
    public let palette: Palette
    public let mark: OperatorMark
    public let lead: LeadScript
    public let showsNumber: Bool
}

public enum Region: Int, CaseIterable, Sendable, Identifiable {
    case hokkaido, tohoku, kanto, chubu, kansai, chugoku, shikoku, kyushu

    public var id: Int { rawValue }
    public var nameEn: String {
        ["Hokkaido", "Tohoku", "Kanto", "Chubu", "Kansai", "Chugoku", "Shikoku", "Kyushu & Okinawa"][rawValue]
    }
    public var nameJa: String { ["北海道", "東北", "関東", "中部", "関西", "中国", "四国", "九州・沖縄"][rawValue] }
}

public struct Prefecture: Identifiable, Hashable, Sendable {
    public let id: Int  // JIS code, 1...47
    public let nameJa, nameEn: String
    public let region: Region

    static let all: [Prefecture] = {
        let regions: [(Region, String)] = [
            (.hokkaido, "北海道 Hokkaido"),
            (.tohoku, "青森県 Aomori 岩手県 Iwate 宮城県 Miyagi 秋田県 Akita 山形県 Yamagata 福島県 Fukushima"),
            (.kanto, "茨城県 Ibaraki 栃木県 Tochigi 群馬県 Gunma 埼玉県 Saitama 千葉県 Chiba 東京都 Tokyo 神奈川県 Kanagawa"),
            (.chubu, "新潟県 Niigata 富山県 Toyama 石川県 Ishikawa 福井県 Fukui 山梨県 Yamanashi 長野県 Nagano 岐阜県 Gifu 静岡県 Shizuoka 愛知県 Aichi"),
            (.kansai, "三重県 Mie 滋賀県 Shiga 京都府 Kyoto 大阪府 Osaka 兵庫県 Hyogo 奈良県 Nara 和歌山県 Wakayama"),
            (.chugoku, "鳥取県 Tottori 島根県 Shimane 岡山県 Okayama 広島県 Hiroshima 山口県 Yamaguchi"),
            (.shikoku, "徳島県 Tokushima 香川県 Kagawa 愛媛県 Ehime 高知県 Kochi"),
            (.kyushu, "福岡県 Fukuoka 佐賀県 Saga 長崎県 Nagasaki 熊本県 Kumamoto 大分県 Oita 宮崎県 Miyazaki 鹿児島県 Kagoshima 沖縄県 Okinawa"),
        ]
        var result: [Prefecture] = []
        for (region, text) in regions {
            let words = text.split(separator: " ").map(String.init)
            for i in stride(from: 0, to: words.count, by: 2) {
                result.append(Prefecture(id: result.count + 1, nameJa: words[i], nameEn: words[i + 1], region: region))
            }
        }
        return result
    }()
}
