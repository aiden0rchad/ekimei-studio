import Foundation
import SignKit

enum SizeChoice: String, Codable, CaseIterable, Identifiable {
    case magnet, long, custom
    var id: String { rawValue }
    var label: String {
        switch self {
        case .magnet: "Magnet"
        case .long: "Long sign"
        case .custom: "Custom"
        }
    }
}

enum SignSide: String, CaseIterable, Identifiable {
    case left, right
    var id: String { rawValue }
    var label: String { self == .left ? "Left" : "Right" }
}

/// The sign being worked on: what it looks like now, what it started as, and where it came from.
struct SignDocument: Codable, Equatable, Sendable {
    var design: SignDesign
    /// What "Revert to original" goes back to.
    var original: SignDesign
    /// What "Original" means in the colour controls: the railway's colours, or those of the look put on later.
    var colorBase: SignDesign
    var stationID: Int?
    /// Database stations behind the neighbours, in the same order as `design.left` and `design.right`.
    var leftIDs: [Int?] = []
    var rightIDs: [Int?] = []
    var longVowels = false
    var flipped = false
    var originalLeftIDs: [Int?] = []
    var originalRightIDs: [Int?] = []
    var originalFlipped = false
    var sizeChoice: SizeChoice = .magnet
    /// Set once the sign is in My signs.
    var savedID: UUID?
    var title: String?

    var isCustom: Bool { stationID == nil }

    /// Size and fonts are settings that carry over from sign to sign, so they don't count as edits.
    var isEdited: Bool {
        var a = design
        a.size = original.size; a.fonts = original.fonts; a.id = original.id
        return a != original
    }

    var colorsChanged: Bool { ColorPart.allCases.contains(where: isChanged) }
    func isChanged(_ part: ColorPart) -> Bool { design.color(part) != colorBase.color(part) }

    var displayName: String { title ?? design.displayName }

    func ids(_ side: SignSide) -> [Int?] { side == .left ? leftIDs : rightIDs }
}

extension SignDesign {
    var displayName: String {
        [name.romaji, name.kanji, name.kana].first { !$0.trimmingCharacters(in: .whitespaces).isEmpty } ?? "Untitled sign"
    }

    /// Equal for signs that look the same. Every design gets a random id.
    var drawingKey: SignDesign { var d = self; d.id = Self.noID; return d }
    private static let noID = UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))

    subscript(side: SignSide) -> [Neighbor] {
        get { side == .left ? left : right }
        set { if side == .left { left = newValue } else { right = newValue } }
    }
}

/// A complete look that can go on any sign: a railway's, or one the person saved.
struct Look: Hashable, Sendable {
    var name: String
    var template: TemplateID
    var palette: Palette
    var mark: OperatorMark
    var lead: LeadScript
    var showsNumber: Bool
    var badgeShape: BadgeShape?
    var badgeColor: RGB?
    var fonts: SignFonts?
    var size: SignSize?
    var sizeChoice: SizeChoice?

    func apply(to design: inout SignDesign) {
        design.template = template
        design.palette = palette
        design.mark = mark
        design.lead = lead
        design.showsNumber = showsNumber
        if let fonts { design.fonts = fonts }
        design.mapNumbers {
            if let badgeShape { $0.shape = badgeShape }
            if let badgeColor { $0.color = badgeColor }
        }
    }
}

/// Which fields a layout prints, found by drawing it once with everything filled in.
@MainActor enum TemplateTraits {
    private static var cache: [String: Set<SignRegion>] = [:]

    static func fields(_ template: TemplateID, _ format: SignFormat) -> Set<SignRegion> {
        let key = template.rawValue + format.rawValue
        if let hit = cache[key] { return hit }
        var d = template.defaultDesign
        d.name = NameText(kanji: "駅", kana: "えき", romaji: "Eki")
        d.locality = "福井県"
        d.lineName = NameText(kanji: "本線", kana: "", romaji: "Main")
        d.mark = .text("RAIL")
        d.showsNumber = true
        d.number = StationNumber(symbol: "A", number: "01", shape: d.number?.shape ?? .ring, color: d.palette.band)
        d.size = format == .long ? .long(for: template) : .magnet
        let found = Set(SignRenderer.artwork(for: d).regions.keys)
        cache[key] = found
        return found
    }
}
