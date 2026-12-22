import SignKit
import SwiftUI

/// Bitmap thumbnails and vector artwork, made off the main thread and kept by what the sign looks like.
@MainActor final class RenderCache {
    static let shared = RenderCache()

    struct Key: Hashable, Sendable { var design: SignDesign; var pixels: Int }
    private final class Box<T>: NSObject { let value: T; init(_ v: T) { value = v } }
    private final class KeyBox: NSObject {
        let key: Key
        init(_ k: Key) { key = k }
        override var hash: Int { key.hashValue }
        override func isEqual(_ o: Any?) -> Bool { (o as? KeyBox)?.key == key }
    }
    private let images = NSCache<KeyBox, Box<CGImage>>()
    private let artworks = NSCache<KeyBox, Box<SignArtwork>>()

    init() { images.countLimit = 600; artworks.countLimit = 400 }

    func image(_ design: SignDesign, pixels: Int) -> CGImage? { images.object(forKey: KeyBox(Key(design: design.drawingKey, pixels: pixels)))?.value }

    func makeImage(_ design: SignDesign, pixels: Int) async -> CGImage? {
        let key = KeyBox(Key(design: design.drawingKey, pixels: pixels))
        if let hit = images.object(forKey: key) { return hit.value }
        let task = Task.detached(priority: .userInitiated) { Self.draw(design, pixels: pixels) }
        let image = await withTaskCancellationHandler { await task.value } onCancel: { task.cancel() }
        if let image { images.setObject(Box(image), forKey: key) }
        return image
    }

    func artwork(_ design: SignDesign) async -> SignArtwork {
        let key = KeyBox(Key(design: design.drawingKey, pixels: 0))
        if let hit = artworks.object(forKey: key) { return hit.value }
        let art = await Task.detached(priority: .userInitiated) { SignRenderer.artwork(for: design) }.value
        artworks.setObject(Box(art), forKey: key)
        return art
    }

    /// The longer side is `pixels` long.
    nonisolated static func draw(_ design: SignDesign, pixels: Int) -> CGImage? {
        guard !Task.isCancelled else { return nil }
        let s = design.size, k = Double(pixels) / max(s.width, s.height, 1)
        let w = max(1, Int((s.width * k).rounded())), h = max(1, Int((s.height * k).rounded()))
        guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        c.translateBy(x: 0, y: Double(h)); c.scaleBy(x: 1, y: -1)
        SignRenderer.artwork(for: design).draw(in: c, rect: CGRect(x: 0, y: 0, width: w, height: h))
        return c.makeImage()
    }
}

/// A small picture of a sign that fits inside `box`.
struct SignThumbnail: View {
    let design: SignDesign
    var box: CGSize
    @State private var image: CGImage?
    @Environment(\.displayScale) private var scale

    private var fitted: CGSize {
        let k = min(box.width / design.size.width, box.height / design.size.height)
        return CGSize(width: design.size.width * k, height: design.size.height * k)
    }
    private var pixels: Int { Int(max(fitted.width, fitted.height) * max(scale, 2)) }

    var body: some View {
        let shown = RenderCache.shared.image(design, pixels: pixels) ?? image
        ZStack {
            if let shown { Image(decorative: shown, scale: 1).resizable().interpolation(.high) } else { Rectangle().fill(.quaternary) }
        }
        .frame(width: fitted.width, height: fitted.height)
        .overlay { Rectangle().strokeBorder(.primary.opacity(0.12), lineWidth: 0.5) }
        .frame(width: box.width, height: box.height)
        .task(id: RenderCache.Key(design: design.drawingKey, pixels: pixels)) {
            image = await RenderCache.shared.makeImage(design, pixels: pixels) ?? image
        }
        .accessibilityHidden(true)
    }
}
