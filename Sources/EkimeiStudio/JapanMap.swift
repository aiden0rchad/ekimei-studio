import AppKit
import SignKit
import StationKit
import SwiftUI

/// Japan as shapes on a flat map: prefectures, cities, and every railway drawn over them.
struct MapWorld: Sendable {
    struct Track: Sendable { var id: Int; var color: RGB; var path: Path; var bounds: CGRect }
    struct Prefecture: Sendable, Identifiable { var id: Int; var name: NameText; var far, near: Path; var bounds: CGRect; var label: CGPoint; var stations = 0 }
    struct City: Sendable, Identifiable { var id, prefecture: Int; var name: NameText; var path: Path; var bounds: CGRect; var label: CGPoint; var size: Double; var groups: [Int] = [] }
    /// A station with all its lines.
    struct Group: Sendable, Identifiable { var id: Int; var name: NameText; var stations: [Station]; var point: CGPoint; var city: Int }

    var tracks: [Track] = []
    var prefectures: [Prefecture] = []
    var cities: [Int: City] = [:]
    /// Biggest first, so the names that matter find room.
    var citiesByPrefecture: [Int: [Int]] = [:]
    var groups: [Int: Group] = [:]
    /// Station to city.
    var cityOf: [Int: Int] = [:]
    var network: RailNetwork
    var country = CGRect.null
    /// Okinawa sits far to the south-west, so it gets a box in the corner, as on Japanese weather maps.
    static let okinawa = CGRect(x: 129.4, y: -49.2, width: 2.3, height: 1.9)

    /// Mercator, in degrees, y downwards.
    static func project(latitude: Double, longitude: Double) -> CGPoint {
        CGPoint(x: longitude, y: -asinh(tan(latitude * .pi / 180)) * 180 / .pi)
    }
    static func place(latitude: Double, longitude: Double, prefecture: Int) -> CGPoint {
        let p = project(latitude: latitude, longitude: longitude)
        guard prefecture == 47 else { return p }
        let c = project(latitude: 26.47, longitude: 127.96)
        return CGPoint(x: okinawa.midX + (p.x - c.x) * 1.8, y: okinawa.midY + 0.08 + (p.y - c.y) * 1.8)
    }
    static func point(_ s: Station) -> CGPoint { place(latitude: s.latitude, longitude: s.longitude, prefecture: s.prefecture) }

    init(_ catalog: StationCatalog) {
        network = RailNetwork(catalog)
        var points: [Int: [CGPoint]] = [:], members: [Int: [Station]] = [:]
        for line in catalog.lines {
            var path = Path(), box = CGRect.null
            for s in catalog.stations(lineID: line.id) {
                let p = Self.point(s)
                points[s.groupID, default: []].append(p); members[s.groupID, default: []].append(s)
                box = box.union(CGRect(origin: p, size: .zero))
                for n in catalog.next(of: s) where n.lineID == line.id { path.move(to: p); path.addLine(to: Self.point(n)) }
            }
            tracks.append(Track(id: line.id, color: line.color.onStage, path: path, bounds: box))
            country = country.union(box)
        }
        country = country.insetBy(dx: -0.25, dy: -0.25)

        // Without the outlines the railways alone still draw Japan.
        guard let outlines = try? MapOutlines.bundled() else {
            for (id, stations) in members { groups[id] = Group(id: id, name: network.name(id), stations: stations, point: points[id]!.middle, city: 0) }
            return
        }
        func shape(_ rings: MapOutlines.Rings, _ prefecture: Int) -> (path: Path, biggest: [CGPoint]) {
            var path = Path(), biggest: [CGPoint] = [], most = 0.0
            for ring in rings {
                var x = 0, y = 0, list: [CGPoint] = []
                for i in stride(from: 0, to: ring.count - 1, by: 2) {
                    x += ring[i]; y += ring[i + 1]
                    list.append(Self.place(latitude: Double(y) * outlines.unit, longitude: Double(x) * outlines.unit, prefecture: prefecture))
                }
                // Only the main island and its neighbours fit in Okinawa's box.
                if list.count < 3 || prefecture == 47 && !list.allSatisfy(Self.okinawa.contains) { continue }
                path.addLines(list); path.closeSubpath()
                let area = abs(list.signedArea)
                if area > most { most = area; biggest = list }
            }
            return (path, biggest)
        }
        for c in outlines.cities {
            let (path, biggest) = shape(c.rings, c.pref)
            guard !biggest.isEmpty else { continue }
            cities[c.id] = City(id: c.id, prefecture: c.pref, name: NameText(kanji: c.ja, romaji: c.en), path: path, bounds: biggest.box, label: biggest.centre, size: abs(biggest.signedArea))
        }
        cityOf = outlines.stations
        for (id, stations) in members {
            let city = cityOf[stations[0].id] ?? 0
            groups[id] = Group(id: id, name: network.name(id), stations: stations, point: points[id]!.middle, city: city)
            cities[city]?.groups.append(id)
        }
        for (id, c) in cities {
            // Named stations read best in the order of the map's own list: by reading.
            cities[id]!.groups.sort { groups[$0]!.name.romaji < groups[$1]!.name.romaji }
            citiesByPrefecture[c.prefecture, default: []].append(id)
        }
        for id in citiesByPrefecture.keys { citiesByPrefecture[id]!.sort { (cities[$0]!.groups.count, cities[$0]!.size) > (cities[$1]!.groups.count, cities[$1]!.size) } }
        for p in outlines.prefectures {
            guard let named = catalog.prefectures.first(where: { $0.id == p.id }) else { continue }
            let (near, biggest) = shape(p.near, p.id), served = (citiesByPrefecture[p.id] ?? []).compactMap { cities[$0] }.filter { !$0.groups.isEmpty }
            // Remote islands are drawn, but don't stretch the view.
            let box = served.reduce(CGRect.null) { $0.union($1.bounds) }
            prefectures.append(Prefecture(id: p.id, name: NameText(kanji: named.nameJa, romaji: named.nameEn), far: shape(p.far, p.id).path, near: near,
                                          bounds: box, label: biggest.centre, stations: served.reduce(0) { $0 + $1.groups.count }))
        }
    }

    func bounds(region: Region, _ catalog: StationCatalog) -> CGRect {
        let ids = Set(catalog.prefectures.filter { $0.region == region && $0.id != 47 }.map(\.id))
        return prefectures.filter { ids.contains($0.id) }.reduce(CGRect.null) { $0.union($1.bounds) }
    }
    func prefecture(_ id: Int) -> Prefecture? { prefectures.first { $0.id == id } }
    func prefecture(at p: CGPoint) -> Prefecture? { prefectures.first { $0.near.boundingRect.contains(p) && $0.near.contains(p, eoFill: true) } }
    func city(at p: CGPoint) -> City? {
        guard let pref = prefecture(at: p) else { return nil }
        return (citiesByPrefecture[pref.id] ?? []).lazy.compactMap { cities[$0] }.first { $0.path.boundingRect.contains(p) && $0.path.contains(p, eoFill: true) }
    }
    /// What the camera shows for a city: its land, and any station just outside the main part.
    func view(city id: Int) -> CGRect {
        guard let c = cities[id] else { return .null }
        return c.groups.compactMap { groups[$0]?.point }.reduce(c.groups.count > 2 ? CGRect.null : c.bounds) { $0.union(CGRect(origin: $1, size: .zero)) }
    }
}

private extension [CGPoint] {
    var middle: CGPoint { CGPoint(x: reduce(0) { $0 + $1.x } / Double(count), y: reduce(0) { $0 + $1.y } / Double(count)) }
    var box: CGRect { reduce(CGRect.null) { $0.union(CGRect(origin: $1, size: .zero)) } }
    var signedArea: Double { indices.reduce(0) { let a = self[$1], b = self[($1 + 1) % count]; return $0 + a.x * b.y - b.x * a.y } / 2 }
    /// Centre of gravity.
    var centre: CGPoint {
        let o = self[0], area = signedArea
        guard abs(area) > 1e-12 else { return middle }
        var x = 0.0, y = 0.0
        for i in indices {
            let a = CGPoint(x: self[i].x - o.x, y: self[i].y - o.y), n = self[(i + 1) % count], b = CGPoint(x: n.x - o.x, y: n.y - o.y), k = a.x * b.y - b.x * a.y
            x += (a.x + b.x) * k; y += (a.y + b.y) * k
        }
        return CGPoint(x: o.x + x / (6 * area), y: o.y + y / (6 * area))
    }
}

struct MapCamera: Equatable {
    var x = 137.5, y = -40.0
    /// Natural logarithm of points per degree, so zooming feels even.
    var zoom = 3.6
    var scale: Double { exp(zoom) }

    static func fitting(_ box: CGRect, in room: CGSize, insets: EdgeInsets, closest: Double = 9.6) -> MapCamera {
        let w = max(room.width - insets.leading - insets.trailing, 80), h = max(room.height - insets.top - insets.bottom, 80)
        let zoom = min(log(min(w / max(box.width, 1e-4), h / max(box.height, 1e-4))), closest), k = exp(zoom)
        return MapCamera(x: box.midX - (insets.leading - insets.trailing) / 2 / k, y: box.midY - (insets.top - insets.bottom) / 2 / k, zoom: zoom)
    }
    func screen(_ p: CGPoint, _ room: CGSize) -> CGPoint { CGPoint(x: (p.x - x) * scale + room.width / 2, y: (p.y - y) * scale + room.height / 2) }
    func world(_ p: CGPoint, _ room: CGSize) -> CGPoint { CGPoint(x: (p.x - room.width / 2) / scale + x, y: (p.y - room.height / 2) / scale + y) }
    func transform(_ room: CGSize) -> CGAffineTransform { CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: room.width / 2 - x * scale, ty: room.height / 2 - y * scale) }

    mutating func zoom(by amount: Double, at p: CGPoint, _ room: CGSize) {
        let before = world(p, room)
        zoom = min(max(zoom + amount, 3.2), 11.5)
        let after = world(p, room)
        x += before.x - after.x; y += before.y - after.y
        settle()
    }
    mutating func pan(_ d: CGSize) { x -= d.width / scale; y -= d.height / scale; settle() }
    private mutating func settle() { x = min(max(x, 128), 147); y = min(max(y, -52), -34) }
}

/// What the pointer is over.
enum MapTarget: Equatable { case prefecture(Int), city(Int), group(Int) }

/// Click a prefecture, then a city, then a station. Scroll or drag to move, pinch or use the wheel to zoom.
struct JapanMap: View {
    @Bindable var model: AppModel
    var world: MapWorld
    @State private var camera: MapCamera?
    @State private var hover: MapTarget?
    @State private var pointer = CGPoint.zero
    @State private var room = CGSize.zero
    /// Once someone has moved the map, it stays where they put it.
    @State private var moved = false
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        ZStack {
            Color.deep
            if let camera {
                MapDrawing(camera: camera, world: world, level: model.mapLevel, station: model.station, hover: hover, pointer: pointer,
                           input: MapInput(moved: { pointer = $0; hover = target($0) }, clicked: { if let t = target($0) { open(t) } },
                                           dragged: { self.camera?.pan($0); hover = nil; moved = true }, zoomed: { moved = true; self.camera?.zoom(by: $0, at: $1, room) }),
                           openRegion: { moved = true; fly(to: .fitting(world.bounds(region: $0, model.catalog), in: room, insets: EdgeInsets(top: 60, leading: 40, bottom: 40, trailing: 40))) })
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Map of Japan. The Areas list has the same places.")
            }
        }
        .overlay(alignment: .bottomLeading) {
            HStack(spacing: 8) {
                Button("Zoom in", systemImage: "plus") { step(0.8) }.labelStyle(.iconOnly).help("Zoom in")
                Button("Zoom out", systemImage: "minus") { step(-0.8) }.labelStyle(.iconOnly).help("Zoom out")
            }
            .buttonStyle(StageButtonStyle(solid: true)).padding(16)
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { new in
            room = new
            if !moved { showLevel(animated: false) }
        }
        .onChange(of: model.mapLevel) { hover = nil; moved = false; showLevel(animated: true) }
        .clipped()
    }

    private func target(_ p: CGPoint) -> MapTarget? {
        guard let camera, room.width > 0, CGRect(origin: .zero, size: room).contains(p) else { return nil }
        let q = camera.world(p, room)
        switch model.mapLevel {
        case .city:
            let reach = 16 / camera.scale
            let near = world.groups.values.lazy.filter { abs($0.point.x - q.x) < reach && abs($0.point.y - q.y) < reach }
                .min { hypot($0.point.x - q.x, $0.point.y - q.y) < hypot($1.point.x - q.x, $1.point.y - q.y) }
            if let near { return .group(near.id) }
            return world.city(at: q).map { .city($0.id) }
        case let .prefecture(id):
            guard let city = world.city(at: q) else { return nil }
            return city.prefecture == id ? .city(city.id) : .prefecture(city.prefecture)
        default: return world.prefecture(at: q).map { .prefecture($0.id) }
        }
    }

    private func open(_ t: MapTarget) {
        switch t {
        case let .prefecture(id): model.showMap(.prefecture(id))
        case let .city(id): if world.cities[id]?.groups.isEmpty == false { model.showMap(.city(id)) }
        case let .group(id): model.select(group: id); model.finder = .line
        }
    }

    private func step(_ amount: Double) { moved = true; withAnimation(still ? nil : .smooth(duration: 0.3)) { camera?.zoom(by: amount, at: CGPoint(x: room.width / 2, y: room.height / 2), room) } }
    private func fly(to new: MapCamera?, animated: Bool = true) {
        guard room.width > 0, let new else { return }
        withAnimation(animated && !still ? .smooth(duration: 0.8) : nil) { camera = new }
    }
    private func showLevel(animated: Bool) { fly(to: Self.camera(model.mapLevel, world, room), animated: animated) }

    /// All of Japan, a prefecture or a city, clear of the path along the top and the sign in the corner.
    static func camera(_ level: MapLevel, _ world: MapWorld, _ room: CGSize) -> MapCamera? {
        let side = min(170, room.width * 0.17)
        let (box, insets): (CGRect?, EdgeInsets) = switch level {
        case .country: (world.country, EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: side))
        case let .prefecture(id): (world.prefecture(id)?.bounds, EdgeInsets(top: 64, leading: 30, bottom: 30, trailing: side))
        case let .city(id): (world.view(city: id), EdgeInsets(top: 90, leading: 90, bottom: 90, trailing: 90 + side))
        case .rail: (nil, EdgeInsets())
        }
        guard let box, !box.isNull else { return nil }
        return .fitting(box, in: room, insets: insets)
    }
}

/// Draws the map at one moment of a camera move.
private struct MapDrawing: View, @MainActor Animatable {
    var camera: MapCamera
    var world: MapWorld
    var level: MapLevel
    var station: Station?
    var hover: MapTarget?
    var pointer: CGPoint
    var input: MapInput
    var openRegion: (Region) -> Void

    var animatableData: AnimatablePair<AnimatablePair<Double, Double>, Double> {
        get { AnimatablePair(AnimatablePair(camera.x, camera.y), camera.zoom) }
        set { camera = MapCamera(x: newValue.first.first, y: newValue.first.second, zoom: newValue.second) }
    }

    /// Region names stand in the sea beside their coast.
    private static let regions: [(Region, Double, Double)] = [
        (.hokkaido, 41.7, 144.9), (.tohoku, 39.2, 143.5), (.kanto, 34.7, 141.7), (.chubu, 38.3, 136.2),
        (.kansai, 33.0, 137.1), (.chugoku, 36.3, 132.0), (.shikoku, 32.2, 133.9), (.kyushu, 33.9, 128.6),
    ]

    var body: some View {
        GeometryReader { g in
            Canvas { draw(&$0, $1) }
            input
            if level == .country, camera.zoom < 4.4 {
                ForEach(Self.regions, id: \.0) { region, lat, lon in
                    Button { openRegion(region) } label: { Text(region == .kyushu ? "Kyushu" : region.nameEn).font(.sign(14)) }
                        .buttonStyle(RegionStyle())
                        .position(camera.screen(MapWorld.project(latitude: lat, longitude: lon), g.size))
                        .help("Zoom to \(region.nameEn)")
                }
            }
        }
    }

    private struct RegionStyle: ButtonStyle {
        @State private var hovering = false
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.foregroundStyle(hovering ? Color.oval : .white.opacity(0.72)).fixedSize().padding(6).contentShape(Rectangle()).onHover { hovering = $0 }
        }
    }

    private func draw(_ c: inout GraphicsContext, _ room: CGSize) {
        let t = camera.transform(room), view = CGRect(origin: .zero, size: room), seen = view.applying(t.inverted()), k = camera.scale
        var land = c
        land.concatenate(t)
        var openPrefecture: Int?, openCity: Int?
        switch level {
        case let .prefecture(id): openPrefecture = id
        case let .city(id): openCity = id; openPrefecture = world.cities[id]?.prefecture
        default: break
        }
        let even = FillStyle(eoFill: true)

        let corner = MapWorld.okinawa.applying(t)
        if corner.intersects(view) {
            var edge = Path()
            edge.move(to: CGPoint(x: corner.maxX, y: corner.minY)); edge.addLine(to: CGPoint(x: corner.maxX, y: corner.maxY)); edge.addLine(to: CGPoint(x: corner.minX, y: corner.maxY))
            c.stroke(edge, with: .color(.white.opacity(0.35)), lineWidth: 1)
        }

        // Land
        for p in world.prefectures {
            let path = camera.zoom < 4.9 ? p.far : p.near
            guard p.id != openPrefecture, path.boundingRect.intersects(seen) else { continue }
            let hot = hover == .prefecture(p.id)
            land.fill(path, with: .color(hot ? .oval : openPrefecture == nil ? .land : .land.opacity(0.45)), style: even)
            land.stroke(path, with: .color(.deep), lineWidth: (hot ? 0.5 : 1) / k)
        }
        if let openPrefecture {
            for id in world.citiesByPrefecture[openPrefecture] ?? [] {
                guard let city = world.cities[id], city.path.boundingRect.intersects(seen) else { continue }
                let served = !city.groups.isEmpty, hot = hover == .city(id)
                let fill: Color = hot && served ? .oval : id == openCity ? .landOpen : served ? (openCity == nil ? .landOpen : .land) : .land.opacity(0.7)
                land.fill(city.path, with: .color(fill), style: even)
                land.stroke(city.path, with: .color(.deep), lineWidth: 1 / k)
            }
            if let p = world.prefecture(openPrefecture) { land.stroke(p.near, with: .color(.white.opacity(0.8)), lineWidth: 1.4 / k) }
            if let openCity, let city = world.cities[openCity] { land.stroke(city.path, with: .color(.oval), lineWidth: 2 / k) }
        }

        // Railways
        let near = max(0, camera.zoom - 4), thin = StrokeStyle(lineWidth: min(0.9 + near * 0.45, openCity == nil ? 2 : 4) / k, lineCap: .round, lineJoin: .round)
        for track in world.tracks where track.bounds.insetBy(dx: -0.01, dy: -0.01).intersects(seen) {
            land.stroke(track.path, with: .color(Color(track.color).opacity(openCity == nil ? 0.75 : 1)), style: thin)
        }

        var taken: [CGRect] = []
        @discardableResult func label(_ text: Text, at p: CGPoint, beside: Bool = false, always: Bool = false) -> Bool {
            let text = c.resolve(text), box = text.measure(in: room)
            var frame = CGRect(x: beside ? p.x + 10 : p.x - box.width / 2, y: p.y - box.height / 2, width: box.width, height: box.height)
            if beside, !always, taken.contains(where: { $0.intersects(frame) }) { frame.origin.x = p.x - 10 - box.width }
            guard view.intersects(frame), always || !taken.contains(where: { $0.intersects(frame.insetBy(dx: -4, dy: -1)) }) else { return false }
            taken.append(frame)
            var back = c
            back.addFilter(.shadow(color: .deep, radius: 2)); back.addFilter(.shadow(color: .deep, radius: 2))
            back.draw(text, in: frame)
            return true
        }

        // Names
        if let openCity {
            var stops = Array(world.groups.values.filter { seen.contains($0.point) })
            // This city's stations first, then the busiest.
            stops.sort { ($0.city == openCity ? 0 : 1, -$0.stations.count, $0.id) < ($1.city == openCity ? 0 : 1, -$1.stations.count, $1.id) }
            for s in stops {
                let p = s.point.applying(t), inside = s.city == openCity, r = s.stations.count > 1 ? 6.0 : 4.5
                let dot = CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)
                c.fill(Path(ellipseIn: dot.insetBy(dx: -1.5, dy: -1.5)), with: .color(.deep))
                c.fill(Path(ellipseIn: dot), with: .color(.white.opacity(inside ? 1 : 0.55)))
                if inside { taken.append(dot) }
            }
            for s in stops where s.id != station?.groupID {
                let inside = s.city == openCity
                if !inside, camera.zoom < 7.6 { continue }
                label(Text(s.name.romaji).font(.sign(inside ? 14 : 12)).foregroundStyle(.white.opacity(inside ? 1 : 0.6)), at: s.point.applying(t), beside: true)
            }
        } else if let openPrefecture {
            for id in world.citiesByPrefecture[openPrefecture] ?? [] where hover != .city(id) {
                guard let city = world.cities[id] else { continue }
                let served = !city.groups.isEmpty, size = served ? 13.0 : 11
                // A small place has no room for its name; hovering tells.
                let wide = Double(city.name.romaji.count) * size * 0.5
                guard city.path.boundingRect.width * k > wide * 0.8 else { continue }
                label(Text(city.name.romaji).font(.sign(size, bold: served)).foregroundStyle(.white.opacity(served ? 1 : 0.5)), at: city.label.applying(t))
            }
        } else if camera.zoom > 4.7 {
            for p in world.prefectures where hover != .prefecture(p.id) { label(Text(p.name.romaji).font(.sign(15)).foregroundStyle(.white), at: p.label.applying(t)) }
        }
        if corner.intersects(view), openPrefecture == nil {
            c.draw(Text("Okinawa").font(.sign(12)).foregroundStyle(.white.opacity(0.72)), at: CGPoint(x: corner.minX + 4, y: corner.minY + 6), anchor: .leading)
        }

        // Where the sign is
        if let station {
            let here = (world.groups[station.groupID]?.point ?? MapWorld.point(station)).applying(t)
            for (r, color) in [(9.0, Color.deep), (7, .oval), (2.5, .onOval)] { c.fill(Path(ellipseIn: CGRect(x: here.x - r, y: here.y - r, width: 2 * r, height: 2 * r)), with: .color(color)) }
            if openCity != nil { label(Text(station.name.romaji).font(.sign(16)).foregroundStyle(Color.oval), at: here, beside: true, always: true) }
        }

        if let hover { tip(hover, &c, room, t) }
    }

    private func tip(_ target: MapTarget, _ c: inout GraphicsContext, _ room: CGSize, _ t: CGAffineTransform) {
        var name = NameText(), detail = "", p = pointer
        func count(_ n: Int) -> String { n == 0 ? "no stations" : n == 1 ? "1 station" : "\(n) stations" }
        switch target {
        case let .prefecture(id): if let it = world.prefecture(id) { name = it.name; detail = count(it.stations) }
        case let .city(id): if let it = world.cities[id] { name = it.name; detail = count(it.groups.count) }
        case let .group(id): if let it = world.groups[id] {
            name = it.name; detail = it.stations.count == 1 ? "1 line" : "\(it.stations.count) lines"
            p = it.point.applying(t)
            c.stroke(Path(ellipseIn: CGRect(x: p.x - 10, y: p.y - 10, width: 20, height: 20)), with: .color(.oval), lineWidth: 3)
        }
        }
        MapTip.draw(name, detail, at: p, &c, room)
    }
}

/// The yellow name plate beside the pointer.
enum MapTip {
    @MainActor static func draw(_ name: NameText, _ detail: String, at p: CGPoint, _ c: inout GraphicsContext, _ room: CGSize) {
        let title = c.resolve((Text("\(name.romaji)  ").font(.sign(16)) + Text(name.kanji).font(.kanji(13))).foregroundStyle(Color.onOval)), small = c.resolve(Text(detail).font(.system(size: 12)).foregroundStyle(Color.onOval.opacity(0.75)))
        let a = title.measure(in: room), b = small.measure(in: room), w = max(a.width, b.width) + 24, h = a.height + b.height + 12
        let box = CGRect(x: min(max(p.x - w / 2, 6), room.width - w - 6), y: p.y - h - 16 < 6 ? p.y + 22 : p.y - h - 16, width: w, height: h)
        var top = c
        top.addFilter(.shadow(color: .black.opacity(0.35), radius: 6, y: 2))
        top.fill(Path(roundedRect: box, cornerRadius: 8), with: .color(.oval))
        c.draw(title, at: CGPoint(x: box.minX + 12, y: box.minY + 6), anchor: .topLeading)
        c.draw(small, at: CGPoint(x: box.minX + 12, y: box.minY + 5 + a.height), anchor: .topLeading)
    }
}

/// Mouse and trackpad for the maps; SwiftUI has no scroll wheel gesture.
struct MapInput: NSViewRepresentable {
    var moved: (CGPoint) -> Void
    var clicked: (CGPoint) -> Void
    var dragged: (CGSize) -> Void
    var zoomed: (Double, CGPoint) -> Void

    final class View: NSView {
        var input: MapInput?
        private var travelled = 0.0
        override var isFlipped: Bool { true }
        override var mouseDownCanMoveWindow: Bool { false }
        override func updateTrackingAreas() {
            trackingAreas.forEach(removeTrackingArea)
            addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self))
        }
        private func point(_ e: NSEvent) -> CGPoint { convert(e.locationInWindow, from: nil) }
        override func mouseMoved(with e: NSEvent) { input?.moved(point(e)) }
        override func mouseExited(with e: NSEvent) { input?.moved(CGPoint(x: -999, y: -999)) }
        override func mouseDown(with e: NSEvent) { travelled = 0 }
        override func mouseDragged(with e: NSEvent) { travelled += abs(e.deltaX) + abs(e.deltaY); input?.dragged(CGSize(width: e.deltaX, height: e.deltaY)) }
        override func mouseUp(with e: NSEvent) { if travelled < 4 { input?.clicked(point(e)) } }
        override func magnify(with e: NSEvent) { input?.zoomed(e.magnification * 1.4, point(e)) }
        override func scrollWheel(with e: NSEvent) {
            if e.hasPreciseScrollingDeltas, !e.modifierFlags.contains(.command) { input?.dragged(CGSize(width: e.scrollingDeltaX, height: e.scrollingDeltaY)) }
            else { input?.zoomed(e.scrollingDeltaY * (e.hasPreciseScrollingDeltas ? 0.01 : 0.12), point(e)) }
        }
    }
    func makeNSView(context: Context) -> View { View() }
    func updateNSView(_ view: View, context: Context) { view.input = self }
}
