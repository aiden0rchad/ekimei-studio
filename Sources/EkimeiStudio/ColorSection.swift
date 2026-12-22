import SignKit
import SwiftUI

// MARK: - 4. Colours

struct ColorSection: View {
    @Bindable var model: AppModel
    @State private var naming = false
    @State private var adding = false
    @State private var custom = RGB(0.88, 0.33, 0.6)

    static let ready: [(name: String, color: RGB)] = [
        ("Pink", "#E0559A"), ("Red", "#D7262B"), ("Orange", "#E8641B"), ("Yellow", "#F5C518"), ("Lime", "#8CBF26"),
        ("Green", "#1E8A4C"), ("Teal", "#0E8C8C"), ("Blue", "#1F6FD0"), ("Purple", "#7A4BB5"), ("Black", "#1A1A1A"),
    ].map { ($0.0, RGB(hex: $0.1)!) }

    var body: some View {
        let design = model.doc.design, base = model.doc.colorBase
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Text("Main colour")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 28), spacing: 6)], alignment: .leading, spacing: 8) {
                    Swatch(color: base.palette.band, name: "Original", selected: design.palette.band == base.palette.band, original: true) { model.setMainColor(base.palette.band) }
                    ForEach(model.lineColors, id: \.name) { c in swatch(c.color, c.name) }
                    ForEach(Self.ready, id: \.name) { c in swatch(c.color, c.name) }
                    ForEach(model.library.presets.colors, id: \.self) { c in
                        swatch(c, "Saved colour \(c.hex)").contextMenu {
                            Button("Remove saved colour") { model.library.presets.colors.removeAll { $0 == c } }
                        }
                    }
                    Button { custom = design.palette.band; adding = true } label: {
                        Circle().strokeBorder(.secondary, lineWidth: 1).frame(width: 24, height: 24)
                            .overlay { Image(systemName: "plus").font(.callout).foregroundStyle(.secondary) }
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain).help("Any colour").accessibilityLabel("Any colour")
                    .popover(isPresented: $adding) { picker }
                }
            }
            DisclosureGroup("Individual colours", isExpanded: $model.showsColorParts) {
                ForEach(ColorPart.allCases) { part in
                    if let c = design.color(part) { row(part, c) }
                }
            }
            ForEach(warnings, id: \.self) { Label($0, systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.secondary) }
            Button("Reset to original colours") { model.resetColors() }.buttonStyle(.link).disabled(!model.doc.colorsChanged)
            HStack {
                Button("Save colours as theme…") { naming = true }.buttonStyle(.link)
                Spacer()
                if !model.library.presets.themes.isEmpty {
                    Menu("Themes") {
                        ForEach(model.library.presets.themes) { t in Button(t.name) { model.applyTheme(t) } }
                        Divider()
                        Menu("Delete theme") {
                            ForEach(model.library.presets.themes) { t in Button(t.name, role: .destructive) { model.library.presets.themes.removeAll { $0.id == t.id } } }
                        }
                    }
                    .fixedSize()
                }
            }
        } header: { Text("Colours") } footer: {
            Text("Railway colours are close matches, not official values. Print a test piece and adjust.").font(.caption).foregroundStyle(.secondary)
        }
        .namePrompt("Save colours as theme", isPresented: $naming, suggestion: "\(model.doc.displayName) colours") { model.saveTheme($0) }
    }

    private func swatch(_ color: RGB, _ name: String) -> some View {
        Swatch(color: color, name: name, selected: model.doc.design.palette.band == color && model.doc.colorBase.palette.band != color, original: false) { model.setMainColor(color) }
    }

    private var picker: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                ColorPicker("Colour", selection: Binding { Color(custom) } set: { custom = RGB($0); model.setMainColor(custom) }, supportsOpacity: false)
                HexField(label: "Colour", color: custom) { custom = $0; model.setMainColor($0) }
            }
            Button("Keep in saved colours") {
                model.setMainColor(custom)
                if !model.library.presets.colors.contains(custom) { model.library.presets.colors.append(custom) }
                adding = false
            }
        }
        .padding(16)
    }

    private func row(_ part: ColorPart, _ color: RGB) -> some View {
        HStack(spacing: 5) {
            Text(part.label).lineLimit(1)
            Spacer(minLength: 0)
            if model.doc.isChanged(part) {
                Button { model.resetColor(part) } label: {
                    HStack(spacing: 3) {
                        Circle().fill(Color.accentColor).frame(width: 6, height: 6)
                        Image(systemName: "arrow.uturn.backward").font(.caption)
                    }
                }
                .buttonStyle(.borderless)
                .help("Changed. Click to go back to the original").accessibilityLabel("Reset \(part.label.lowercased())")
            }
            HexField(label: part.label, color: color) { model.setColor(part, $0) }
            ColorPicker(part.label, selection: Binding { Color(color) } set: { model.setColor(part, RGB($0)) }, supportsOpacity: false).labelsHidden()
        }
    }

    private var warnings: [String] {
        let p = model.doc.design.palette
        var w: [String] = []
        if p.bandText.contrast(with: p.band) < 3 { w.append("Text on the band may be hard to read in these colours.") }
        if p.text.contrast(with: p.background) < 3 { w.append("Text on the background may be hard to read in these colours.") }
        return w
    }
}

private struct Swatch: View {
    var color: RGB
    var name: String
    var selected: Bool
    var original: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Circle().fill(Color(color)).frame(width: 24, height: 24)
                .overlay { Circle().strokeBorder(.primary.opacity(0.15), lineWidth: 0.5) }
                .overlay {
                    if selected { Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(Color(color.printableInk)) }
                    else if original { Image(systemName: "tram.fill").font(.caption).foregroundStyle(Color(color.printableInk)) }
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(original ? "Original railway colour" : name)
        .accessibilityLabel(name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
