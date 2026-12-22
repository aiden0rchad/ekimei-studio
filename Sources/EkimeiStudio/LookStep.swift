import SignKit
import StationKit
import SwiftUI
import UniformTypeIdentifiers

struct LookPanel: View {
    @Bindable var model: AppModel

    var body: some View {
        StepPanel(title: "Choose a look", intro: "Your sign, dressed as any railway, in any colour.") {
            VStack(spacing: 12) {
                Tabs(label: "Part of the look", selection: $model.lookTab, items: [(.style, "Style"), (.colour, "Colour"), (.type, "Mark and type")]).padding(.horizontal, 24)
                switch model.lookTab {
                case .style: StyleTab(model: model)
                case .colour: PanelScroll { ColorControls(model: model) }
                case .type: TypeTab(model: model)
                }
            }
        } footer: { StepFooter(model: model) }
    }
}

// MARK: - Style

private struct StyleTab: View {
    @Bindable var model: AppModel

    var body: some View {
        let options = model.lookOptions
        ScrollViewReader { scroll in
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible())], spacing: 16) {
                    ForEach(options) { option in
                        SignTile(design: model.preview(option), title: option.name, selected: model.wears(option)) { model.wear(option) }
                    }
                }
                .padding(.horizontal, 24).padding(.vertical, 8)
            }
            .onAppear { if let i = options.firstIndex(where: model.wears), i > 5 { scroll.scrollTo(options[i].id, anchor: .center) } }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack {
                Text("Looking for another railway?").foregroundStyle(.secondary)
                Spacer()
                LookMenu(model: model)
            }
            .padding(.horizontal, 24).frame(height: 50)
            .background(Color.panel).overlay(alignment: .top) { Divider().overlay(Color.rule) }
        }
    }
}

/// Its own view, so 160 railways aren't gone through again each time the sign changes.
private struct LookMenu: View {
    var model: AppModel

    var body: some View { Menu("All railways") { items }.fixedSize() }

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

// MARK: - Mark and type

private struct TypeTab: View {
    @Bindable var model: AppModel
    @FocusState private var focus: InspectorField?
    @State private var importing = false
    @State private var naming = false

    private enum MarkPick: Hashable { case automatic, jr, text, image, none }

    var body: some View {
        let design = model.doc.design, custom = model.doc.isCustom
        PanelScroll {
            PanelGroup(title: "Operator mark", note: model.fields.contains(.mark) ? "You can also drop a picture onto the sign." : "This style doesn’t print an operator mark.") {
                PanelRow(label: "Mark") {
                    Picker("Mark", selection: Binding { markPick } set: { pickMark($0) }) {
                        Text("As in the style").tag(MarkPick.automatic)
                        Text("JR").tag(MarkPick.jr)
                        Text("Text").tag(MarkPick.text)
                        Text(markPick == .image ? "Picture" : "Picture…").tag(MarkPick.image)
                        Text("None").tag(MarkPick.none)
                    }
                    .labelsHidden().fixedSize()
                }
                if case let .text(t) = design.mark {
                    PanelField(label: "Mark text", text: Binding { t } set: { model.setMark(.text($0)) }, field: .markText, focus: $focus)
                }
                if case .image = design.mark { Button("Replace picture…") { importing = true }.buttonStyle(PlateButtonStyle()) }
            }
            PanelGroup(title: "Largest text") {
                Tabs(label: "Largest text", selection: Binding { design.lead } set: { v in model.edit("Largest text") { $0.design.lead = v } },
                     items: [(.kanji, "Name"), (.kana, custom ? "Second script" : "Reading"), (.romaji, custom ? "Latin text" : "Romaji")])
            }
            FontGroup(model: model)
            PanelGroup(title: "Keep this look", note: "Saved looks are at the top of All railways.") {
                Button("Save look…") { naming = true }.buttonStyle(PlateButtonStyle())
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.png, .jpeg, .pdf, .svg]) { result in
            if case let .success(url) = result { model.setMarkImage(url) }
        }
        .namePrompt("Save look", isPresented: $naming, suggestion: "\(model.doc.displayName) look") { name in model.saveLook(name) }
        .onChange(of: model.focusRequest, initial: true) { _, field in
            guard field == .markText else { return }
            Task { try? await Task.sleep(for: .milliseconds(120)); focus = .markText; model.focusRequest = nil }
        }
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
}

private struct FontGroup: View {
    @Bindable var model: AppModel
    @State private var families = FontList.shared

    var body: some View {
        let fonts = model.doc.design.fonts
        PanelGroup(title: "Fonts") {
            PanelRow(label: "Japanese") {
                FontPicker(label: "Japanese", value: fonts.japanese, list: families?.japanese ?? []) { var f = model.doc.design.fonts; f.japanese = $0; model.setFonts(f) }.equatable()
            }
            PanelRow(label: "Latin") {
                FontPicker(label: "Latin", value: fonts.latin, list: families?.all ?? []) { var f = model.doc.design.fonts; f.latin = $0; model.setFonts(f) }.equatable()
            }
            if fonts != SignFonts() { Button("Use the standard fonts") { model.setFonts(SignFonts()) }.buttonStyle(PlateButtonStyle()) }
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
        .labelsHidden().frame(maxWidth: 220)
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
