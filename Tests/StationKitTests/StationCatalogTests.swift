import Foundation
import SignKit
import Testing
@testable import StationKit

private let catalog = try! StationCatalog.bundled()
private let size = SignSize(width: 80, height: 30, cornerRadius: 2)

private func station(_ kanji: String, line: Int) throws -> Station {
    try #require(catalog.stations(lineID: line).first { $0.name.kanji == kanji })
}

@Suite struct Neighbours {
    @Test func fukuiShinkansen() throws {
        let design = catalog.design(for: try station("福井", line: 1009), size: size)
        #expect(design.left.map(\.name.kana) == ["あわらおんせん"])
        #expect(design.right.map(\.name.kana) == ["えちぜんたけふ"])
        #expect(design.left.map(\.name.romaji) == ["Awaraonsen"])
        #expect(design.right.map(\.name.romaji) == ["Echizen-Takefu"])
        #expect(design.locality == "福井県福井市")
    }

    @Test func fukuiSignIsJRWest() throws {
        let fukui = try station("福井", line: 1009)
        #expect(catalog.operatorBy(id: fukui.signOperatorID)?.shortEn == "JR West")
        #expect(catalog.design(for: fukui, size: size).template == .jrWest)
        #expect(catalog.operatorBy(id: try station("長野", line: 1009).signOperatorID)?.shortEn == "JR East")
    }

    @Test func endOfLine() throws {
        let tsuruga = try station("敦賀", line: 1009)
        #expect(catalog.next(of: tsuruga).isEmpty)
        #expect(catalog.previous(of: tsuruga).map(\.name.kanji) == ["越前たけふ"])
    }

    @Test func yamanoteLoop() throws {
        let osaki = try station("大崎", line: 11302)
        #expect(catalog.lineBy(id: 11302)?.isLoop == true)
        #expect(catalog.previous(of: osaki).map(\.name.kanji) == ["品川"])
        #expect(catalog.next(of: osaki).map(\.name.kanji) == ["五反田"])
    }

    @Test func throughToAnotherLine() throws {
        #expect(catalog.next(of: try station("新大阪", line: 1002)).map(\.name.kanji) == ["新神戸"])
        #expect(catalog.previous(of: try station("新大阪", line: 1003)).map(\.name.kanji) == ["京都"])
        #expect(catalog.previous(of: try station("新神戸", line: 1003)).map(\.name.kanji) == ["新大阪"])
    }

    @Test func branch() throws {
        #expect(catalog.next(of: try station("中野坂上", line: 28002)).map(\.name.kanji) == ["新中野", "中野新橋"])
    }

    /// Lines that meet head to head must not put the junction on both sides of the sign.
    @Test func junctionAppearsOnce() {
        for s in catalog.lines.flatMap({ catalog.stations(lineID: $0.id) }) {
            let left = Set(catalog.previous(of: s).map(\.id)), right = Set(catalog.next(of: s).map(\.id))
            #expect(left.isDisjoint(with: right), "\(s.name.kanji) \(s.id)")
        }
    }
}

@Suite struct Data {
    @Test func everyStationMakesASign() {
        // Stations with no neighbour at all. None today; a new one deserves a look.
        let alone: Set<Int> = []
        var count = 0
        for line in catalog.lines {
            for s in catalog.stations(lineID: line.id) {
                count += 1
                let d = catalog.design(for: s, size: size)
                #expect(!d.name.kanji.isEmpty && !d.name.kana.isEmpty && !d.name.romaji.isEmpty, "\(s.id)")
                #expect((d.left + d.right).allSatisfy { !$0.name.kanji.isEmpty && !$0.name.kana.isEmpty && !$0.name.romaji.isEmpty }, "\(s.id)")
                #expect((d.left.isEmpty && d.right.isEmpty) == alone.contains(s.id), "\(s.name.kanji) \(s.id)")
            }
        }
        #expect(count > 10_000)
    }

    @Test(arguments: [
        ("四日市市", "三重県"), ("廿日市市", "広島県"), ("市川市", "千葉県"), ("町田市", "東京都"), ("東村山市", "東京都"),
        ("村上市", "新潟県"), ("余市郡余市町", "北海道"), ("大町市", "長野県"), ("野々市市", "石川県"), ("蒲郡市", "愛知県"),
        ("小郡市", "福岡県"), ("郡山市", "福島県"), ("大和郡山市", "奈良県"), ("新宿区", "東京都"), ("横浜市西区", "神奈川県"),
        ("虻田郡ニセコ町", "北海道"), ("杵島郡大町町", "佐賀県"), ("神崎郡市川町", "兵庫県"),
    ])
    func localities(municipality: String, prefecture: String) {
        #expect(all.contains { $0.locality == prefecture + municipality })
    }

    @Test(arguments: [
        (100201, "Tōkyō"), (100217, "Shin-Ōsaka"), (100922, "Fukui"), (2600206, "Ōokayama"), (2700133, "Kamiōoka"),
        (1170209, "Nagato-Ōi"), (1141645, "Fuchū-Usaka"), (1160217, "JR-Sōjiji"), (9934406, "Sōunzan"), (1110905, "New Chitose Airport"),
    ]) func longVowels(id: Int, expected: String) throws {
        #expect(try #require(catalog.stationBy(id: id)).romajiLong == expected)
    }

    @Test func operatorNamesAreVisible() {
        func ratio(_ a: RGB, _ b: RGB) -> Double { (max(a.luminance, b.luminance) + 0.05) / (min(a.luminance, b.luminance) + 0.05) }
        for s in all {
            let style = catalog.style(for: s), p = style.palette
            let surface = style.template == .panel || style.template == .topBand ? p.band : p.background
            #expect(p.mark == surface.readableInk || ratio(p.mark, surface) >= 2.5, "\(s.name.kanji)")
        }
    }

    @Test func longVowelsFollowTheOperator() throws {
        let size = SignSize(width: 60, height: 40, cornerRadius: 3), tokyo = try #require(catalog.stationBy(id: 100201))
        #expect(catalog.design(for: tokyo, size: size).name.romaji == "Tōkyō")
        #expect(catalog.design(for: tokyo, size: size, longVowels: false).name.romaji == "Tokyo")
    }

    @Test func mixedScriptNames() throws {
        func kana(_ kanji: String) -> String? { all.first { $0.name.kanji == kanji }?.name.kana }
        #expect(kana("ニセコ") == "ニセコ")
        #expect(kana("天王洲アイル") == "てんのうずアイル")
        #expect(kana("一ノ関") == "いちのせき")
        #expect(kana("大阪難波") == "おおさかなんば")
        #expect(kana("明治神宮前") == "めいじじんぐうまえ")
        #expect(kana("JR難波") == "JRなんば")
        #expect(kana("YRP野比") == "YRPのび")
    }

    @Test func numbers() throws {
        let asakusa = try #require(try station("浅草", line: 21002).number)
        #expect(asakusa.symbol + asakusa.number == "TS01")  // the line's second numbering
        let shinjuku = try #require(try station("新宿", line: 11302).number)
        #expect(shinjuku.symbol == "JY" && shinjuku.number == "17" && shinjuku.code == "SJK" && shinjuku.shape == .square)
    }

    @Test func labelsAndLists() throws {
        #expect(catalog.prefectures.count == 47 && catalog.prefectures[17].nameEn == "Fukui" && catalog.prefectures[46].nameJa == "沖縄県")
        #expect(catalog.lineLabel(try #require(catalog.lineBy(id: 1002))) == "Tokaido Shinkansen")
        #expect(catalog.lineLabel(try #require(catalog.lineBy(id: 1005))) == "Joetsu Shinkansen (Tokyo – Niigata)")
        #expect(catalog.lines(prefecture: 47).map(\.name.kanji) == ["ゆいレール"])
        for op in catalog.operators {
            let labels = catalog.lines(operatorID: op.id).map(catalog.lineLabel)
            #expect(Set(labels).count == labels.count, "\(op.nameEn): \(labels)")
        }
        let shinjuku = try station("新宿", line: 11302)
        #expect(catalog.siblings(of: shinjuku).count > 5)
        #expect(!catalog.siblings(of: shinjuku).contains { $0.lineID == 11302 })
    }

    @Test func palettes() throws {
        let yamanote = catalog.style(for: try station("新宿", line: 11302))
        #expect(yamanote.template == .jrEast && yamanote.mark == .jr)
        #expect(yamanote.palette.accent == catalog.lineBy(id: 11302)?.color)
        #expect(catalog.style(for: try station("名古屋", line: 1002)).template == .jrCentralShinkansen)
        #expect(catalog.style(for: try station("浅草", line: 28001)).mark == .text("Tokyo Metro"))
    }

    private var all: [Station] { catalog.lines.flatMap { catalog.stations(lineID: $0.id) } }
}

@Suite struct Search {
    @Test(arguments: ["shinosaka", "Shin-Ōsaka", "Shin Osaka", "しんおおさか", "シンオオサカ", "新大阪", "ｼﾝｵｵｻｶ", "SHIN-O\u{304}SAKA"])
    func spellings(query: String) {
        #expect(catalog.search(query).first?.name.kanji == "新大阪")
    }

    @Test(arguments: ["JY17", "jy-17", "ＪＹ１７"])
    func number(query: String) {
        #expect(catalog.search(query).map(\.name.kanji) == ["新宿"])
    }

    @Test func ranking() throws {
        let hits = catalog.search("shinjuku", limit: 500)
        let names = hits.map(\.name.romaji)
        #expect(names.first == "Shinjuku")
        let prefix = try #require(names.firstIndex(of: "Shinjuku-gyoenmae")), substring = try #require(names.firstIndex(of: "Seibu-Shinjuku"))
        #expect(prefix < substring)
        // Rows of one interchange are adjacent.
        var closed: Set<Int> = [], current = -1
        for h in hits where h.groupID != current {
            #expect(closed.insert(h.groupID).inserted)
            current = h.groupID
        }
    }

    @Test func edges() {
        #expect(catalog.search("").isEmpty && catalog.search(" - ").isEmpty && catalog.search("zzzz").isEmpty)
        #expect(catalog.search("a", limit: 5).count == 5)
        #expect(catalog.search("市ヶ谷").map(\.id) == catalog.search("市ケ谷").map(\.id))
    }

    @Test func speed() throws {
        let clock = ContinuousClock()
        let load = try clock.measure { _ = try StationCatalog.bundled() }
        var report = "load \(load)"
        for q in ["a", "shi", "し", "新", "shinosaka", "JY17"] {
            let t = (0..<5).map { _ in clock.measure { _ = catalog.search(q) } }.min()!
            report += ", \(q) \(t)"
        }
        print("TIMING", report)
    }
}
