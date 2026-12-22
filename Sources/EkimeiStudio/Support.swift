import AppKit
import SignKit
import SwiftUI

extension Color {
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
            .textFieldStyle(.plain)
            .multilineTextAlignment(.trailing)
            .monospacedDigit()
            .focused($focused)
            .padding(.horizontal, 9).frame(width: width, height: 30)
            .well(focused: focused)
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
        .textFieldStyle(.plain)
        .font(.callout.monospaced())
        .focused($focused)
        .padding(.horizontal, 8).frame(width: 78, height: 28)
        .well(focused: focused)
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
