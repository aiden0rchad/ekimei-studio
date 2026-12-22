import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import SignKit

// MARK: Test content

let ratios = [1.0, 1.33, 1.5, 2.0, 2.19, 2.2, 3.5, 4.5, 6.0]
let longName = NameText(kanji: "南阿蘇水の生まれる里白水高原", kana: "みなみあそみずのうまれるさとはくすいこうげん", romaji: "Minamiaso Mizu-no-Umareru-Sato Hakusui-Kogen")
let extra = NameText(kanji: "中野新橋", kana: "なかのしんばし", romaji: "Nakano-Shimbashi")

func variants(_ t: TemplateID) -> [(String, SignDesign)] {
    let base = t.defaultDesign, custom = t.customExample
    func with(_ d: SignDesign, _ change: (inout SignDesign) -> Void) -> SignDesign { var d = d; change(&d); return d }
    return [
        ("default", base),
        ("flipped", base.flipped),
        ("custom", custom),
        ("terminus right", with(base) { $0.right = []; $0.arrows = .both }),
        ("terminus left", with(base) { $0.left = []; $0.arrows = .both }),
        ("alone", with(base) { $0.left = []; $0.right = [] }),
        ("long", with(base) {
            $0.name = longName
            $0.left[0].name = NameText(kanji: "東京ディズニーランド・ステーション", kana: "とうきょうディズニーランド・ステーション", romaji: "Tokyo Disneyland Station")
            $0.right[0].name = NameText(kanji: "長者ヶ浜潮騒はまなす公園前", kana: "ちょうじゃがはましおさいはまなすこうえんまえ", romaji: "Chojagahama Shiosai Hamanasu Koen-mae")
        }),
        ("junction", with(base) { $0.right.append(Neighbor(name: extra, number: $0.right[0].number)) }),
        ("double junction", with(base) { $0.left.append(Neighbor(name: extra)); $0.right.append(Neighbor(name: extra)); $0.arrows = .both }),
        ("long junction", with(base) { $0.name = longName; $0.right.append(Neighbor(name: extra)) }),
        ("custom junction", with(custom) { $0.right.append(Neighbor(name: NameText(kanji: "San Jose"))) }),
        ("lead kanji", with(base) { $0.lead = .kanji }),
        ("lead kana", with(base) { $0.lead = .kana }),
        ("lead romaji", with(base) { $0.lead = .romaji }),
        ("one character", with(base) { $0.name = NameText(kanji: "津", kana: "つ", romaji: "Tsu") }),
        ("text mark, no number", with(base) { $0.mark = .text("Regional Railway Co."); $0.showsNumber = false }),
    ]
}

func resized(_ d: SignDesign, _ ratio: Double) -> SignDesign {
    var d = d
    d.size = SignSize(width: ratio < 2.2 ? 60 : 120, height: (ratio < 2.2 ? 60 : 120) / ratio, cornerRadius: 2)
    return d
}

func problems(_ d: SignDesign) -> [String] {
    let art = SignRenderer.artwork(for: d)
    var found: [String] = []
    let trim = CGRect(x: 0, y: 0, width: d.size.width, height: d.size.height).insetBy(dx: 0.2, dy: 0.2)
    for ink in art.inks {
        let b = ink.bounds
        if ![b.minX, b.minY, b.width, b.height].allSatisfy(\.isFinite) || b.width <= 0 || b.height <= 0 { found.append("bad bounds \(ink.text)") }
        if !trim.contains(b) { found.append("“\(ink.text)” leaves the sign") }
    }
    for i in art.inks.indices {
        for j in art.inks.indices where j > i {
            let a = art.inks[i], b = art.inks[j], o = a.bounds.intersection(b.bounds)
            if !o.isNull, o.width > 0.05, o.height > 0.05 { found.append("“\(a.text)” overlaps “\(b.text)”") }
        }
    }
    for case let .fill(path, _, _) in art.elements {
        let b = path.boundingBoxOfPath
        if ![b.minX, b.minY, b.width, b.height].allSatisfy(\.isFinite) { found.append("broken path") }
    }
    // Nothing the user typed may vanish.
    func shown(_ text: String, _ region: SignRegion) -> Bool {
        text.isEmpty || art.inks.contains { $0.region == region && $0.text.compare(text, options: [.caseInsensitive]) == .orderedSame }
    }
    let n = d.name
    if !shown(n.kanji, .name) { found.append("kanji missing") }
    if n.kana != n.kanji, !shown(n.kana, .kana) { found.append("kana missing") }
    if n.romaji != n.kanji, !shown(n.romaji, .romaji) { found.append("romaji missing") }
    for (list, region) in [(d.left, SignRegion.left), (d.right, .right)] {
        for item in list where !(shown(item.name.kanji, region) && !item.name.kanji.isEmpty) && !(shown(item.name.kana, region) && !item.name.kana.isEmpty) {
            found.append("neighbour \(item.name.kanji) missing")
        }
        for item in list where !item.name.romaji.isEmpty && !shown(item.name.romaji, region) { found.append("neighbour \(item.name.romaji) missing") }
    }
    if d.showsNumber, let number = d.number, !art.inks.contains(where: { $0.region == .number }) { found.append("number \(number.symbol)\(number.number) missing") }
    // Arrows only where there is a neighbour and the design asks for one.
    for (list, region, side) in [(d.left, SignRegion.left, Arrows.left), (d.right, .right, .right)] {
        let wanted = !list.isEmpty && (d.arrows == .both || d.arrows == side)
        if art.arrowSides.contains(region) && !wanted { found.append("arrow on a dead side") }
        if !art.arrowSides.contains(region) && wanted && d.template != .jrCentral { found.append("no arrow to the \(side)") }
    }
    return found
}

// MARK: Geometry

@Suite struct Layout {
    @Test(arguments: TemplateID.allCases) func matrix(_ t: TemplateID) {
        for (label, design) in variants(t) {
            for ratio in ratios {
                let found = problems(resized(design, ratio))
                #expect(found.isEmpty, "\(t.rawValue), \(label), \(ratio):1")
            }
            var d = design
            d.size = .long(for: t)
            let found = problems(d)
            #expect(found.isEmpty, "\(t.rawValue), \(label), real long size")
        }
    }

    /// The station name stays in the middle, whatever the operator's written name and a corner badge do.
    @Test(arguments: [TemplateID.jnr, .rural, .midBand, .thinLine, .panel, .jrWest])
    func nameIsCentredBelowTextMark(_ t: TemplateID) throws {
        for size in [SignSize.magnet, .long(for: t)] {
            for mark in ["IGR", "Matsuura Railway", "Nagasaki Electric Tramway", "長崎電気軌道"] {
                for name in ["十川", "薬師堂", "おろしまち", "ひがしおおがき", "湯の川温泉"] {
                    for numbered in [false, true] where !numbered || t == .jrWest {
                        var d = t.defaultDesign
                        d.size = size
                        d.mark = .text(mark)
                        d.name = NameText(kanji: name, kana: "とがわ", romaji: "Togawa")
                        d.lead = .kanji
                        d.showsNumber = numbered
                        d.number = StationNumber(symbol: "N", number: "02", shape: .ring, color: .ink)
                        let art = SignRenderer.artwork(for: d)
                        let lead = try #require(art.inks.first { $0.text == name }).bounds, own = try #require(art.regions[.mark])
                        #expect(abs(lead.midX - size.width / 2) < 0.2, "\(t) \(mark) \(name) \(size.format)")
                        #expect(own.minX < size.width * 0.1 && own.maxX < size.width * 0.58)
                        #expect(own.height < size.height * 0.1, "one line only")
                        #expect(!art.warnings.contains { $0.message.contains(mark) }, "readable: \(mark)")
                    }
                }
            }
        }
    }

    /// Badge and name are centred as a group, all other lines on the sign's axis, for short, normal and very long names.
    @Test(arguments: TemplateID.allCases) func balance(_ t: TemplateID) throws {
        let names = [
            NameText(kanji: "津", kana: "つ", romaji: "Tsu"), NameText(kanji: "成田", kana: "なりた", romaji: "Narita"),
            NameText(kanji: "東神奈川駅", kana: "ひがしかながわ", romaji: "Higashi-Kanagawa"),
            NameText(kanji: "東京国際クルーズターミナル", kana: "とうきょうこくさいクルーズターミナル", romaji: "Tokyo International Cruise Terminal"),
            NameText(kanji: "Sacramento Valley Station"),
        ]
        for size in [SignSize.magnet, .long(for: t)] {
            for name in names {
                for (numbered, mark) in [(false, OperatorMark.none), (true, .none), (false, .text("Nagano Electric Railway")), (true, .text("Nagano Electric Railway")), (true, .jr)] {
                    for lead in LeadScript.allCases {
                        var d = t.defaultDesign
                        d.size = size; d.name = name; d.lead = lead; d.mark = mark; d.showsNumber = numbered
                        d.palette.mark = d.palette.text
                        d.number = StationNumber(symbol: "JO", number: "35", shape: .ring, color: .ink)
                        let art = SignRenderer.artwork(for: d), W = size.width, axis = W / 2
                        let label = Comment(rawValue: "\(t) \(size.format) \(name.kanji) \(lead) number \(numbered) mark \(mark)")
                        let texts = art.inks.filter { [.name, .kana, .romaji].contains($0.region) }
                        let main = try #require(texts.max { $0.bounds.height < $1.bounds.height }).bounds
                        var group = main
                        if let badge = art.regions[.number], abs(badge.midY - main.midY) < main.height * 0.5 {
                            let paired = art.regions[.mark].map { ($0.midX < axis) != (badge.midX < axis) && abs($0.minY - badge.minY) < size.height * 0.08 && min(badge.minX, W - badge.maxX) < W * 0.08 } ?? false
                            if !paired { group = group.union(badge) }
                        }
                        #expect(abs(group.midX - axis) <= W * (size.format == .long ? 0.061 : 0.01), label)
                        #expect(main.minX >= W * 0.049 && main.maxX <= W * 0.951, label)
                        // Lines at the same height belong together.
                        var rows: [CGRect] = []
                        for b in texts.map(\.bounds) where b != main {
                            if let i = rows.firstIndex(where: { abs($0.midY - b.midY) < max($0.height, b.height) * 0.6 }) { rows[i] = rows[i].union(b) } else { rows.append(b) }
                        }
                        for row in rows { #expect(abs(row.midX - axis) <= W * 0.01, label) }
                    }
                }
            }
        }
    }

    @Test(arguments: [TemplateID.jrWest, .jrEast, .midBand, .keio, .tokyoMetro, .panel]) func neighboursMatch(_ t: TemplateID) throws {
        for (left, right) in [("とおの", "さぬきしろとりおんせん"), ("いよ", "おおつ"), ("ほんじょうわせだえき", "あんなかはるなえき")] {
            var d = t.defaultDesign
            d.arrows = .both
            d.left = [Neighbor(name: NameText(kanji: left))]
            d.right = [Neighbor(name: NameText(kanji: right))]
            let art = SignRenderer.artwork(for: d)
            // く and り differ in height, so compare what doesn't depend on the letters: nothing may be over 1.35 times the other.
            let a = try #require(art.regions[.left]).height, b = try #require(art.regions[.right]).height
            #expect(max(a, b) / min(a, b) < 1.35, "\(t) \(left) \(right)")
        }
    }

    @Test(arguments: [
        ("出雲科学館パークタウン前", "出雲科学館|パークタウン前"), ("ひろさきひがしこうまえ", "ひろさき|ひがしこうまえ"), ("やずこうこうまえ", "やず|こうこうまえ"),
        ("東京ディズニーランド・ステーション", "東京ディズニーランド・|ステーション"), ("まえひらこうえん", "まえひら|こうえん"), ("ナゴヤドーム前矢田", "ナゴヤドーム|前矢田"), ("みなみあそみずのうまれるさと", "みなみあそみずの|うまれるさと"),
        ("霞ヶ関霞ヶ関", "霞ヶ関|霞ヶ関"), ("Chojagahama Shiosai Hamanasu Koen-mae", "Chojagahama Shiosai|Hamanasu Koen-mae"),
    ]) func lineBreaks(_ text: String, _ wanted: String) {
        #expect(Typography.split(text, cjk: Typography.isCJK(text))?.joined(separator: "|") == wanted)
    }

    @Test func lineBreakRules() throws {
        for text in ["ああああっあああ", "カーーーーーーーム", "あいうゃゅょっぁぃぅ", "人々々々々々々人", "駅」」」」」」前", "（（（（（（駅前", "しょうじょうじょうりょう"] {
            guard let parts = Typography.split(text, cjk: true) else { continue }
            #expect(parts.joined() == text)
            let first = try #require(parts[1].first), last = try #require(parts[0].last)
            #expect(!Typography.noStart.contains(first) && !Typography.noEnd.contains(last), "\(parts)")
        }
        #expect(Typography.split("カーー", cjk: true) == nil)
        #expect(Typography.split("駅", cjk: true) == nil && Typography.split("", cjk: true) == nil)
        // A katakana word stays whole while there's another place to break.
        #expect(Typography.split("新ターミナル", cjk: true) == ["新", "ターミナル"])
    }

    @Test func emptyAndStrangeInput() {
        for t in TemplateID.allCases {
            var d = t.defaultDesign
            d.name = NameText()
            d.left = [Neighbor(name: NameText())]
            d.right = []
            #expect(SignRenderer.artwork(for: d).regions[.left] == nil)
            d = t.defaultDesign
            d.name = NameText(kanji: "a\nb\t\u{1F689}", kana: "  ", romaji: "é")
            d.number = StationNumber(symbol: "", number: "", shape: .ring, color: .ink)
            let art = SignRenderer.artwork(for: d)
            #expect(art.regions[.number] == nil && art.regions[.name] != nil)
            d.size = SignSize(width: 0, height: 0, cornerRadius: 0)
            _ = SignRenderer.artwork(for: d)
        }
    }

    @Test func badges() {
        for shape in BadgeShape.allCases {
            for (symbol, number) in [("G", "09"), ("JY", "17"), ("OER", "5"), ("", "12"), ("A", ""), ("KK", "123")] {
                let badge = StationNumber(symbol: symbol, number: number, shape: shape, color: RGB(0.9, 0.8, 0.1))
                let (shapes, rect) = Badge.draw(badge, centre: CGPoint(x: 1, y: 1), height: 0.3, ringStroke: 0.16, backdrop: .white)
                #expect(!shapes.isEmpty && abs(rect.midX - 1) < 0.01 && abs(rect.height - 0.3) < 0.01)
                for case let .fill(path, _, _) in shapes { #expect(rect.insetBy(dx: -0.02, dy: -0.02).contains(path.boundingBoxOfPath), "\(shape) \(symbol)\(number)") }
            }
        }
    }

    @Test func warnings() {
        var d = TemplateID.jrWest.defaultDesign
        #expect(SignRenderer.artwork(for: d).warnings.isEmpty)
        d.mark = .image(Data([1, 2, 3]))
        #expect(SignRenderer.artwork(for: d).warnings.count == 1)
        d.mark = .none
        d.size = SignSize(width: 22, height: 15, cornerRadius: 1)
        #expect(SignRenderer.artwork(for: d).warnings.contains { $0.message.contains("6 pt") })
    }

    @Test func logoImage() throws {
        let c = CGContext(data: nil, width: 40, height: 20, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: 40, height: 20))
        let data = NSMutableData(), out = CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil)!
        CGImageDestinationAddImage(out, c.makeImage()!, nil); CGImageDestinationFinalize(out)
        var d = TemplateID.jrWest.defaultDesign
        d.mark = .image(data as Data)
        let art = SignRenderer.artwork(for: d), mark = try #require(art.regions[.mark])
        #expect(abs(mark.width / mark.height - 2) < 0.05 && art.warnings.isEmpty)
        let svg = String(decoding: try SignExporter.data(for: d, options: .init(format: .svg)), as: UTF8.self)
        #expect(svg.contains("data:image/png;base64,"))
    }

    @Test func sizes() {
        #expect(SignSize.magnet.format == .magnet && SignSize.magnet.aspect == 1.5)
        #expect(SignSize(width: 219, height: 100, cornerRadius: 0).format == .magnet)
        #expect(SignSize(width: 220, height: 100, cornerRadius: 0).format == .long)
        #expect(SignSize.long(for: .jrWest) == SignSize(width: 120, height: 33.5, cornerRadius: 0))
        for t in TemplateID.allCases {
            let s = SignSize.long(for: t)
            #expect(s.format == .long && (s.height * 2).rounded() == s.height * 2 && abs(s.aspect - t.longAspect) < 0.1)
        }
    }
}

// MARK: Export

struct Pixels {
    var width: Int, height: Int, bytes: [UInt8], dpi: Double

    init(_ png: Data) throws {
        let source = try #require(CGImageSourceCreateWithData(png as CFData, nil)), image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
        let info = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        dpi = info?[kCGImagePropertyDPIWidth] as? Double ?? 0
        width = image.width; height = image.height
        var buffer = [UInt8](repeating: 0, count: width * height * 4)
        let w = width, h = height
        buffer.withUnsafeMutableBytes { raw in
            let c = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            c?.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        bytes = buffer
    }
    func alpha(_ x: Int, _ y: Int) -> UInt8 { bytes[(y * width + x) * 4 + 3] }
    func pixel(_ x: Int, _ y: Int) -> [UInt8] { Array(bytes[(y * width + x) * 4..<(y * width + x) * 4 + 4]) }
}

@Suite struct Export {
    let design = TemplateID.jrWest.defaultDesign

    @Test func pngSizeAndResolution() throws {
        let p = try Pixels(SignExporter.data(for: design, options: .init()))
        #expect(p.width == 1701 && p.height == 1134)
        #expect(abs(p.dpi - 720) < 0.1)
        // Square corners by default: ink right into all four of them.
        #expect(p.alpha(0, 0) == 255 && p.alpha(1700, 0) == 255 && p.alpha(0, 1133) == 255 && p.alpha(1700, 1133) == 255)
        // Opaque everywhere else, right up to the straight edges.
        #expect(p.alpha(850, 0) == 255 && p.alpha(850, 1133) == 255 && p.alpha(0, 567) == 255 && p.alpha(1700, 567) == 255)
        #expect((100..<1034).allSatisfy { y in (0..<1701).allSatisfy { p.alpha($0, y) == 255 } })
    }

    @Test(arguments: TemplateID.allCases) func squareCorners(_ t: TemplateID) throws {
        for size in [SignSize.magnet, .long(for: t)] {
            #expect(size.cornerRadius == 0)
            for grow in [0.0, 0.2, 2] {
                var corners = 0, curves = 0
                size.outline(grownBy: grow).applyWithBlock { e in
                    switch e.pointee.type {
                    case .addCurveToPoint, .addQuadCurveToPoint: curves += 1
                    case .closeSubpath: break
                    default: corners += 1
                    }
                }
                #expect(curves == 0 && corners >= 4)
            }
        }
        var rounded = t.defaultDesign
        rounded.size.cornerRadius = 3
        let p = try Pixels(SignExporter.data(for: rounded, options: .init(format: .png, dpi: 100)))
        #expect(p.alpha(0, 0) == 0)
    }

    @Test(arguments: [TemplateID.jrWest, .hankyu, .rural]) func mirrorIsExact(_ t: TemplateID) throws {
        let front = try Pixels(SignExporter.data(for: t.defaultDesign, options: .init(dpi: 200, mirrored: false)))
        let back = try Pixels(SignExporter.data(for: t.defaultDesign, options: .init(dpi: 200, mirrored: true)))
        #expect(front.bytes != back.bytes)
        var same = true
        for y in 0..<front.height { for x in 0..<front.width where front.pixel(x, y) != back.pixel(front.width - 1 - x, y) { same = false } }
        #expect(same)
    }

    @Test func bleed() throws {
        let p = try Pixels(SignExporter.data(for: design, options: .init(dpi: 254, mirrored: false, bleed: 2)))
        #expect(p.width == 640 && p.height == 440)
        #expect(p.alpha(0, 0) == 255 && p.alpha(639, 439) == 255)
        #expect(p.pixel(0, 439) == p.pixel(30, 430))   // the band runs into the bleed
        #expect(throws: SignExportError.self) { try SignExporter.data(for: design, options: .init(dpi: 0)) }
    }

    @Test(arguments: TemplateID.allCases) func svg(_ t: TemplateID) throws {
        let data = try SignExporter.data(for: t.defaultDesign, options: .init(format: .svg)), text = String(decoding: data, as: UTF8.self)
        #expect(!text.contains("<text") && !text.contains("nan") && !text.contains("inf"))
        #expect(text.contains("width=\"60mm\" height=\"40mm\" viewBox=\"0 0 60 40\""))
        #expect(text.contains("matrix(-1 0 0 1 60 0)"))
        #expect(XMLParser(data: data).parse())
    }

    @Test func pdfBox() throws {
        let data = try SignExporter.data(for: design, options: .init(format: .pdf, bleed: 1))
        let box = try #require(CGPDFDocument(CGDataProvider(data: data as CFData)!)?.page(at: 1)).getBoxRect(.mediaBox)
        #expect(abs(box.width - 62 / 25.4 * 72) < 0.01 && abs(box.height - 42 / 25.4 * 72) < 0.01)
    }

    @Test func fileNames() {
        #expect(SignExporter.fileName(for: design, options: .init()) == "fukui_60x40mm_720dpi_MIRRORED.png")
        var d = design
        d.name = NameText(kanji: "../São Paulo / Luz: 1")
        d.size = SignSize(width: 60.5, height: 40, cornerRadius: 3)
        #expect(SignExporter.fileName(for: d, options: .init(format: .svg, mirrored: false)) == "sao-paulo-luz-1_60.5x40mm.svg")
        d.name = NameText(kanji: "🚉")
        #expect(SignExporter.fileName(for: d, options: .init(format: .pdf)).hasPrefix("sign_"))
        d.name = NameText(romaji: "Ōsaka-Uehommachi")
        #expect(SignExporter.fileName(for: d, options: .init(format: .pdf)).hasPrefix("osaka-uehommachi_"))
    }

    @Test func cutLine() {
        let text = String(decoding: SignExporter.cutLineSVG(for: .magnet, mirrored: true), as: UTF8.self)
        #expect(text.contains("fill=\"none\"") && text.contains("width=\"60mm\""))
        #expect(XMLParser(data: Data(text.utf8)).parse())
    }
}

@Suite struct Sheets {
    func signs(_ n: Int, _ w: Double, _ h: Double) -> [SignDesign] {
        (0..<n).map { _ in var d = TemplateID.jrWest.defaultDesign; d.id = UUID(); d.size = SignSize(width: w, height: h, cornerRadius: 3); return d }
    }

    @Test func paging() {
        let layout = SignExporter.SheetLayout()
        // 310 x 400 usable: 4 columns (4 x 60 + 3 x 5 = 255), 9 rows (9 x 40 + 8 x 5 = 400).
        let pages = SignExporter.sheetPages(designs: signs(40, 60, 40), layout: layout)
        #expect(pages.map(\.count) == [36, 4])
        #expect(pages[0][0].frame == CGRect(x: 10, y: 10, width: 60, height: 40))
        #expect(pages[0][5].frame == CGRect(x: 75, y: 55, width: 60, height: 40))
        #expect(SignExporter.sheetPages(designs: signs(5, 60, 40), layout: .init(columns: 2))[0][4].frame.origin == CGPoint(x: 10, y: 100))
        #expect(SignExporter.sheetPages(designs: [], layout: layout).isEmpty)
    }

    @Test func mixedSizes() {
        let layout = SignExporter.SheetLayout()
        let all = signs(7, 60, 40) + signs(5, 120, 33.5) + signs(1, 380, 60) + signs(1, 400, 390) + signs(3, 200, 150)
        let pages = SignExporter.sheetPages(designs: all, layout: layout)
        #expect(pages.joined().count == all.count - 1)   // the 400 x 390 one fits neither way
        let turned = pages.joined().first { $0.design.size.width == 380 }
        #expect(turned?.frame.size == CGSize(width: 60, height: 380))
        let bed = CGRect(x: 10, y: 10, width: 310.001, height: 400.001)
        for page in pages {
            for (i, a) in page.enumerated() {
                #expect(bed.contains(a.frame))
                for b in page[(i + 1)...] { #expect(!a.frame.insetBy(dx: -2.49, dy: -2.49).intersects(b.frame.insetBy(dx: -2.49, dy: -2.49))) }
            }
        }
    }

    @Test func files() throws {
        let layout = SignExporter.SheetLayout(bedWidth: 150, bedHeight: 200)
        let page = SignExporter.sheetPages(designs: signs(2, 60, 40) + signs(1, 135, 30), layout: layout)[0]
        #expect(page.contains { $0.frame.height == 135 })
        let p = try Pixels(SignExporter.sheetData(page: page, layout: layout, options: .init(dpi: 127)))
        #expect(p.width == 750 && p.height == 1000 && p.alpha(5, 5) == 0)
        for item in page { #expect(p.alpha(Int(item.frame.midX * 5), Int(item.frame.midY * 5)) == 255) }
        let jig = String(decoding: SignExporter.jigSVG(page: page, layout: layout), as: UTF8.self)
        #expect(jig.components(separatedBy: "<path").count == 4 && jig.contains("viewBox=\"0 0 150 200\""))
        for format in [SignExporter.Format.pdf, .svg] { #expect(try SignExporter.sheetData(page: page, layout: layout, options: .init(format: format)).count > 1000) }
    }

    /// Mirroring happens inside each frame: the jig pocket and the print stay in the same place.
    @Test func mirroredInPlace() throws {
        let layout = SignExporter.SheetLayout(bedWidth: 150, bedHeight: 60), page = SignExporter.sheetPages(designs: signs(1, 60, 40), layout: layout)[0]
        let front = try Pixels(SignExporter.sheetData(page: page, layout: layout, options: .init(dpi: 127, mirrored: false)))
        let back = try Pixels(SignExporter.sheetData(page: page, layout: layout, options: .init(dpi: 127, mirrored: true)))
        var worst = 0
        for y in stride(from: 60, to: 240, by: 3) { for x in 0..<300 { worst = max(worst, abs(Int(front.pixel(50 + x, y)[0]) - Int(back.pixel(349 - x, y)[0]))) } }
        #expect(worst <= 3)
        #expect(back.alpha(45, 150) == 0 && back.alpha(360, 150) == 0)
    }
}
