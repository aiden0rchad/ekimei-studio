import CoreGraphics
import Foundation

/// One drawing step. Strokes and text are already converted to filled outlines.
/// Paths and images are never changed after they are put in an element, so sharing them is safe.
public enum SignElement: @unchecked Sendable {
    case fill(CGPath, RGB, evenOdd: Bool)
    case image(CGImage, CGRect)
}

/// Which field of the design something shows. `.name` is the kanji field, wherever it is printed.
public enum SignRegion: String, CaseIterable, Sendable {
    case name, kana, romaji, number, mark, lineName, locality, left, right
}

public struct SignWarning: Hashable, Sendable {
    public var message: String
    public init(message: String) { self.message = message }
}

/// Finished vector artwork, in mm, origin top-left, y down. Preview and every export format draw exactly these elements.
public struct SignArtwork: Sendable {
    public let size: SignSize
    /// May extend past the trim edge, so bleed can be printed.
    public let elements: [SignElement]
    public let regions: [SignRegion: CGRect]
    public let warnings: [SignWarning]

    /// Ink bounds of every string, badge and mark, for the geometry checks.
    struct Ink: Sendable { var region: SignRegion; var text: String; var bounds: CGRect }
    let inks: [Ink]
    let arrowSides: Set<SignRegion>

    /// Draws into `rect` of a y-down context. With bleed, `rect` covers the trimmed sign plus bleed on every side.
    public func draw(in context: CGContext, rect: CGRect, bleed: Double = 0, clipCorners: Bool = true) {
        guard size.width > 0, size.height > 0 else { return }
        let bleed = max(0, bleed)
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: rect.minX, y: rect.minY)
        context.scaleBy(x: rect.width / (size.width + 2 * bleed), y: rect.height / (size.height + 2 * bleed))
        context.translateBy(x: bleed, y: bleed)
        if clipCorners && bleed == 0 {
            context.addPath(size.outline())
            context.clip()
        } else {
            context.clip(to: CGRect(x: -bleed, y: -bleed, width: size.width + 2 * bleed, height: size.height + 2 * bleed))
        }
        for element in elements {
            switch element {
            case let .fill(path, color, evenOdd):
                context.setFillColor(color.cgColor)
                context.addPath(path)
                context.fillPath(using: evenOdd ? .evenOdd : .winding)
            case let .image(image, frame):
                context.saveGState()
                context.interpolationQuality = .high
                context.translateBy(x: frame.minX, y: frame.maxY)
                context.scaleBy(x: 1, y: -1)
                context.draw(image, in: CGRect(origin: .zero, size: frame.size))
                context.restoreGState()
            }
        }
    }
}

extension SignSize {
    /// The trimmed outline, optionally grown on all sides. Square corners stay square when grown; a radius never exceeds half the shorter side.
    func outline(grownBy grow: Double = 0, at origin: CGPoint = .zero) -> CGPath {
        let rect = CGRect(x: origin.x, y: origin.y, width: width, height: height).insetBy(dx: -grow, dy: -grow)
        guard cornerRadius > 0 else { return CGPath(rect: rect, transform: nil) }
        let r = min(cornerRadius + max(0, grow), min(rect.width, rect.height) / 2)
        return CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
    }
}
