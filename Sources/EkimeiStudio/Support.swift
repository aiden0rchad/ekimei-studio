import AppKit
import SignKit
import SwiftUI

extension Color {
    /// What signs lie on: the system's under-page grey, softened so white signs stand out without the window turning dark.
    static let table = Color(nsColor: .underPageBackgroundColor).mix(with: Color(nsColor: .windowBackgroundColor), by: 0.6)

    init(_ c: RGB) { self.init(.sRGB, red: c.r, green: c.g, blue: c.b) }
}

extension RGB {
    @MainActor init(_ color: Color) {
        let c = NSColor(color).usingColorSpace(.sRGB) ?? .black
        func q(_ v: CGFloat) -> Double { (min(max(Double(v), 0), 1) * 255).rounded() / 255 }
        self.init(q(c.redComponent), q(c.greenComponent), q(c.blueComponent))
    }
}

/// A line's colour as a small dot, with a hairline so pale lines stay visible.
struct LineDot: View {
    var color: RGB
    var size: CGFloat = 9
    var body: some View {
        Circle().fill(Color(color)).frame(width: size, height: size)
            .overlay { Circle().strokeBorder(.primary.opacity(0.18), lineWidth: 0.5) }
            .accessibilityHidden(true)
    }
}

/// Wraps rows and centres them.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    private func rows(_ width: CGFloat, _ subviews: Subviews) -> [[(Int, CGSize)]] {
        var rows: [[(Int, CGSize)]] = [], x: CGFloat = 0
        for i in subviews.indices {
            let s = subviews[i].sizeThatFits(.unspecified)
            if rows.isEmpty || x + s.width > width { rows.append([]); x = 0 }
            rows[rows.count - 1].append((i, s)); x += s.width + spacing
        }
        return rows
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let r = rows(proposal.width ?? .infinity, subviews)
        let width = r.map { $0.reduce(0) { $0 + $1.1.width } + CGFloat($0.count - 1) * spacing }.max() ?? 0
        return CGSize(width: width, height: r.reduce(0) { $0 + ($1.map(\.1.height).max() ?? 0) } + CGFloat(max(0, r.count - 1)) * spacing)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(bounds.width, subviews) {
            let height = row.map(\.1.height).max() ?? 0
            var x = bounds.midX - (row.reduce(0) { $0 + $1.1.width } + CGFloat(row.count - 1) * spacing) / 2
            for (i, s) in row {
                subviews[i].place(at: CGPoint(x: x, y: y + (height - s.height) / 2), proposal: ProposedViewSize(s))
                x += s.width + spacing
            }
            y += height + spacing
        }
    }
}

/// A number in millimetres. Valid values show at once; Return or leaving the field settles the rest.
struct NumberField: View {
    var label: String
    var value: Double
    var unit: String? = "mm"
    var width: CGFloat = 64
    var range: ClosedRange<Double>? = nil
    var live: ((Double) -> Void)? = nil
    var commit: (Double) -> Void

    @State private var draft: String?
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 4) {
            TextField(label, text: Binding { draft ?? SizeMath.text(value) } set: { t in
                guard focused else { return }
                draft = t
                if let live, let v = SizeMath.parse(t), range?.contains(v) ?? true { live(v) }
            })
            .labelsHidden()
            .textFieldStyle(.roundedBorder)
            .multilineTextAlignment(.trailing)
            .monospacedDigit()
            .frame(width: width)
            .focused($focused)
            .onSubmit(settle)
            .onChange(of: focused) { _, on in if !on { settle() } }
            .accessibilityLabel(label)
            if let unit { Text(unit).foregroundStyle(.secondary) }
        }
    }

    private func settle() {
        guard let text = draft else { return }
        draft = nil
        if let v = SizeMath.parse(text) ?? (Double(text) == 0 ? 0 : nil) { commit(v) }
    }
}

/// #0072BC, editable. Bad text is ignored and put back.
struct HexField: View {
    var label: String
    var color: RGB
    var commit: (RGB) -> Void
    @State private var draft: String?
    @FocusState private var focused: Bool

    var body: some View {
        TextField(label, text: Binding { draft ?? color.hex } set: { t in
            guard focused else { return }
            draft = t
            let digits = t.hasPrefix("#") ? t.dropFirst() : Substring(t)
            if digits.count == 6, let c = RGB(hex: t) { commit(c) }
        })
        .labelsHidden()
        .textFieldStyle(.roundedBorder)
        .font(.callout.monospaced())
        .frame(width: 74)
        .focused($focused)
        .onSubmit { draft = nil }
        .onChange(of: focused) { _, on in if !on { draft = nil } }
        .accessibilityLabel("\(label) hex code")
    }
}

/// Asks for a name, then saves. Used for looks, themes and sizes.
struct NamePrompt: ViewModifier {
    var title: String
    @Binding var isPresented: Bool
    var suggestion: String
    var save: (String) -> Void
    @State private var name = ""

    func body(content: Content) -> some View {
        content.alert(title, isPresented: $isPresented) {
            TextField("Name", text: $name)
            Button("Save") { let n = name.trimmingCharacters(in: .whitespaces); save(n.isEmpty ? suggestion : n) }
            Button("Cancel", role: .cancel) {}
        }
        .onChange(of: isPresented) { _, on in if on { name = suggestion } }
    }
}
extension View {
    func namePrompt(_ title: String, isPresented: Binding<Bool>, suggestion: String, save: @escaping (String) -> Void) -> some View {
        modifier(NamePrompt(title: title, isPresented: isPresented, suggestion: suggestion, save: save))
    }
}
