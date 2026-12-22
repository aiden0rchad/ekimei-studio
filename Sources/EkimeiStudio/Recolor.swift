import Foundation
import SignKit

/// The seven colours a person can change on a sign.
enum ColorPart: String, CaseIterable, Identifiable, Sendable {
    case background, band, bandText, text, accent, mark, number

    var id: String { rawValue }
    var label: String {
        switch self {
        case .background: "Background"
        case .band: "Band"
        case .bandText: "Band text"
        case .text: "Text"
        case .accent: "Accent"
        case .mark: "Operator mark"
        case .number: "Number badge"
        }
    }
}

extension RGB {
    /// WCAG contrast ratio, 1...21.
    func contrast(with other: RGB) -> Double {
        let a = luminance, b = other.luminance
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    /// The same colour for a person: the database rounds some values differently.
    func isClose(to other: RGB) -> Bool {
        max(abs(r - other.r), abs(g - other.g), abs(b - other.b)) < 0.04
    }

    /// White or near-black. White wins while it is readable, as on real signs.
    var printableInk: RGB { RGB.white.contrast(with: self) >= 3 ? .white : .ink }
}

extension SignDesign {
    func color(_ part: ColorPart) -> RGB? {
        switch part {
        case .background: palette.background
        case .band: palette.band
        case .bandText: palette.bandText
        case .text: palette.text
        case .accent: palette.accent
        case .mark: palette.mark
        case .number: number?.color ?? (left + right).lazy.compactMap(\.number?.color).first
        }
    }

    mutating func setColor(_ part: ColorPart, _ color: RGB) {
        switch part {
        case .background: palette.background = color
        case .band: palette.band = color
        case .bandText: palette.bandText = color
        case .text: palette.text = color
        case .accent: palette.accent = color
        case .mark: palette.mark = color
        case .number:
            // Neighbours on the same line follow; a through service with its own colour doesn't.
            guard let old = self.color(.number) else { return }
            mapNumbers { if $0.color.isClose(to: old) { $0.color = color } }
        }
    }

    mutating func mapNumbers(_ change: (inout StationNumber) -> Void) {
        if number != nil { change(&number!) }
        for i in left.indices where left[i].number != nil { change(&left[i].number!) }
        for i in right.indices where right[i].number != nil { change(&right[i].number!) }
    }

    /// Takes every colour from `other`; text, layout and size stay. Badge colours are matched by place.
    func withColors(of other: SignDesign) -> SignDesign {
        var d = self
        d.palette = other.palette
        let own = other.color(.number)
        if let c = other.number?.color ?? own { d.number?.color = c }
        func restore(_ mine: inout [Neighbor], _ theirs: [Neighbor]) {
            for i in mine.indices {
                let same = theirs.first { $0.number?.symbol == mine[i].number?.symbol && $0.name.kanji == mine[i].name.kanji }
                if let c = same?.number?.color ?? own { mine[i].number?.color = c }
            }
        }
        restore(&d.left, other.left + other.right)
        restore(&d.right, other.right + other.left)
        return d
    }

    /// The whole sign in a new main colour. Everything `original` painted in its main colour follows, other colours stay.
    /// Always worked out from `original`, so trying ten colours in a row ends exactly where picking the tenth would.
    /// A part the person has set by hand keeps its colour.
    func recolored(from original: SignDesign, main: RGB) -> SignDesign {
        let target = original.painted(main), current = original.painted(palette.band)
        var d = self
        d.palette.band = target.palette.band
        d.palette.bandText = target.palette.bandText
        for part in [ColorPart.background, .text, .accent, .mark] {
            guard let mine = color(part), let first = original.color(part), let expected = current.color(part), let new = target.color(part) else { continue }
            if mine == first || mine == expected { d.setColor(part, new) }
        }
        // Text on a panel that follows must stay readable even after a hand-picked text colour.
        if d.palette.background != palette.background, d.palette.text.contrast(with: d.palette.background) < 3 { d.palette.text = d.palette.background.printableInk }

        let old = original.palette.band, now = palette.band
        func follow(_ number: inout StationNumber?, _ first: RGB?) {
            guard let mine = number?.color, let first else { return }
            if first.isClose(to: old), mine == first || mine == now { number!.color = main == old ? first : main }
        }
        let firsts = original.left + original.right
        func firstColor(_ n: Neighbor) -> RGB? {
            firsts.first { $0.name.kanji == n.name.kanji && $0.number?.symbol == n.number?.symbol }?.number?.color ?? original.color(.number)
        }
        follow(&d.number, original.number?.color ?? original.color(.number))
        for i in d.left.indices { follow(&d.left[i].number, firstColor(d.left[i])) }
        for i in d.right.indices { follow(&d.right[i].number, firstColor(d.right[i])) }
        return d
    }

    /// `self` with its own main colour replaced; badges are handled by the caller.
    private func painted(_ main: RGB) -> SignDesign {
        let old = palette.band
        guard main != old else { return self }
        var d = self
        d.palette.band = main
        d.palette.bandText = main.printableInk
        if palette.accent.isClose(to: old) { d.palette.accent = main }
        if palette.mark.isClose(to: old) { d.palette.mark = main }
        if palette.background.isClose(to: old) {
            d.palette.background = main
            // Black text on Kintetsu's black band is not "the main colour", so text only ever changes to stay readable.
            d.palette.text = main.printableInk
            // A white mark on a dark panel would vanish on a pale one.
            if d.palette.mark != main, d.palette.mark.contrast(with: main) < 1.6 { d.palette.mark = main.printableInk }
        }
        return d
    }
}
