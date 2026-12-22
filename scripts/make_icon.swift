// Draws the app icon: a white station sign with a blue band and arrow. Usage: swift make_icon.swift <folder.iconset>
import AppKit

let folder = URL(filePath: CommandLine.arguments[1], directoryHint: .isDirectory)
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

func rgb(_ hex: UInt32) -> CGColor {
    CGColor(srgbRed: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, alpha: 1)
}

/// On Apple's 1024 grid, y up.
func draw(_ c: CGContext) {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let tile = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 185, cornerHeight: 185, transform: nil)
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -10), blur: 20, color: CGColor(gray: 0, alpha: 0.3))
    c.addPath(tile); c.setFillColor(rgb(0xDCE6EE)); c.fillPath()
    c.restoreGState()
    c.saveGState()
    c.addPath(tile); c.clip()
    c.drawLinearGradient(CGGradient(colorsSpace: space, colors: [rgb(0xF3F7FA), rgb(0xC3D2DE)] as CFArray, locations: nil)!,
                         start: CGPoint(x: 0, y: 924), end: CGPoint(x: 0, y: 100), options: [])
    c.restoreGState()

    let sign = CGRect(x: 182, y: 292, width: 660, height: 440)
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -14), blur: 34, color: CGColor(srgbRed: 0.05, green: 0.15, blue: 0.25, alpha: 0.42))
    c.setFillColor(rgb(0xFFFFFF)); c.fill(sign)
    c.restoreGState()
    c.setFillColor(rgb(0x0072BC)); c.fill(CGRect(x: sign.minX, y: sign.minY, width: sign.width, height: 142))

    // 駅, "station"
    let font = CTFontCreateWithName("HiraginoSans-W7" as CFString, 220, nil)
    var characters = Array("駅".utf16), glyphs = [CGGlyph](repeating: 0, count: 1)
    CTFontGetGlyphsForCharacters(font, &characters, &glyphs, 1)
    if let glyph = CTFontCreatePathForGlyph(font, glyphs[0], nil) {
        let b = glyph.boundingBoxOfPath
        var t = CGAffineTransform(translationX: sign.midX - b.midX, y: sign.minY + 142 + 149 - b.midY)
        c.addPath(glyph.copy(using: &t)!); c.setFillColor(rgb(0x1A1A1A)); c.fillPath()
    }

    // Arrow in the band
    let y = sign.minY + 71.0, tip = sign.maxX - 70, tail = sign.minX + 70
    c.setStrokeColor(rgb(0xFFFFFF)); c.setLineWidth(26); c.setLineJoin(.miter)
    c.move(to: CGPoint(x: tail, y: y)); c.addLine(to: CGPoint(x: tip - 16, y: y)); c.strokePath()
    c.move(to: CGPoint(x: tip - 50, y: y + 42)); c.addLine(to: CGPoint(x: tip - 8, y: y)); c.addLine(to: CGPoint(x: tip - 50, y: y - 42)); c.strokePath()
}

for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let n = points * scale
        let c = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.scaleBy(x: Double(n) / 1024, y: Double(n) / 1024)
        draw(c)
        let png = NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
        try png.write(to: folder.appending(path: "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"))
    }
}
