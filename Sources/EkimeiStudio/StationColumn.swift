import SignKit
import StationKit
import SwiftUI

/// The middle column: whatever helps to pick the next sign.
struct ContentColumn: View {
    @Bindable var model: AppModel

    var body: some View {
        if !model.query.trimmingCharacters(in: .whitespaces).isEmpty {
            SearchColumn(model: model)
        } else {
            switch model.place {
            case .custom: LayoutColumn(model: model)
            case .mySigns: MySignsColumn(model: model)
            case .sheet: SheetColumn(model: model)
            case let .prefecture(id) where model.prefectureLine == nil: PrefectureColumn(model: model, prefecture: id)
            case .line, .prefecture:
                if let line = model.listedLine { LineColumn(model: model, line: line).id(line.id) }
            }
        }
    }
}

// MARK: - One line as a diagram

struct LineColumn: View {
    @Bindable var model: AppModel
    var line: Line
    @State private var stations: [Station] = []
    @FocusState private var focused: Bool

    var body: some View {
        ScrollViewReader { scroll in
            List(selection: Binding { model.station?.lineID == line.id ? model.doc.stationID : nil } set: { if let id = $0 { model.select(id: id) } }) {
                if line.isLoop { LoopCaption() }
                ForEach(Array(stations.enumerated()), id: \.element.id) { i, station in
                    StationRow(station: station, color: line.color, first: i == 0 && !line.isLoop, last: i == stations.count - 1 && !line.isLoop)
                        .tag(station.id)
                        .listRowInsets(EdgeInsets(top: 0, leading: 10, bottom: 0, trailing: 10))
                        .listRowSeparator(.hidden)
                }
                if line.isLoop { LoopCaption() }
            }
            .listStyle(.inset)
            .environment(\.defaultMinListRowHeight, 1)
            .focused($focused)
            .safeAreaInset(edge: .top, spacing: 0) { header }
            .onAppear {
                stations = model.catalog.stations(lineID: line.id)
                focused = true
                let id = model.doc.stationID
                Task { scroll.scrollTo(id, anchor: .center) }
            }
            .onChange(of: model.doc.stationID) { _, id in scroll.scrollTo(id) }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            if case let .prefecture(p) = model.place, let prefecture = model.catalog.prefectures.first(where: { $0.id == p }) {
                Button { model.openPrefectureLine(nil) } label: { Label(prefecture.nameEn, systemImage: "chevron.left") }
                    .buttonStyle(.borderless).padding(.bottom, 4)
            }
            HStack(alignment: .firstTextBaseline) {
                Text(model.outline.name(line)).font(.headline).lineLimit(2)
                Spacer(minLength: 4)
                Menu {
                    Button("Add every station to print sheet", systemImage: "rectangle.stack.badge.plus") { model.addLineToSheet(line) }
                } label: { Image(systemName: "ellipsis.circle") }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                    .help("Line actions").accessibilityLabel("Line actions")
            }
            Text("\(model.outline.detail(line)) · \(model.catalog.operatorBy(id: line.operatorID)?.shortEn ?? "") · \(stations.count) stations")
                .font(.caption).foregroundStyle(.secondary).lineLimit(2)
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.bar)
        .overlay(alignment: .bottom) { Divider() }
    }
}

private struct LoopCaption: View {
    var body: some View {
        Label("Loop line: the ends join up", systemImage: "arrow.trianglehead.2.clockwise")
            .font(.caption).foregroundStyle(.secondary)
            .listRowSeparator(.hidden)
            .selectionDisabled()
    }
}

private struct StationRow: View {
    var station: Station
    var color: RGB
    var first: Bool
    var last: Bool

    var body: some View {
        HStack(spacing: 10) {
            diagram.frame(width: 14)
            VStack(alignment: .leading, spacing: 0) {
                Text(station.name.romaji).lineLimit(1)
                Text(station.name.kanji).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            if let n = station.number {
                Text(n.symbol + n.number).font(.caption).monospacedDigit().foregroundStyle(.secondary)
            }
        }
        .frame(height: 38)
        .accessibilityElement(children: .combine)
    }

    private var diagram: some View {
        ZStack {
            VStack(spacing: 0) {
                segment.opacity(first ? 0 : 1)
                segment.opacity(last ? 0 : 1)
            }
            Circle().fill(.white).frame(width: 10, height: 10)
                .overlay { Circle().strokeBorder(Color(color), lineWidth: 2.5) }
                .overlay { Circle().strokeBorder(.primary.opacity(0.2), lineWidth: 0.5) }
        }
    }

    private var segment: some View {
        Rectangle().fill(Color(color)).frame(width: 4)
            .overlay(alignment: .leading) { hairline }
            .overlay(alignment: .trailing) { hairline }
    }
    private var hairline: some View { Rectangle().fill(.primary.opacity(0.18)).frame(width: 0.5) }
}

// MARK: - Lines in a prefecture

struct PrefectureColumn: View {
    @Bindable var model: AppModel
    var prefecture: Int

    var body: some View {
        let lines = model.catalog.lines(prefecture: prefecture)
        let railways = model.catalog.operators.filter { o in lines.contains { $0.operatorID == o.id } }
        List(selection: Binding<Int?> { nil } set: { model.openPrefectureLine($0) }) {
            ForEach(railways) { railway in
                Section(railway.shortEn) {
                    ForEach(lines.filter { $0.operatorID == railway.id }) { line in
                        LineRow(line: line, title: model.outline.name(line), subtitle: model.outline.detail(line)).tag(line.id)
                    }
                }
            }
        }
        .listStyle(.inset)
        .id(prefecture)
    }
}

// MARK: - Search

struct SearchColumn: View {
    @Bindable var model: AppModel
    @State private var groups: [(id: Int, title: String, detail: String, stations: [Station])] = []
    @State private var searched: String?

    var body: some View {
        List(selection: Binding { model.doc.stationID } set: { if let id = $0 { model.select(id: id) } }) {
            ForEach(groups, id: \.id) { group in
                Section {
                    ForEach(group.stations) { s in
                        if let line = model.catalog.lineBy(id: s.lineID) {
                            HStack(spacing: 8) {
                                LineDot(color: line.color)
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(line.name.romaji).lineLimit(1)
                                    Text(model.catalog.operatorBy(id: s.signOperatorID)?.shortEn ?? "").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer(minLength: 4)
                                if let n = s.number { Text(n.symbol + n.number).font(.caption).monospacedDigit().foregroundStyle(.secondary) }
                            }
                            .accessibilityElement(children: .combine)
                            .tag(s.id)
                        }
                    }
                } header: {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(group.title).foregroundStyle(.primary)
                        Text(group.detail).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .listStyle(.inset)
        .overlay {
            if groups.isEmpty, searched == model.query { ContentUnavailableView.search(text: model.query) }
        }
        .task(id: model.query) {
            let query = model.query, catalog = model.catalog
            // A short pause, so fast typing searches once.
            if searched != nil { try? await Task.sleep(for: .milliseconds(60)) }
            guard !Task.isCancelled else { return }
            let found = await Task.detached(priority: .userInitiated) { catalog.search(query) }.value
            guard !Task.isCancelled else { return }
            groups = Self.grouped(found, catalog)
            searched = query
        }
    }

    static func grouped(_ found: [Station], _ catalog: StationCatalog) -> [(id: Int, title: String, detail: String, stations: [Station])] {
        var order: [Int] = [], members: [Int: [Station]] = [:]
        for s in found {
            if members[s.groupID] == nil { order.append(s.groupID) }
            members[s.groupID, default: []].append(s)
        }
        return order.map { id in
            let list = members[id]!, prefecture = catalog.prefectures.first { $0.id == list[0].prefecture }
            return (id, list[0].name.romaji, "\(list[0].name.kanji), \(prefecture?.nameEn ?? "")", list)
        }
    }
}
