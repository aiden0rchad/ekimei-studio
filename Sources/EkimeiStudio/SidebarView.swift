import SignKit
import StationKit
import SwiftUI

struct SidebarView: View {
    @Bindable var model: AppModel
    @State private var open: Set<String> = []

    var body: some View {
        ScrollViewReader { scroll in
            List(selection: Binding { model.place } set: { if let p = $0 { model.go(to: p) } }) {
                Section("Create") {
                    Label("Custom sign", systemImage: "square.and.pencil").tag(Place.custom)
                    Label("My signs", systemImage: "square.stack").tag(Place.mySigns)
                    Label("Print sheet", systemImage: "square.grid.2x2").badge(model.library.sheet.total).tag(Place.sheet)
                }
                Section("Stations") {
                    Picker("Browse by", selection: $model.settings.byRegion) {
                        Text("Railway").tag(false)
                        Text("Region").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .selectionDisabled()
                    if model.settings.byRegion { regions } else { railways }
                }
            }
            .listStyle(.sidebar)
            .onAppear { reveal(scroll) }
            .onChange(of: model.place) { reveal(scroll) }
        }
    }

    @ViewBuilder private var railways: some View {
        ForEach(model.outline.groups) { group in
            DisclosureGroup(isExpanded: expanded(group.id)) {
                ForEach(group.railways) { r in
                    if r.lines.count == 1 {
                        LineRow(line: r.lines[0], title: r.railway.shortEn, subtitle: r.railway.shortJa).tag(Place.line(r.lines[0].id)).id(Place.line(r.lines[0].id))
                    } else {
                        DisclosureGroup(isExpanded: expanded("\(r.id)")) {
                            ForEach(r.lines) { line in
                                LineRow(line: line, title: model.outline.name(line), subtitle: model.outline.detail(line))
                                    .tag(Place.line(line.id)).id(Place.line(line.id))
                            }
                        } label: {
                            Text(r.railway.shortEn).lineLimit(1).truncationMode(.middle)
                        }
                    }
                }
            } label: { Text(group.id) }
        }
    }

    @ViewBuilder private var regions: some View {
        ForEach(Region.allCases) { region in
            DisclosureGroup(isExpanded: expanded("region\(region.id)")) {
                ForEach(model.catalog.prefectures.filter { $0.region == region }) { p in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(p.nameEn)
                        Text(p.nameJa).font(.caption).foregroundStyle(.secondary)
                    }
                    .tag(Place.prefecture(p.id)).id(Place.prefecture(p.id))
                }
            } label: { Text(region.nameEn) }
        }
    }

    private func expanded(_ id: String) -> Binding<Bool> {
        Binding { open.contains(id) } set: { if $0 { open.insert(id) } else { open.remove(id) } }
    }

    /// Opens the folders above the current line, wherever the change came from.
    private func reveal(_ scroll: ScrollViewProxy) {
        switch model.place {
        case let .line(id):
            guard let line = model.catalog.lineBy(id: id) else { return }
            if let group = model.outline.groupID(operatorID: line.operatorID) { open.insert(group) }
            open.insert("\(line.operatorID)")
        case let .prefecture(id):
            if let p = model.catalog.prefectures.first(where: { $0.id == id }) { open.insert("region\(p.region.id)") }
        default: return
        }
        let place = model.place
        Task { scroll.scrollTo(place) }
    }
}

struct LineRow: View {
    var line: Line
    var title: String
    var subtitle: String

    var body: some View {
        HStack(spacing: 7) {
            LineDot(color: line.color)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).lineLimit(1).truncationMode(.tail)
                Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .help("\(line.name.romaji), \(subtitle)")
        .accessibilityElement(children: .combine)
    }
}
