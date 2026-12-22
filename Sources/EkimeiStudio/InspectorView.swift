import SignKit
import StationKit
import SwiftUI
import UniformTypeIdentifiers

struct InspectorView: View {
    @Bindable var model: AppModel
    @FocusState private var focus: InspectorField?

    var body: some View {
        ScrollViewReader { scroll in
            Form {
                StationSection(model: model, focus: $focus)
                DirectionsSection(model: model, focus: $focus)
                StyleSection(model: model, focus: $focus)
                ColorSection(model: model).id("colours")
                FontSection(model: model)
                SizeSection(model: model)
            }
            .formStyle(.grouped)
            .onChange(of: model.focusRequest, initial: true) { _, field in
                guard let field else { return }
                Task {
                    // Fields for a new sign appear a moment after the request.
                    try? await Task.sleep(for: .milliseconds(80))
                    withAnimation { scroll.scrollTo(field, anchor: .center) }
                    focus = field
                    model.focusRequest = nil
                }
            }
        }
    }
}

// MARK: - 1. Station

private struct StationSection: View {
    @Bindable var model: AppModel
    var focus: FocusState<InspectorField?>.Binding

    var body: some View {
        let custom = model.doc.isCustom, fields = model.fields, design = model.doc.design
        Section(custom ? "Sign" : "Station") {
            field("Name", \.name.kanji, "name", .name)
            field(custom ? "Second script" : "Reading", \.name.kana, "reading", .kana, prompt: custom ? "Optional" : "")
            field(custom ? "Latin text" : "Romaji", \.name.romaji, "romaji", .romaji, prompt: custom ? "Optional" : "")
            if !custom {
                Toggle("Long vowel marks (Tōkyō)", isOn: Binding { model.doc.longVowels } set: { model.setLongVowels($0) })
            }
            if fields.contains(.lineName) || custom {
                field("Line name", \.lineName.kanji, "line name", .lineName, prompt: "Optional")
                field("Latin line name", \.lineName.romaji, "line name", nil, prompt: "Optional")
            }
            if fields.contains(.locality) { field("Locality", \.locality, "locality", .locality, prompt: "Optional") }
            if fields.contains(.number) {
                Toggle("Station number", isOn: Binding { design.showsNumber && design.number != nil } set: { on in
                    model.edit("Station number") { d in
                        d.design.showsNumber = on
                        if on, d.design.number == nil {
                            d.design.number = StationNumber(symbol: "A", number: "01", shape: d.design.template.defaultDesign.number?.shape ?? .ring, color: d.design.palette.band)
                        }
                    }
                })
                if design.showsNumber, let number = design.number {
                    LabeledContent("Number") {
                        HStack(spacing: 6) {
                            numberField("Letters", number.symbol, 46, .symbol) { $0.symbol = $1 }
                            numberField("Number", number.number, 46, .number) { $0.number = $1 }
                            numberField("Code", number.code, 54, nil) { $0.code = $1 }
                        }
                    }
                    .id(InspectorField.number)
                    Picker("Badge", selection: Binding { number.shape } set: { shape in
                        model.edit("Badge shape") { d in d.design.mapNumbers { $0.shape = shape } }
                    }) {
                        ForEach(BadgeShape.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                }
            }
        }
    }

    private func field(_ label: String, _ path: WritableKeyPath<SignDesign, String>, _ name: String, _ id: InspectorField?, prompt: String = "") -> some View {
        InspectorTextField(label: label, text: model.text(path, name), prompt: prompt, field: id, focus: focus)
    }

    private func numberField(_ label: String, _ value: String, _ width: CGFloat, _ id: InspectorField?, _ set: @escaping (inout StationNumber, String) -> Void) -> some View {
        TextField(label, text: Binding { value } set: { v in
            model.edit("Edit number", key: "number\(label)") { d in if d.design.number != nil { set(&d.design.number!, v) } }
        }, prompt: Text(label == "Code" ? "Code" : ""))
        .labelsHidden().textFieldStyle(.roundedBorder).monospacedDigit().multilineTextAlignment(.center).frame(width: width)
        .modifier(OptionalFocus(field: id, focus: focus))
        .help(label == "Code" ? "Three-letter station code, such as SJK" : label)
    }
}

struct OptionalFocus: ViewModifier {
    var field: InspectorField?
    var focus: FocusState<InspectorField?>.Binding
    func body(content: Content) -> some View {
        if let field { content.focused(focus, equals: field) } else { content }
    }
}

struct InspectorTextField: View {
    var label: String
    @Binding var text: String
    var prompt = ""
    var field: InspectorField?
    var focus: FocusState<InspectorField?>.Binding
    var body: some View {
        TextField(label, text: $text, prompt: Text(prompt))
            .modifier(OptionalFocus(field: field, focus: focus))
            .id(field.map(AnyHashable.init) ?? AnyHashable(label))
    }
}

extension BadgeShape {
    var label: String {
        switch self {
        case .ring: "Ring"
        case .square: "Outlined square"
        case .filledSquare: "Solid square"
        case .header: "Two-tone square"
        case .filledCircle: "Solid circle"
        case .rect: "Rectangle"
        case .split: "Split box"
        }
    }
}

// MARK: - 2. Directions

private struct DirectionsSection: View {
    @Bindable var model: AppModel
    var focus: FocusState<InspectorField?>.Binding

    var body: some View {
        ForEach(SignSide.allCases) { side in
            Section {
                NeighborEditor(model: model, side: side, index: 0, focus: focus)
                if model.doc.design[side].count > 1 { NeighborEditor(model: model, side: side, index: 1, focus: focus) }
                if model.doc.design[side].count == 1, model.doc.isCustom || spare(side) != nil {
                    Button("Add a second destination") { model.setNeighbor(side, 1, spare(side).map { .station($0) } ?? .custom) }
                        .buttonStyle(.link)
                }
            } header: { Text(side == .left ? "To the left" : "To the right") }
        }
        Section {
            Button("Swap directions", systemImage: "arrow.left.arrow.right") { model.swapDirections() }
            Picker("Arrows", selection: Binding { model.doc.design.arrows } set: { v in model.edit("Arrows") { $0.design.arrows = v } }) {
                Text("Both ways").tag(Arrows.both)
                Text("Left only").tag(Arrows.left)
                Text("Right only").tag(Arrows.right)
                Text("None").tag(Arrows.none)
            }
        } footer: { Text("Signs on the opposite platform are mirrored left to right.").font(.caption).foregroundStyle(.secondary) }
    }

    /// A branch that isn't on the sign yet.
    private func spare(_ side: SignSide) -> Int? {
        let used = Set((model.doc.leftIDs + model.doc.rightIDs).compactMap { $0 })
        return model.choices.first { $0.title == "This line" }?.items.first { !used.contains($0.id) }?.id
    }
}

private struct NeighborEditor: View {
    @Bindable var model: AppModel
    var side: SignSide
    var index: Int
    var focus: FocusState<InspectorField?>.Binding

    private enum Pick: Hashable { case station(Int), custom, end }

    private var neighbor: Neighbor? {
        let list = model.doc.design[side]
        return list.indices.contains(index) ? list[index] : nil
    }
    private var pick: Pick {
        guard neighbor != nil else { return .end }
        let ids = model.doc.ids(side)
        if ids.indices.contains(index), let id = ids[index] { return .station(id) }
        return .custom
    }

    var body: some View {
        Picker(index == 0 ? "Goes to" : "And to", selection: Binding { pick } set: { p in
            switch p {
            case let .station(id): model.setNeighbor(side, index, .station(id))
            case .custom: model.setNeighbor(side, index, .custom)
            case .end: model.setNeighbor(side, index, .end)
            }
        }) {
            ForEach(model.choices, id: \.title) { group in
                Section(group.title) {
                    ForEach(group.items) { c in
                        Text(group.title == "This line" ? c.label : "\(c.label) – \(c.detail)").tag(Pick.station(c.id))
                    }
                }
            }
            if case let .station(id) = pick, !model.choices.contains(where: { $0.items.contains { $0.id == id } }) {
                Text(model.catalog.stationBy(id: id)?.name.romaji ?? "Station").tag(pick)
            }
            Divider()
            Text(index == 0 ? "End of line" : "Nothing").tag(Pick.end)
            Text(pick == .custom ? "Custom" : "Custom…").tag(Pick.custom)
        }
        if neighbor != nil {
            InspectorTextField(label: "Name", text: text(\.kanji, "kanji"), field: .neighbor(side, index), focus: focus)
            InspectorTextField(label: model.doc.isCustom ? "Second script" : "Reading", text: text(\.kana, "kana"), prompt: model.doc.isCustom ? "Optional" : "", field: nil, focus: focus)
            InspectorTextField(label: model.doc.isCustom ? "Latin text" : "Romaji", text: text(\.romaji, "romaji"), prompt: model.doc.isCustom ? "Optional" : "", field: nil, focus: focus)
            if model.doc.design.showsNumber, model.doc.design.number != nil, model.fields.contains(.number) {
                LabeledContent("Number") {
                    HStack(spacing: 6) { numberField("Letters", \.symbol); numberField("Number", \.number) }
                }
            }
        }
    }

    private func text(_ path: WritableKeyPath<NameText, String>, _ key: String) -> Binding<String> {
        Binding { neighbor?.name[keyPath: path] ?? "" } set: { v in
            model.edit("Edit direction", key: "\(side)\(index)\(key)") { d in
                if d.design[side].indices.contains(index) { d.design[side][index].name[keyPath: path] = v }
            }
        }
    }

    private func numberField(_ label: String, _ path: WritableKeyPath<StationNumber, String>) -> some View {
        TextField(label, text: Binding { neighbor?.number?[keyPath: path] ?? "" } set: { v in
            model.edit("Edit number", key: "\(side)\(index)\(label)") { d in
                guard d.design[side].indices.contains(index), let own = d.design.number else { return }
                var n = d.design[side][index].number ?? StationNumber(symbol: "", number: "", shape: own.shape, color: own.color)
                n[keyPath: path] = v
                d.design[side][index].number = n.symbol.isEmpty && n.number.isEmpty ? nil : n
            }
        })
        .labelsHidden().textFieldStyle(.roundedBorder).monospacedDigit().multilineTextAlignment(.center).frame(width: 46)
        .help(label)
    }
}

// MARK: - 3. Style

private struct StyleSection: View {
    @Bindable var model: AppModel
    var focus: FocusState<InspectorField?>.Binding
    @State private var importing = false
    @State private var naming = false
    @State private var icons: [TemplateID: NSImage] = [:]

    private enum MarkPick: Hashable { case automatic, jr, text, image, none }

    var body: some View {
        let design = model.doc.design
        Section("Style") {
            LabeledContent("Railway look") {
                LookMenu(model: model)
            }
            Picker("Layout", selection: Binding { design.template } set: { model.setTemplate($0) }) {
                ForEach(TemplateID.allCases) { t in
                    Label { Text(t.displayName) } icon: { if let i = icons[t] { Image(nsImage: i) } }.tag(t)
                }
            }
            Picker("Largest text", selection: Binding { design.lead } set: { v in model.edit("Largest text") { $0.design.lead = v } }) {
                Text("Name").tag(LeadScript.kanji)
                Text(model.doc.isCustom ? "Second script" : "Reading").tag(LeadScript.kana)
                Text(model.doc.isCustom ? "Latin text" : "Romaji").tag(LeadScript.romaji)
            }
            Picker("Operator mark", selection: Binding { markPick } set: { pickMark($0) }) {
                Text("Automatic").tag(MarkPick.automatic)
                Text("JR").tag(MarkPick.jr)
                Text("Text").tag(MarkPick.text)
                Text(markPick == .image ? "Image" : "Image…").tag(MarkPick.image)
                Text("None").tag(MarkPick.none)
            }
            .id(InspectorField.markText)
            if case let .text(t) = design.mark {
                TextField("Mark text", text: Binding { t } set: { model.setMark(.text($0)) }).focused(focus, equals: .markText)
            }
            if case .image = design.mark {
                LabeledContent("Image") { Button("Replace…") { importing = true } }
            }
            if !model.fields.contains(.mark) {
                Text("This layout doesn't print an operator mark.").font(.caption).foregroundStyle(.secondary)
            }
            Button("Save look as preset…") { naming = true }.buttonStyle(.link)
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.png, .jpeg, .pdf, .svg]) { result in
            if case let .success(url) = result { model.setMarkImage(url) }
        }
        .namePrompt("Save look as preset", isPresented: $naming, suggestion: "\(model.doc.displayName) look") { name in model.saveLook(name) }
        .task { await loadIcons() }
    }

    private var markPick: MarkPick {
        let mark = model.doc.design.mark
        if mark == model.doc.colorBase.mark { return .automatic }
        switch mark {
        case .jr: return .jr
        case .text: return .text
        case .image: return .image
        case .none: return .none
        }
    }
    private func pickMark(_ pick: MarkPick) {
        switch pick {
        case .automatic: model.setMark(model.doc.colorBase.mark)
        case .jr: model.setMark(.jr)
        case .text:
            if case .text = model.doc.design.mark {} else { model.setMark(.text(model.railway?.shortEn ?? "RAILWAY")) }
            model.focusRequest = .markText
        case .image: importing = true
        case .none: model.setMark(.none)
        }
    }

    private func loadIcons() async {
        for t in TemplateID.allCases where icons[t] == nil {
            guard let image = await RenderCache.shared.makeImage(t.defaultDesign, pixels: 96) else { continue }
            icons[t] = NSImage(cgImage: image, size: CGSize(width: 36, height: 24))
        }
    }
}

/// Its own view, so 160 railways aren't gone through again each time the sign changes.
private struct LookMenu: View {
    var model: AppModel

    var body: some View { Menu("Choose") { items }.fixedSize() }

    @ViewBuilder private var items: some View {
        if !model.library.presets.looks.isEmpty {
            Section("Saved") {
                ForEach(model.library.presets.looks) { p in Button(p.name) { model.applyLook(p.look) } }
            }
            Menu("Delete saved look") {
                ForEach(model.library.presets.looks) { p in Button(p.name, role: .destructive) { model.library.presets.looks.removeAll { $0.id == p.id } } }
            }
            Divider()
        }
        ForEach(model.outline.looks) { group in
            Menu(group.id) {
                ForEach(group.looks) { r in
                    if r.looks.count == 1 { Button(r.name) { model.applyLook(r.looks[0]) } } else {
                        Menu(r.name) { ForEach(r.looks, id: \.self) { look in Button(look.name) { model.applyLook(look) } } }
                    }
                }
            }
        }
    }
}

// MARK: - 5. Fonts

private struct FontSection: View {
    @Bindable var model: AppModel
    @State private var families = FontList.shared

    var body: some View {
        let fonts = model.doc.design.fonts
        Section("Fonts") {
            FontPicker(label: "Japanese", value: fonts.japanese, list: families?.japanese ?? []) { var f = model.doc.design.fonts; f.japanese = $0; model.setFonts(f) }.equatable()
            FontPicker(label: "Latin", value: fonts.latin, list: families?.all ?? []) { var f = model.doc.design.fonts; f.latin = $0; model.setFonts(f) }.equatable()
            if fonts != SignFonts() { Button("Use the standard fonts") { model.setFonts(SignFonts()) }.buttonStyle(.link) }
        }
        .task {
            if families == nil {
                families = await Task.detached(priority: .utility) { FontList.load() }.value
                FontList.shared = families
            }
        }
    }
}

/// Compared by value: rebuilding hundreds of menu items on every edit is slow.
private struct FontPicker: View, @MainActor Equatable {
    var label: String
    var value: String
    var list: [String]
    var set: (String) -> Void

    static func == (a: Self, b: Self) -> Bool { a.label == b.label && a.value == b.value && a.list.count == b.list.count }

    var body: some View {
        Picker(label, selection: Binding { value } set: { set($0) }) {
            if !list.contains(value) { Text(value).tag(value) }
            ForEach(list, id: \.self) { Text($0).tag($0) }
        }
    }
}

struct FontList: Sendable {
    var all: [String]
    var japanese: [String]
    @MainActor static var shared: FontList?

    static func load() -> FontList {
        let all = (CTFontManagerCopyAvailableFontFamilyNames() as? [String] ?? []).filter { !$0.hasPrefix(".") }.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        let japanese = all.filter { family in
            let font = CTFontCreateWithFontDescriptor(CTFontDescriptorCreateWithAttributes([kCTFontFamilyNameAttribute: family] as CFDictionary), 12, nil)
            var glyphs = [CGGlyph](repeating: 0, count: 3)
            return CTFontGetGlyphsForCharacters(font, Array("駅ふフ".utf16), &glyphs, 3)
        }
        return FontList(all: all, japanese: japanese)
    }
}
