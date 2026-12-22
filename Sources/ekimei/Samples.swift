import CoreGraphics
import CoreText
import Foundation
import ImageIO
import SignKit

/// Test content and contact sheets.
enum Samples {
    struct Content { var custom: Bool, terminus: Bool, long: Bool, junction: Bool }

    static func design(_ template: TemplateID, _ content: Content) -> SignDesign {
        var d = content.custom ? template.customExample : template.defaultDesign
        if content.long {
            d.name = NameText(kanji: "南阿蘇水の生まれる里白水高原", kana: "みなみあそみずのうまれるさとはくすいこうげん", romaji: "Minamiaso Mizu-no-Umareru-Sato Hakusui-Kogen")
            d.left[0].name = NameText(kanji: "東京ディズニーランド・ステーション", kana: "とうきょうディズニーランド・ステーション", romaji: "Tokyo Disneyland Station")
            d.right[0].name = NameText(kanji: "長者ヶ浜潮騒はまなす公園前", kana: "ちょうじゃがはましおさいはまなすこうえんまえ", romaji: "Chojagahama Shiosai Hamanasu Koen-mae")
        }
        if content.junction {
            let extra = content.custom ? NameText(kanji: "San Jose") : NameText(kanji: "中野新橋", kana: "なかのしんばし", romaji: "Nakano-Shimbashi")
            d.right.append(Neighbor(name: extra, number: d.right[0].number))
        }
        if content.terminus { d.right = []; d.arrows = .left }
        return d
    }

    static func contactSheet(_ designs: [SignDesign], columns: Int, cellWidth: Double) throws -> Data {
        let gap = 36.0, label = 34.0
        let heights = stride(from: 0, to: designs.count, by: columns).map { i in
            designs[i..<min(i + columns, designs.count)].map { cellWidth * $0.size.height / $0.size.width }.max()!
        }
        let width = Double(columns) * (cellWidth + gap) + gap, height = heights.reduce(gap) { $0 + $1 + label + gap }
        guard let c = CGContext(data: nil, width: Int(width), height: Int(height), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { throw SignExportError.cannotRender }
        c.setFillColor(CGColor(srgbRed: 0.80, green: 0.81, blue: 0.83, alpha: 1))
        c.fill(CGRect(x: 0, y: 0, width: width, height: height))
        c.translateBy(x: 0, y: height)
        c.scaleBy(x: 1, y: -1)
        var y = gap
        for (row, h) in heights.enumerated() {
            for column in 0..<columns where row * columns + column < designs.count {
                let d = designs[row * columns + column], x = gap + Double(column) * (cellWidth + gap)
                let text = NSAttributedString(string: d.template.rawValue, attributes: [
                    NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName("HelveticaNeue-Medium" as CFString, 20, nil),
                ])
                c.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
                c.textPosition = CGPoint(x: x, y: y + 18)
                CTLineDraw(CTLineCreateWithAttributedString(text), c)
                SignRenderer.artwork(for: d).draw(in: c, rect: CGRect(x: x, y: y + label, width: cellWidth, height: cellWidth * d.size.height / d.size.width))
            }
            y += h + label + gap
        }
        let out = NSMutableData()
        guard let image = c.makeImage(), let destination = CGImageDestinationCreateWithData(out, "public.png" as CFString, 1, nil) else { throw SignExportError.cannotRender }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw SignExportError.cannotRender }
        return out as Data
    }
}
