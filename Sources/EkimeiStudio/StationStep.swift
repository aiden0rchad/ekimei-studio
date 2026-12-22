import SignKit
import StationKit
import SwiftUI

// MARK: - The map, with the sign it leads to

struct StationStage: View {
    @Bindable var model: AppModel
    @State private var tight = false
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        ZStack {
            Color.deep
            if let world = model.world {
                if model.mapLevel == .rail, let station = model.station {
                    RailMapView(model: model, world: world, station: station).transition(.opacity)
                } else { JapanMap(model: model, world: world).transition(.opacity) }
            }
        }
        .animation(still ? nil : .easeInOut(duration: 0.35), value: model.mapLevel == .rail)
        .overlay(alignment: .bottomTrailing) { card.padding(18) }
        .overlay(alignment: .topLeading) { trail.padding(16) }
        .onGeometryChange(for: Bool.self) { $0.size.width < 760 || $0.size.height < 620 } action: { tight = $0 }
        .task { await model.loadMap() }
    }

    /// Japan › Tokyo › Shinjuku › Rail map
    private var trail: some View {
        HStack(spacing: 2) {
            crumb("Japan", .country)
            if let city {
                if let p = model.world?.prefecture(city.prefecture) { arrow; crumb(p.name.romaji, .prefecture(p.id)) }
                arrow; crumb(city.name.romaji, .city(city.id))
            } else if case let .prefecture(id) = model.mapLevel, let p = model.world?.prefecture(id) { arrow; crumb(p.name.romaji, .prefecture(id)) }
            if model.mapLevel == .rail { arrow; crumb("Rail map", .rail) } else if model.station != nil {
                Color.white.opacity(0.3).frame(width: 1, height: 18).padding(.horizontal, 6)
                Button { model.showMap(.rail) } label: { Label("Rail map of \(model.doc.displayName)", systemImage: "tram.fill").font(.callout.weight(.semibold)).foregroundStyle(.white).padding(.horizontal, 8).frame(height: 28).contentShape(Rectangle()) }.buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Color.stage, in: .rect(cornerRadius: 10))
        .shadow(color: .black.opacity(0.25), radius: 8, y: 3)
        .accessibilityElement(children: .contain).accessibilityLabel("Where the map is")
    }
    private var city: MapWorld.City? {
        if case let .city(id) = model.mapLevel { return model.world?.cities[id] }
        return model.mapLevel == .rail ? model.stationCity : nil
    }
    private var arrow: some View { Image(systemName: "chevron.right").font(.caption2.bold()).foregroundStyle(.white.opacity(0.5)).accessibilityHidden(true) }
    private func crumb(_ title: String, _ level: MapLevel) -> some View {
        let here = model.mapLevel == level
        return Button { model.showMap(level) } label: {
            Text(title).font(.sign(14)).foregroundStyle(here ? Color.onOval : .white).padding(.horizontal, 10).frame(height: 28)
                .background(here ? Color.oval : .clear, in: .rect(cornerRadius: 7)).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityAddTraits(here ? .isSelected : [])
    }

    private var card: some View {
        let size = model.doc.design.size, wide = tight ? 140.0 : 200, k = min(wide / size.width, wide * 0.67 / size.height)
        return Button { model.show(.words) } label: {
            VStack(alignment: .leading, spacing: 10) {
                Acrylic(artwork: model.artwork).frame(width: size.width * k, height: size.height * k)
                VStack(alignment: .leading, spacing: 1) {
                    Text(model.doc.displayName).font(.sign(17)).lineLimit(1)
                    Text(model.subtitle).font(.callout).opacity(0.75).lineLimit(1)
                }
                .foregroundStyle(.white)
            }
            .frame(width: wide, alignment: .leading)
            .padding(tight ? 9 : 12)
            .background(Color.stage, in: .rect(cornerRadius: 12))
            .shadow(color: .black.opacity(0.3), radius: 14, y: 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Go on with this sign")
        .accessibilityLabel("Your sign: \(model.doc.displayName), \(model.subtitle)")
    }
}

// MARK: - Ways to find a station

struct StationPanel: View {
    @Bindable var model: AppModel
    @FocusState private var searching: Bool

    private var isSearching: Bool { !model.query.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        StepPanel(title: "Which station?", intro: "Click a prefecture on the map, search, or browse.") {
            VStack(spacing: 12) {
                search.padding(.horizontal, 24)
                if isSearching { SearchColumn(model: model) } else {
                    Tabs(label: "Browse", selection: $model.finder, items: [(.famous, "Famous"), (.line, "This line"), (.railways, "Railways"), (.areas, "Areas")]).padding(.horizontal, 24)
                    Group {
                        switch model.finder {
                        case .famous: FamousStations(model: model)
                        case .line: currentLine
                        case .railways: RailwayList(model: model)
                        case .areas: areas
                        }
                    }
                    .frame(maxHeight: .infinity)
                    own
                }
            }
        } footer: { StepFooter(model: model) }
        .onChange(of: model.searchRequest, initial: true) { _, n in if n > 0 { searching = true } }
    }

    private var search: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Search", text: $model.query, prompt: Text("Shibuya, 渋谷, しぶや or JY20"))
                .textFieldStyle(.plain).font(.system(size: 15)).labelsHidden()
                .focused($searching)
                .onSubmit { if let first = model.catalog.search(model.query, limit: 1).first { model.select(first) } }
                .onExitCommand { model.query = "" }
            if !model.query.isEmpty {
                Button("Clear", systemImage: "xmark.circle.fill") { model.query = "" }.labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(.secondary).help("Clear search")
            }
        }
        .padding(.horizontal, 12).frame(height: 40)
        .background(Color.well, in: .rect(cornerRadius: 9))
        .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(searching ? Color.key : .rule, lineWidth: searching ? 2 : 1) }
    }

    @ViewBuilder private var currentLine: some View {
        if let line = model.line { LineColumn(model: model, line: line).id(line.id) } else {
            ContentUnavailableView("No line yet", systemImage: "point.bottomleft.forward.to.point.topright.scurvepath",
                                   description: Text("Your sign has its own words. Pick a station to see its line here."))
        }
    }

    @ViewBuilder private var areas: some View {
        if let world = model.world {
            switch model.mapLevel {
            case .country: AreaList(model: model)
            case let .prefecture(id): CityList(model: model, world: world, prefecture: id).id(id)
            case let .city(id): CityStations(model: model, world: world, city: id).id(id)
            case .rail: if let city = model.stationCity { CityStations(model: model, world: world, city: city.id).id(city.id) } else { AreaList(model: model) }
            }
        } else { AreaList(model: model) }
    }

    private var own: some View {
        Button { model.makeOwnSign() } label: {
            HStack(spacing: 12) {
                Image(systemName: "character.cursor.ibeam").font(.system(size: 17, weight: .medium)).foregroundStyle(Color.key).frame(width: 24)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Write your own sign").fontWeight(.semibold)
                    Text("Any name, any place in the world").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }
            .padding(.horizontal, 24).frame(height: 58)
            .background(alignment: .top) { Color.rule.frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Well-known places, each in the look of a different railway.
private struct FamousStations: View {
    @Bindable var model: AppModel
    private static let ids = [1130208, 100216, 9961810, 2800111, 100922, 3400904, 1110315, 1130205, 100312, 9930218, 1190231, 2600107, 9932015, 1160704, 9992701, 2700207]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible())], spacing: 16) {
                ForEach(Self.ids.compactMap(model.catalog.stationBy)) { s in
                    SignTile(design: model.catalog.design(for: s, size: .magnet), title: s.name.romaji,
                             detail: model.catalog.operatorBy(id: s.signOperatorID)?.shortEn, selected: model.doc.stationID == s.id) { model.select(s) }
                }
            }
            .padding(.horizontal, 24).padding(.vertical, 8)
        }
    }
}

/// A sign to click on, with its name.
struct SignTile: View {
    var design: SignDesign
    var title: String
    var detail: String? = nil
    var selected: Bool
    var action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                SignThumbnail(design: design, box: CGSize(width: 158, height: 105.33))
                    .shadow(color: .black.opacity(hovering ? 0.28 : 0.14), radius: hovering ? 6 : 3, y: hovering ? 3 : 1)
                    .padding(4)
                    .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(Color.key, lineWidth: 3).opacity(selected ? 1 : 0) }
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).fontWeight(selected ? .semibold : .medium).lineLimit(1)
                    if let detail { Text(detail).font(.callout).foregroundStyle(.secondary).lineLimit(1) }
                }
                .padding(.leading, 4)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
        .help(title)
        .accessibilityLabel([title, detail].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Every railway and its lines.
private struct RailwayList: View {
    @Bindable var model: AppModel
    @State private var open: Set<String> = []

    var body: some View {
        ScrollViewReader { scroll in
            List(selection: Binding<Int?> { model.line?.id } set: { if let id = $0 { model.go(to: .line(id)); model.finder = .line } }) {
                ForEach(model.outline.groups) { group in
                    Section(group.id) {
                        ForEach(group.railways) { r in
                            if r.lines.count == 1 {
                                LineRow(line: r.lines[0], title: r.railway.shortEn, subtitle: r.railway.shortJa).tag(r.lines[0].id).id(r.lines[0].id)
                            } else {
                                DisclosureGroup(isExpanded: Binding { open.contains("\(r.id)") } set: { if $0 { open.insert("\(r.id)") } else { open.remove("\(r.id)") } }) {
                                    ForEach(r.lines) { line in
                                        LineRow(line: line, title: model.outline.name(line), subtitle: model.outline.detail(line)).tag(line.id).id(line.id)
                                    }
                                } label: {
                                    HStack { Text(r.railway.shortEn).lineLimit(1); Spacer(); Text("\(r.lines.count) lines").font(.callout).foregroundStyle(.secondary) }
                                }
                            }
                        }
                    }
                }
            }
            .panelList()
            .onAppear {
                guard let line = model.line else { return }
                open.insert("\(line.operatorID)")
                Task { scroll.scrollTo(line.id, anchor: .center) }
            }
        }
    }
}

private struct AreaList: View {
    @Bindable var model: AppModel
    var body: some View {
        List(selection: Binding<Int?> { nil } set: { if let id = $0 { model.showMap(.prefecture(id)) } }) {
            ForEach(Region.allCases) { region in
                Section(region.nameEn) {
                    ForEach(model.catalog.prefectures.filter { $0.region == region }) { p in
                        HStack(alignment: .firstTextBaseline) {
                            Text(p.nameEn); Spacer()
                            Text(p.nameJa).foregroundStyle(.secondary)
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, 2)
                        .tag(p.id)
                    }
                }
            }
        }
        .panelList()
    }
}

/// Back to the level above, and the name of this one.
private struct AreaHeader: View {
    var back: String
    var name: NameText
    var detail: String
    var action: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Button(action: action) { Label(back, systemImage: "chevron.left") }.buttonStyle(.borderless).padding(.bottom, 4)
            HStack(alignment: .firstTextBaseline, spacing: 8) { Text(name.romaji).font(.sign(17)); Text(name.kanji).foregroundStyle(.secondary) }
            Text(detail).font(.callout).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 24).padding(.top, 4).padding(.bottom, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.panel)
        .overlay(alignment: .bottom) { Divider().overlay(Color.rule) }
    }
}

private struct CityList: View {
    @Bindable var model: AppModel
    var world: MapWorld
    var prefecture: Int
    var body: some View {
        let cities = (world.citiesByPrefecture[prefecture] ?? []).compactMap { world.cities[$0] }.filter { !$0.groups.isEmpty }.sorted { $0.name.romaji < $1.name.romaji }
        List(selection: Binding<Int?> { nil } set: { if let id = $0 { model.showMap(.city(id)) } }) {
            ForEach(cities) { c in
                HStack(alignment: .firstTextBaseline) {
                    Text(c.name.romaji); Text(c.name.kanji).font(.callout).foregroundStyle(.secondary)
                    Spacer()
                    Text("\(c.groups.count)").font(.callout).monospacedDigit().foregroundStyle(.secondary)
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                }
                .padding(.vertical, 2).tag(c.id)
                .accessibilityElement(children: .ignore).accessibilityLabel("\(c.name.romaji), \(c.groups.count) stations")
            }
        }
        .panelList()
        .safeAreaInset(edge: .top, spacing: 0) {
            if let p = world.prefecture(prefecture) { AreaHeader(back: "All of Japan", name: p.name, detail: "\(cities.count) cities, towns and wards with \(p.stations) stations") { model.showMap(.country) } }
        }
    }
}

private struct CityStations: View {
    @Bindable var model: AppModel
    var world: MapWorld
    var city: Int
    var body: some View {
        if let c = world.cities[city] {
            List(selection: Binding<Int?> { model.station?.groupID } set: { if let id = $0 { model.select(group: id) } }) {
                ForEach(c.groups.compactMap { world.groups[$0] }) { g in
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 0) { Text(g.name.romaji).lineLimit(1); Text(g.name.kanji).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                        Spacer(minLength: 4)
                        HStack(spacing: -3) { ForEach(g.stations.prefix(8)) { s in if let line = model.catalog.lineBy(id: s.lineID) { LineDot(color: line.color, size: 12) } } }
                    }
                    .padding(.vertical, 2).tag(g.id)
                    .accessibilityElement(children: .ignore).accessibilityLabel("\(g.name.romaji), \(g.stations.count) line\(g.stations.count == 1 ? "" : "s")")
                }
            }
            .panelList()
            .safeAreaInset(edge: .top, spacing: 0) {
                AreaHeader(back: world.prefecture(c.prefecture)?.name.romaji ?? "Back", name: c.name, detail: c.groups.count == 1 ? "1 station" : "\(c.groups.count) stations") { model.showMap(.prefecture(c.prefecture)) }
            }
        }
    }
}

extension View {
    /// Lists that lie flat on the panel.
    func panelList() -> some View { listStyle(.inset).scrollContentBackground(.hidden).contentMargins(.horizontal, 14, for: .scrollContent) }
}

struct LineRow: View {
    var line: Line
    var title: String
    var subtitle: String

    var body: some View {
        HStack(spacing: 9) {
            LineDot(color: line.color, size: 11)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).lineLimit(1).truncationMode(.tail)
                Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .help("\(line.name.romaji), \(subtitle)")
        .accessibilityElement(children: .combine)
    }
}
