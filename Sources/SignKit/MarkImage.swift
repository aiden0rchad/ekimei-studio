import AppKit
import ImageIO
import Synchronization

/// User-supplied logos: PNG, JPEG, PDF or SVG.
enum MarkImage {
    private struct Entry: Sendable { var data: Data; var pixels: Int; var image: CGImage }
    private static let last = Mutex<Entry?>(nil)   // the preview redraws the same logo on every edit

    static func load(_ data: Data, heightInMM: Double) -> CGImage? {
        let pixels = max(16, Int((heightInMM / 25.4 * 1440).rounded()))
        if let hit = last.withLock({ $0 }), hit.pixels == pixels, hit.data == data { return hit.image }
        guard let image = bitmap(data) ?? vector(data, height: pixels) else { return nil }
        last.withLock { $0 = Entry(data: data, pixels: pixels, image: image) }
        return image
    }

    private static func bitmap(_ data: Data) -> CGImage? {
        guard !data.isEmpty, !data.starts(with: Data("%PDF".utf8)),
              let source = CGImageSourceCreateWithData(data as CFData, nil), CGImageSourceGetCount(source) > 0,
              let type = CGImageSourceGetType(source) as String?, !type.contains("svg"), !type.contains("pdf") else { return nil }
        // Applies EXIF rotation; photos far beyond print resolution are reduced.
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 4096,
        ] as CFDictionary)
    }

    private static func vector(_ data: Data, height: Int) -> CGImage? {
        guard let image = NSImage(data: data), image.size.width > 0, image.size.height > 0 else { return nil }
        let width = min(16384, max(1, Int((Double(height) * image.size.width / image.size.height).rounded())))
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        image.draw(in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()
    }
}
