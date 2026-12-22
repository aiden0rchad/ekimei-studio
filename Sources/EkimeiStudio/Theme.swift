import AppKit
import SignKit
import SwiftUI

/// The app's own look, taken from the card a station magnet is sold on: indigo, an orange stripe, a yellow oval.
extension Color {
    static let stage = Color(light: "#2F2B7C", dark: "#211E5B")
    /// The sea on the map: a step below the stage.
    static let deep = Color(light: "#252164", dark: "#181545")
    /// Prefectures and cities, and the ones to choose from.
    static let land = Color(light: "#454099", dark: "#37337C")
    static let landOpen = Color(light: "#5B55B5", dark: "#4A4596")
    /// Rail maps are printed on white, even at night.
    static let paper = Color(light: "#FFFFFF", dark: "#F1F1F6")
    static let ink = Color(light: "#1C1B2E", dark: "#1C1B2E")
    static let here = Color(light: "#D7263D", dark: "#D7263D")
    static let stripe = Color(light: "#EB7025", dark: "#E46A20")
    static let oval = Color(light: "#FFE21F", dark: "#FFDD1A")
    /// Text on yellow, whatever the appearance.
    static let onOval = Color(light: "#231F63", dark: "#1B184F")

    static let panel = Color(light: "#FFFFFF", dark: "#17152F")
    static let well = Color(light: "#F1F1F7", dark: "#24223F")
    static let rule = Color(light: "#DEDEE9", dark: "#38355A")
    /// Links, switches and selection on the panel.
    static let key = Color(light: "#3A35A0", dark: "#ABA6FF")

    init(light: String, dark: String) {
        func ns(_ hex: String) -> NSColor { let c = RGB(hex: hex)!; return NSColor(srgbRed: c.r, green: c.g, blue: c.b, alpha: 1) }
        let a = ns(light), b = ns(dark)
        self.init(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? b : a })
    }
}

extension RGB {
    /// The same line colour, light enough to follow across indigo.
    var onStage: RGB {
        let k = luminance < 0.05 ? 0.5 : luminance < 0.13 ? 0.3 : luminance < 0.2 ? 0.12 : 0
        return RGB(r + (1 - r) * k, g + (1 - g) * k, b + (1 - b) * k)
    }
}

extension Font {
    /// The Latin face printed on the signs, so headings and signs speak with one voice.
    static func sign(_ size: CGFloat, bold: Bool = true) -> Font { .custom(bold ? "KohinoorDevanagari-Semibold" : "KohinoorDevanagari-Medium", fixedSize: size) }
    static func kanji(_ size: CGFloat) -> Font { .custom("HiraginoSans-W7", fixedSize: size) }
}

// MARK: - Buttons

/// The yellow oval: only ever the one thing to do next.
struct OvalButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    @State private var hovering = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.sign(15)).foregroundStyle(Color.onOval)
            .padding(.horizontal, 22).frame(height: 40)
            .background(Color.oval.mix(with: .white, by: hovering && enabled ? 0.35 : 0).mix(with: .black, by: configuration.isPressed ? 0.12 : 0), in: .capsule)
            .overlay { Capsule().strokeBorder(Color.onOval.opacity(0.18), lineWidth: 1) }
            .opacity(enabled ? 1 : 0.4)
            .contentShape(Capsule())
            .onHover { hovering = $0 }
    }
}

/// Everything else on the panel.
struct PlateButtonStyle: ButtonStyle {
    var fills = false
    @Environment(\.isEnabled) private var enabled
    @State private var hovering = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.medium)
            .padding(.horizontal, 14).frame(height: 34).frame(maxWidth: fills ? .infinity : nil)
            .background(Color.well.mix(with: .key, by: configuration.isPressed ? 0.2 : hovering && enabled ? 0.1 : 0), in: .rect(cornerRadius: 8))
            .opacity(enabled ? 1 : 0.4)
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
    }
}

/// On indigo.
struct StageButtonStyle: ButtonStyle {
    var selected = false
    /// Over the map, where a see-through button would get lost among the lines.
    var solid = false
    @Environment(\.isEnabled) private var enabled
    @State private var hovering = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.medium).foregroundStyle(selected ? Color.onOval : .white)
            .padding(.horizontal, 12).frame(height: 30)
            .background(selected ? AnyShapeStyle(Color.oval) : AnyShapeStyle(.white.opacity(configuration.isPressed ? 0.3 : hovering && enabled ? 0.22 : 0.13)), in: .rect(cornerRadius: 8))
            .background(solid ? Color.stage : .clear, in: .rect(cornerRadius: 8))
            .opacity(enabled ? 1 : 0.4)
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
    }
}

/// Two to four choices, one of them on.
struct Tabs<Value: Hashable>: View {
    var label: String
    @Binding var selection: Value
    var items: [(Value, String)]
    var onStage = false
    @Namespace private var space

    var body: some View {
        HStack(spacing: 2) {
            ForEach(items, id: \.0) { value, title in
                let on = selection == value
                Button { withAnimation(.snappy(duration: 0.2)) { selection = value } } label: {
                    Text(title).fontWeight(on ? .semibold : .medium).lineLimit(1)
                        .foregroundStyle(on ? AnyShapeStyle(onStage ? Color.onOval : .white) : AnyShapeStyle(onStage ? .white : .primary))
                        .padding(.horizontal, 10)
                        .frame(maxWidth: onStage ? nil : .infinity).frame(height: 28)
                        .background { if on { RoundedRectangle(cornerRadius: 6).fill(onStage ? Color.oval : .stage).matchedGeometryEffect(id: "on", in: space) } }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(3)
        .background(onStage ? AnyShapeStyle(.white.opacity(0.13)) : AnyShapeStyle(Color.well), in: .rect(cornerRadius: 9))
        .accessibilityElement(children: .contain).accessibilityLabel(label)
    }
}

// MARK: - The panel

/// The white card on the right: what to do, the controls, and the way on.
struct StepPanel<Content: View, Footer: View>: View {
    static var width: CGFloat { 396 }
    var title: String
    var intro: String
    @ViewBuilder var content: Content
    @ViewBuilder var footer: Footer

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.sign(25)).accessibilityAddTraits(.isHeader)
                Text(intro).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 24).padding(.top, 24).padding(.bottom, 16)
            content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            Divider().overlay(Color.rule)
            HStack(spacing: 10) { footer }.padding(.horizontal, 24).frame(height: 68)
        }
        .frame(width: Self.width)
        .background(Color.panel)
        .tint(.key)
    }
}

/// Scrolling controls in groups.
struct PanelScroll<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        ScrollView { VStack(alignment: .leading, spacing: 26) { content }.padding(.horizontal, 24).padding(.top, 6).padding(.bottom, 28) }
    }
}

struct PanelGroup<Content: View>: View {
    var title: String
    var note: String? = nil
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.sign(15)).accessibilityAddTraits(.isHeader)
            content
            if let note { Text(note).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Label on the left, control on the right.
struct PanelRow<Content: View>: View {
    var label: String
    @ViewBuilder var content: Content
    var body: some View {
        HStack(spacing: 10) { Text(label); Spacer(minLength: 8); content }.frame(minHeight: 28)
    }
}

/// A text field with its label above it.
struct PanelField: View {
    var label: String
    @Binding var text: String
    var prompt = ""
    var large = false
    var field: InspectorField?
    var focus: FocusState<InspectorField?>.Binding
    @FocusState private var own: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.callout).foregroundStyle(.secondary)
            TextField(label, text: $text, prompt: Text(prompt))
                .labelsHidden().textFieldStyle(.plain)
                .font(large ? .system(size: 20, weight: .semibold) : .body)
                .modifier(OptionalFocus(field: field, focus: focus))
                .focused($own)
                .padding(.horizontal, 10).frame(height: large ? 42 : 32)
                .well(focused: own)
        }
        .id(field.map(AnyHashable.init) ?? AnyHashable(label))
    }
}

extension View {
    /// The box around anything that can be typed in.
    func well(focused: Bool) -> some View {
        background(Color.well, in: .rect(cornerRadius: 7))
            .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(focused ? Color.key : .rule, lineWidth: focused ? 2 : 1) }
    }
}

struct OptionalFocus: ViewModifier {
    var field: InspectorField?
    var focus: FocusState<InspectorField?>.Binding
    func body(content: Content) -> some View {
        if let field { content.focused(focus, equals: field) } else { content }
    }
}
