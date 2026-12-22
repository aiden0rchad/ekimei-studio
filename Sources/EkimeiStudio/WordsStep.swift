import SignKit
import StationKit
import SwiftUI

struct WordsPanel: View {
    @Bindable var model: AppModel
    @FocusState private var focus: InspectorField?

    var body: some View {
        let custom = model.doc.isCustom
        StepPanel(title: custom ? "What should it say?" : "Check the words",
                  intro: custom ? "Only the name is needed. Leave anything else empty." : "Filled in from the station. Change anything, or go straight on.") {
            ScrollViewReader { scroll in
                PanelScroll {
                    NameGroup(model: model, focus: $focus)
                    DirectionsGroup(model: model, focus: $focus)
                    NumberGroup(model: model, focus: $focus)
                    SmallPrintGroup(model: model, focus: $focus)
                }
                .onChange(of: model.focusRequest, initial: true) { _, field in
                    guard let field, field != .markText else { return }
                    Task {
                        // Fields for a new sign appear a moment after the request.
                        try? await Task.sleep(for: .milliseconds(120))
                        withAnimation { scroll.scrollTo(field, anchor: .center) }
                        focus = field
                        model.focusRequest = nil
                    }
                }
            }
        } footer: { StepFooter(model: model) }
    }
}

private struct NameGroup: View {
    @Bindable var model: AppModel
    var focus: FocusState<InspectorField?>.Binding

    var body: some View {
        let custom = model.doc.isCustom
        PanelGroup(title: custom ? "The name" : "This station") {
            PanelField(label: "Name", text: model.text(\.name.kanji, "name"), large: true, field: .name, focus: focus)
            HStack(alignment: .top, spacing: 12) {
                PanelField(label: custom ? "Second script" : "Reading", text: model.text(\.name.kana, "reading"), prompt: custom ? "Optional" : "", field: .kana, focus: focus)
                PanelField(label: custom ? "Latin text" : "Romaji", text: model.text(\.name.romaji, "romaji"), prompt: custom ? "Optional" : "", field: .romaji, focus: focus)
            }
            if !custom {
                PanelRow(label: "Long vowel marks, as in Tōkyō") {
                    Toggle("Long vowel marks", isOn: Binding { model.doc.longVowels } set: { model.setLongVowels($0) }).labelsHidden().toggleStyle(.switch).controlSize(.small)
                }
            }
        }
    }
}

// MARK: - Directions, laid out as on the sign

private struct DirectionsGroup: View {
    @Bindable var model: AppModel
    var focus: FocusState<InspectorField?>.Binding

    var body: some View {
        PanelGroup(title: "Next stations", note: "On the opposite platform, left and right are the other way round.") {
            HStack(alignment: .top, spacing: 12) {
                ForEach(SignSide.allCases) { side in column(side) }
            }
            HStack {
                Button { model.swapDirections() } label: { Label("Swap sides", systemImage: "arrow.left.arrow.right") }.buttonStyle(PlateButtonStyle())
                Spacer()
                Picker("Arrows", selection: Binding { model.doc.design.arrows } set: { v in model.edit("Arrows") { $0.design.arrows = v } }) {
                    Text("Arrows both ways").tag(Arrows.both)
                    Text("Left arrow only").tag(Arrows.left)
                    Text("Right arrow only").tag(Arrows.right)
                    Text("No arrows").tag(Arrows.none)
                }
                .labelsHidden().fixedSize()
            }
        }
    }

    private func column(_ side: SignSide) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                if side == .left { Image(systemName: "arrow.left") }
                Text(side.label)
                if side == .right { Image(systemName: "arrow.right") }
            }
            .fontWeight(.semibold).foregroundStyle(Color.key)
            NeighborEditor(model: model, side: side, index: 0, focus: focus)
            if model.doc.design[side].count > 1 {
                Divider().overlay(Color.rule)
                NeighborEditor(model: model, side: side, index: 1, focus: focus)
            }
            if model.doc.design[side].count == 1, model.doc.isCustom || spare != nil {
                Button("Add a second one") { model.setNeighbor(side, 1, spare.map { .station($0) } ?? .custom) }.buttonStyle(.plain).foregroundStyle(Color.key)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// A branch that isn't on the sign yet.
    private var spare: Int? {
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
        let custom = model.doc.isCustom
        Picker("\(side.label) goes to", selection: Binding { pick } set: { p in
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
            Text("Own words").tag(Pick.custom)
        }
        .labelsHidden()
        if let neighbor {
            PanelField(label: "Name", text: text(\.kanji, "kanji"), field: .neighbor(side, index), focus: focus)
            if !custom || index == 0 || !neighbor.name.kana.isEmpty {
                PanelField(label: custom ? "Second script" : "Reading", text: text(\.kana, "kana"), prompt: custom ? "Optional" : "", field: nil, focus: focus)
                PanelField(label: custom ? "Latin text" : "Romaji", text: text(\.romaji, "romaji"), prompt: custom ? "Optional" : "", field: nil, focus: focus)
            }
            if model.doc.design.showsNumber, model.doc.design.number != nil, model.fields.contains(.number) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Number").font(.callout).foregroundStyle(.secondary)
                    HStack(spacing: 6) { numberField("Letters", \.symbol); numberField("Number", \.number) }
                }
            }
        } else {
            Text("Nothing is printed on this side.").font(.callout).foregroundStyle(.secondary)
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
        CodeField(label: label, text: Binding { neighbor?.number?[keyPath: path] ?? "" } set: { v in
            model.edit("Edit number", key: "\(side)\(index)\(label)") { d in
                guard d.design[side].indices.contains(index), let own = d.design.number else { return }
                var n = d.design[side][index].number ?? StationNumber(symbol: "", number: "", shape: own.shape, color: own.color)
                n[keyPath: path] = v
                d.design[side][index].number = n.symbol.isEmpty && n.number.isEmpty ? nil : n
            }
        }, focus: focus)
    }
}

/// A few letters or digits.
private struct CodeField: View {
    var label: String
    @Binding var text: String
    var field: InspectorField? = nil
    var focus: FocusState<InspectorField?>.Binding
    @FocusState private var own: Bool

    var body: some View {
        TextField(label, text: $text, prompt: Text(label))
            .labelsHidden().textFieldStyle(.plain).monospacedDigit().multilineTextAlignment(.center)
            .modifier(OptionalFocus(field: field, focus: focus)).focused($own)
            .padding(.horizontal, 6).frame(maxWidth: 92).frame(height: 32)
            .well(focused: own)
            .help(label)
    }
}

// MARK: - Number and small print

private struct NumberGroup: View {
    @Bindable var model: AppModel
    var focus: FocusState<InspectorField?>.Binding

    var body: some View {
        let design = model.doc.design
        if model.fields.contains(.number) {
            PanelGroup(title: "Station number") {
                PanelRow(label: "Show a number badge") { Toggle("Show a number badge", isOn: shown).labelsHidden().toggleStyle(.switch).controlSize(.small) }
                if design.showsNumber, let number = design.number {
                    HStack(spacing: 8) {
                        field("Letters", number.symbol, .symbol) { $0.symbol = $1 }
                        field("Number", number.number, .number) { $0.number = $1 }
                        field("Code", number.code, nil) { $0.code = $1 }.help("Three-letter station code, such as SJK")
                    }
                    PanelRow(label: "Badge shape") {
                        Picker("Badge shape", selection: Binding { number.shape } set: { shape in
                            model.edit("Badge shape") { d in d.design.mapNumbers { $0.shape = shape } }
                        }) { ForEach(BadgeShape.allCases, id: \.self) { Text($0.label).tag($0) } }
                        .labelsHidden().fixedSize()
                    }
                }
            }
            .id(InspectorField.number)
        }
    }

    private var shown: Binding<Bool> {
        Binding { model.doc.design.showsNumber && model.doc.design.number != nil } set: { on in
            model.edit("Station number") { d in
                d.design.showsNumber = on
                if on, d.design.number == nil {
                    d.design.number = StationNumber(symbol: "A", number: "01", shape: d.design.template.defaultDesign.number?.shape ?? .ring, color: d.design.palette.band)
                }
            }
        }
    }

    private func field(_ label: String, _ value: String, _ id: InspectorField?, _ set: @escaping (inout StationNumber, String) -> Void) -> some View {
        CodeField(label: label, text: Binding { value } set: { v in
            model.edit("Edit number", key: "number\(label)") { d in if d.design.number != nil { set(&d.design.number!, v) } }
        }, field: id, focus: focus)
    }
}

private struct SmallPrintGroup: View {
    @Bindable var model: AppModel
    var focus: FocusState<InspectorField?>.Binding

    var body: some View {
        let lineName = model.fields.contains(.lineName), locality = model.fields.contains(.locality)
        if lineName || locality {
            PanelGroup(title: "Small print") {
                if lineName {
                    HStack(alignment: .top, spacing: 12) {
                        PanelField(label: "Line name", text: model.text(\.lineName.kanji, "line name"), prompt: "Optional", field: .lineName, focus: focus)
                        PanelField(label: "In Latin letters", text: model.text(\.lineName.romaji, "line name"), prompt: "Optional", field: nil, focus: focus)
                    }
                }
                if locality { PanelField(label: "Town or district", text: model.text(\.locality, "locality"), prompt: "Optional", field: .locality, focus: focus) }
            }
        }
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
