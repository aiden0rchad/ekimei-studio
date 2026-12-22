import CoreGraphics
import Foundation
import ImageIO

public enum SignExportError: Error, LocalizedError {
    case badSize, cannotRender
    public var errorDescription: String? {
        switch self {
        case .badSize: "The sign's size or resolution is not usable."
        case .cannotRender: "The file could not be created."
        }
    }
}

public enum SignExporter {
    public enum Format: String, Codable, CaseIterable, Sendable { case png, pdf, svg }

    public struct Options: Codable, Hashable, Sendable {
        public var format: Format
        public var dpi: Int
        /// Flipped left to right, for printing on the back of clear acrylic.
        public var mirrored: Bool
        /// Extra artwork past the trim edge, mm. Corners are then square.
        public var bleed: Double
        public init(format: Format = .png, dpi: Int = 720, mirrored: Bool = true, bleed: Double = 0) {
            self.format = format; self.dpi = dpi; self.mirrored = mirrored; self.bleed = bleed
        }
    }

    public struct SheetLayout: Codable, Hashable, Sendable {
        public var bedWidth: Double, bedHeight: Double, margin: Double, gap: Double
        public var columns: Int?
        public init(bedWidth: Double = 330, bedHeight: Double = 420, margin: Double = 10, gap: Double = 5, columns: Int? = nil) {
            self.bedWidth = bedWidth; self.bedHeight = bedHeight; self.margin = margin; self.gap = gap; self.columns = columns
        }
    }

    // MARK: Single signs

    public static func data(for design: SignDesign, options: Options) throws -> Data {
        let bleed = max(0, options.bleed), s = design.size
        guard s.width > 0, s.height > 0 else { throw SignExportError.badSize }
        let frame = CGRect(x: bleed, y: bleed, width: s.width, height: s.height)
        return try render([Placed(artwork: SignRenderer.artwork(for: design), frame: frame, turned: false)],
                          canvas: CGSize(width: s.width + 2 * bleed, height: s.height + 2 * bleed), bleed: bleed, options: options)
    }

    /// Outline for a laser cutter, in mm.
    public static func cutLineSVG(for size: SignSize, mirrored: Bool) -> Data {
        // The outline is symmetric, so mirroring doesn't change it; the group keeps the file consistent with the artwork.
        let path = "<path d=\"\(svgPath(size.outline()))\" fill=\"none\" stroke=\"#FF0000\" stroke-width=\"0.1\"/>"
        return svgDocument(CGSize(width: size.width, height: size.height), body: mirrored ? mirrorGroup(path, width: size.width) : path)
    }

    /// fukui_60x40mm_720dpi_MIRRORED.png
    public static func fileName(for design: SignDesign, options: Options) -> String {
        func slug(_ s: String) -> String {
            let latin = s.applyingTransform(.toLatin, reverse: false)?.applyingTransform(.stripDiacritics, reverse: false) ?? s
            let mapped = latin.lowercased().map { $0.isASCII && ($0.isLetter || $0.isNumber) ? $0 : "-" }
            return String(String(mapped).split(separator: "-").joined(separator: "-").prefix(60))
        }
        let name = [design.name.romaji, design.name.kana, design.name.kanji].lazy.map(slug).first { !$0.isEmpty } ?? "sign"
        var parts = [name, "\(mm(design.size.width))x\(mm(design.size.height))mm"]
        if options.format == .png { parts.append("\(options.dpi)dpi") }
        if options.bleed > 0 { parts.append("bleed\(mm(options.bleed))mm") }
        if options.mirrored { parts.append("MIRRORED") }
        return parts.joined(separator: "_") + "." + options.format.rawValue
    }

    // MARK: Sheets

    /// Places designs in rows, tallest first, on as many beds as needed. Equal sizes keep their order. A sign that only fits
    /// the bed turned by 90° gets a frame with width and height swapped. Signs larger than the bed are left out.
    public static func sheetPages(designs: [SignDesign], layout: SheetLayout) -> [[(design: SignDesign, frame: CGRect)]] {
        let right = layout.bedWidth - layout.margin, bottom = layout.bedHeight - layout.margin
        let roomX = right - layout.margin + 1e-6, roomY = bottom - layout.margin + 1e-6
        let items = designs.enumerated().compactMap { i, d -> (index: Int, design: SignDesign, size: CGSize)? in
            let s = CGSize(width: d.size.width, height: d.size.height), t = CGSize(width: s.height, height: s.width)
            if s.width <= roomX && s.height <= roomY { return (i, d, s) }
            return t.width <= roomX && t.height <= roomY ? (i, d, t) : nil
        }.sorted { $0.size.height != $1.size.height ? $0.size.height > $1.size.height : $0.index < $1.index }

        var pages: [[(design: SignDesign, frame: CGRect)]] = []
        var x = layout.margin, y = layout.margin, row = 0.0, inRow = 0
        for item in items {
            if inRow > 0, x + item.size.width > right + 1e-6 || inRow >= layout.columns ?? .max {
                x = layout.margin; y += row + layout.gap; row = 0; inRow = 0
            }
            if pages.isEmpty || (inRow == 0 && y + item.size.height > bottom + 1e-6) {
                pages.append([]); x = layout.margin; y = layout.margin; row = 0; inRow = 0
            }
            pages[pages.count - 1].append((item.design, CGRect(origin: CGPoint(x: x, y: y), size: item.size)))
            x += item.size.width + layout.gap; row = max(row, item.size.height); inRow += 1
        }
        return pages
    }

    /// One page at the size of the bed. Each sign is mirrored in its own frame, so positions match the jig.
    public static func sheetData(page: [(design: SignDesign, frame: CGRect)], layout: SheetLayout, options: Options) throws -> Data {
        let placed = page.map { item in
            Placed(artwork: SignRenderer.artwork(for: item.design), frame: item.frame,
                   turned: abs(item.frame.width - item.design.size.width) > 0.01 || abs(item.frame.height - item.design.size.height) > 0.01)
        }
        return try render(placed, canvas: CGSize(width: layout.bedWidth, height: layout.bedHeight), bleed: min(max(0, options.bleed), layout.gap / 2), options: options)
    }

    /// Pockets that hold the blanks in place, each grown by `clearance` on every side.
    public static func jigSVG(page: [(design: SignDesign, frame: CGRect)], layout: SheetLayout, clearance: Double = 0.2) -> Data {
        let paths = page.map { item in
            let size = SignSize(width: item.frame.width, height: item.frame.height, cornerRadius: item.design.size.cornerRadius)
            return "<path d=\"\(svgPath(size.outline(grownBy: clearance, at: item.frame.origin)))\" fill=\"none\" stroke=\"#FF0000\" stroke-width=\"0.1\"/>"
        }
        return svgDocument(CGSize(width: layout.bedWidth, height: layout.bedHeight), body: paths.joined(separator: "\n"))
    }

    // MARK: Rendering

    private struct Placed {
        var artwork: SignArtwork
        var frame: CGRect
        var turned: Bool

        /// From the sign's own mm to canvas mm.
        func transform(mirrored: Bool) -> CGAffineTransform {
            let s = artwork.size
            var t = CGAffineTransform(translationX: frame.minX, y: frame.minY)
            if turned { t = t.translatedBy(x: frame.width, y: 0).rotated(by: .pi / 2) }
            return mirrored ? t.translatedBy(x: s.width, y: 0).scaledBy(x: -1, y: 1) : t
        }
        func shape(bleed: Double) -> CGPath {
            let s = artwork.size
            return bleed > 0 ? CGPath(rect: CGRect(x: -bleed, y: -bleed, width: s.width + 2 * bleed, height: s.height + 2 * bleed), transform: nil) : s.outline()
        }
    }

    private static func render(_ signs: [Placed], canvas: CGSize, bleed: Double, options: Options) throws -> Data {
        switch options.format {
        case .png: try png(signs, canvas: canvas, bleed: bleed, options: options)
        case .pdf: try pdf(signs, canvas: canvas, bleed: bleed, mirrored: options.mirrored)
        case .svg: svg(signs, canvas: canvas, bleed: bleed, mirrored: options.mirrored)
        }
    }

    private static func png(_ signs: [Placed], canvas: CGSize, bleed: Double, options: Options) throws -> Data {
        let scale = Double(options.dpi) / 25.4
        guard options.dpi > 0, options.dpi <= 4800, canvas.width * scale < 60000, canvas.height * scale < 60000 else { throw SignExportError.badSize }
        let width = max(1, Int((canvas.width * scale).rounded())), height = max(1, Int((canvas.height * scale).rounded()))
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw SignExportError.cannotRender }
        // y-down mm, stretched by less than half a pixel so the artwork meets the canvas edges exactly.
        context.translateBy(x: 0, y: Double(height))
        context.scaleBy(x: Double(width) / canvas.width, y: -Double(height) / canvas.height)
        let single = signs.count == 1 && signs[0].frame.width + 2 * bleed == canvas.width
        for sign in signs {
            context.saveGState()
            // A single sign is flipped pixel by pixel below, which makes it an exact mirror image of the front view.
            context.concatenate(sign.transform(mirrored: options.mirrored && !single))
            context.addPath(sign.shape(bleed: bleed))
            context.clip()
            // Drawn as one layer: overlapping shapes can't build up different opacity along the rounded corners.
            context.beginTransparencyLayer(auxiliaryInfo: nil)
            let s = sign.artwork.size
            sign.artwork.draw(in: context, rect: CGRect(x: -1, y: -1, width: s.width + 2, height: s.height + 2).insetBy(dx: -bleed, dy: -bleed), bleed: bleed + 1, clipCorners: false)
            context.endTransparencyLayer()
            context.restoreGState()
        }
        if options.mirrored && single, let base = context.data {
            let pixels = base.bindMemory(to: UInt32.self, capacity: width * height)
            for row in 0..<height {
                var line = UnsafeMutableBufferPointer(start: pixels + row * width, count: width)
                line.reverse()
            }
        }
        let out = NSMutableData()
        guard let image = context.makeImage(), let destination = CGImageDestinationCreateWithData(out, "public.png" as CFString, 1, nil) else { throw SignExportError.cannotRender }
        CGImageDestinationAddImage(destination, image, [kCGImagePropertyDPIWidth: options.dpi, kCGImagePropertyDPIHeight: options.dpi] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw SignExportError.cannotRender }
        return out as Data
    }

    private static func pdf(_ signs: [Placed], canvas: CGSize, bleed: Double, mirrored: Bool) throws -> Data {
        let out = NSMutableData(), pt = 72 / 25.4
        var box = CGRect(x: 0, y: 0, width: canvas.width * pt, height: canvas.height * pt)
        guard let consumer = CGDataConsumer(data: out), let context = CGContext(consumer: consumer, mediaBox: &box, nil) else { throw SignExportError.cannotRender }
        context.beginPDFPage(nil)
        context.translateBy(x: 0, y: box.height)
        context.scaleBy(x: pt, y: -pt)
        for sign in signs {
            context.saveGState()
            context.concatenate(sign.transform(mirrored: mirrored))
            let s = sign.artwork.size
            sign.artwork.draw(in: context, rect: CGRect(x: -bleed, y: -bleed, width: s.width + 2 * bleed, height: s.height + 2 * bleed), bleed: bleed)
            context.restoreGState()
        }
        context.endPDFPage()
        context.closePDF()
        return out as Data
    }

    private static func svg(_ signs: [Placed], canvas: CGSize, bleed: Double, mirrored: Bool) -> Data {
        var body: [String] = []
        for sign in signs {
            let shape = sign.shape(bleed: bleed), inner = shape.boundingBox.insetBy(dx: sign.artwork.size.cornerRadius, dy: sign.artwork.size.cornerRadius)
            // Shapes are cut to the outline here, because clip paths aren't reliable in laser and printer software.
            var parts: [String] = []
            for element in sign.artwork.elements {
                switch element {
                case let .fill(path, color, evenOdd):
                    let needsCut = !inner.contains(path.boundingBoxOfPath)
                    let cut = needsCut ? path.intersection(shape, using: evenOdd ? .evenOdd : .winding) : path
                    if cut.isEmpty { continue }
                    parts.append("<path fill=\"\(color.hex)\"\(evenOdd && !needsCut ? " fill-rule=\"evenodd\"" : "") d=\"\(svgPath(cut))\"/>")
                case let .image(image, r):
                    let data = NSMutableData()
                    guard let destination = CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil) else { continue }
                    CGImageDestinationAddImage(destination, image, nil)
                    guard CGImageDestinationFinalize(destination) else { continue }
                    parts.append("<image x=\"\(f(r.minX))\" y=\"\(f(r.minY))\" width=\"\(f(r.width))\" height=\"\(f(r.height))\" preserveAspectRatio=\"none\" href=\"data:image/png;base64,\((data as Data).base64EncodedString())\"/>")
                }
            }
            let t = sign.transform(mirrored: mirrored)
            let matrix = [t.a, t.b, t.c, t.d, t.tx, t.ty].map { f($0) }.joined(separator: " ")
            body.append("<g transform=\"matrix(\(matrix))\">\n\(parts.joined(separator: "\n"))\n</g>")
        }
        return svgDocument(canvas, body: body.joined(separator: "\n"))
    }

    // MARK: SVG text

    private static func svgDocument(_ size: CGSize, body: String) -> Data {
        Data("""
        <?xml version="1.0" encoding="UTF-8"?>
        <svg xmlns="http://www.w3.org/2000/svg" width="\(f(size.width))mm" height="\(f(size.height))mm" viewBox="0 0 \(f(size.width)) \(f(size.height))">
        \(body)
        </svg>

        """.utf8)
    }

    private static func mirrorGroup(_ body: String, width: Double) -> String { "<g transform=\"matrix(-1 0 0 1 \(f(width)) 0)\">\(body)</g>" }

    /// Up to 4 decimals, no exponent, no trailing zeros.
    private static func f(_ v: Double) -> String {
        let n = Int((v * 10000).rounded())
        if n == 0 { return "0" }
        var s = String(abs(n) % 10000)
        s = String(repeating: "0", count: 4 - s.count) + s
        while s.hasSuffix("0") { s.removeLast() }
        return (n < 0 ? "-" : "") + "\(abs(n) / 10000)" + (s.isEmpty ? "" : "." + s)
    }
    private static func mm(_ v: Double) -> String { f((v * 100).rounded() / 100) }

    private static func svgPath(_ path: CGPath) -> String {
        var d = ""
        func p(_ point: CGPoint) -> String { "\(f(point.x)) \(f(point.y))" }
        path.applyWithBlock { pointer in
            let e = pointer.pointee, q = e.points
            switch e.type {
            case .moveToPoint: d += "M\(p(q[0]))"
            case .addLineToPoint: d += "L\(p(q[0]))"
            case .addQuadCurveToPoint: d += "Q\(p(q[0])) \(p(q[1]))"
            case .addCurveToPoint: d += "C\(p(q[0])) \(p(q[1])) \(p(q[2]))"
            case .closeSubpath: d += "Z"
            @unknown default: break
            }
        }
        return d
    }
}
