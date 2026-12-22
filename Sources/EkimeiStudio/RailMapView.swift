import SignKit
import StationKit
import SwiftUI

/// The last stop of the map: the lines around the station, as on the wall of a Japanese platform.
struct RailMapView: View {
    @Bindable var model: AppModel
    var world: MapWorld
    var station: Station
    @State private var map: RailMap?
    @State private var camera: RailCamera?
    @State private var hover: Int?
    /// The line under the pointer in the key.
    @State private var lit: Int?
    @State private var room = CGSize.zero
    /// Once someone has moved the map, it stays where they put it.
    @State private var moved = false
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        ZStack {
            Color.paper
            if let map, let camera {
                let input = MapInput(moved: { p in hover = target(p)?.group }, clicked: { p in if let t = target(p) { open(t) } },
                                     dragged: { self.camera?.pan($0, map.bounds); hover = nil; moved = true }, zoomed: { moved = true; self.camera?.zoom(by: $0, at: $1, room, map.bounds) })
                RailDrawing(camera: camera, map: map, network: world.network, station: station, hover: hover, lit: lit, input: input)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Rail map around \(station.name.romaji), \(map.stops.count) stations on \(map.lines.count) lines. The list beside it has the same stations.")
            } else { ProgressView().controlSize(.small).environment(\.colorScheme, .light) }
        }
        .overlay(alignment: .bottomLeading) { controls }
        .overlay(alignment: .leading) { key.padding(.leading, 16).padding(.top, 64).padding(.bottom, 62).frame(maxHeight: .infinity, alignment: .top) }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { room = $0; if !moved { home() } }
        .task(id: station.id) {
            if let map, map.covers(station) { bringIntoView(); return }
            let network = world.network, station = station
            let new = await Task.detached(priority: .userInitiated) { RailMap(network, around: station.groupID, line: station.lineID) }.value
            guard !Task.isCancelled else { return }
            withAnimation(still ? nil : .easeInOut(duration: 0.25)) { map = new; hover = nil; lit = nil }
            moved = false
            home()
        }
        .clipped()
    }

    private var controls: some View {
        HStack(spacing: 8) {
            Button("Zoom in", systemImage: "plus") { step(0.35) }.labelStyle(.iconOnly).help("Zoom in")
            Button("Zoom out", systemImage: "minus") { step(-0.35) }.labelStyle(.iconOnly).help("Zoom out")
            Button("Whole map") { if let map { move(.fitting(map.bounds, room, insets)) } }
        }
        .buttonStyle(StageButtonStyle(solid: true)).padding(16)
    }

    /// What each colour is. Click a line to change to it.
    @ViewBuilder private var key: some View {
        if let map {
            let ids = [station.lineID] + map.lines.filter { $0 != station.lineID }
            ViewThatFits(in: .vertical) { rows(ids, map); ScrollView { rows(ids, map) } }
                .frame(width: 206)
                .background(Color.paper, in: .rect(cornerRadius: 10))
                .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(Color.ink.opacity(0.18), lineWidth: 1) }
                .environment(\.colorScheme, .light)
                .accessibilityElement(children: .contain).accessibilityLabel("Lines on this map")
        }
    }
    private func rows(_ ids: [Int], _ map: RailMap) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(ids, id: \.self) { id in
                if let line = world.network.lines[id] {
                    let own = id == station.lineID
                    Button { change(to: id, map) } label: {
                        HStack(spacing: 9) {
                            RoundedRectangle(cornerRadius: 2).fill(Color(line.color.onPaper)).frame(width: 20, height: own ? 10 : 6)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(model.outline.name(line)).font(.sign(12.5, bold: own)).lineLimit(1).minimumScaleFactor(0.8)
                                Text(line.name.kanji).font(.system(size: 10)).opacity(0.65).lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(Color.ink)
                        .padding(.horizontal, 10).frame(height: 32)
                        .background(lit == id ? Color.ink.opacity(0.09) : own ? Color.oval.opacity(0.55) : .clear, in: .rect(cornerRadius: 6))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .onHover { if $0 { lit = id } else if lit == id { lit = nil } }
                    .help(own ? "The line of your sign" : "Change to the \(line.name.romaji)")
                    .accessibilityAddTraits(own ? .isSelected : [])
                }
            }
        }
        .padding(5)
    }

    /// To another line: here if it stops here, otherwise at its nearest station on the map.
    private func change(to line: Int, _ map: RailMap) {
        guard line != station.lineID, let here = map.stop(station.groupID) else { return }
        let nearest = map.stops.filter { $0.lines.contains(line) }.min { ($0.at - here.at).length < ($1.at - here.at).length }
        if let g = nearest?.group, let s = world.network.stations[g]?.first(where: { $0.lineID == line }) { model.select(s); model.finder = .line }
    }

    private func target(_ p: CGPoint) -> (group: Int, line: Int?)? {
        guard let map, let camera, CGRect(origin: .zero, size: room).contains(p) else { return nil }
        let q = camera.world(p, room)
        func gap(_ s: RailMap.Stop) -> Double { hypot(max(abs(q.x - s.at.x) - s.half.x, 0), max(abs(q.y - s.at.y) - s.half.y, 0)) }
        if let s = map.stops.min(by: { gap($0) < gap($1) }), gap(s) < 8 {
            return (s.group, s.badges.first { $0.frame.offsetBy(dx: s.at.x, dy: s.at.y).contains(q) }?.line)
        }
        let named = map.stops.first { s in
            let d = Vec(q.x, q.y) - s.label.middle, x = Vec(cos(s.label.angle), sin(s.label.angle))
            return abs(d.dot(x)) < s.label.size.width / 2 && abs(d.dot(x.right)) < s.label.size.height / 2
        }
        return named.map { ($0.group, nil) }
    }
    private func open(_ t: (group: Int, line: Int?)) {
        model.finder = .line
        if let line = t.line, let s = world.network.stations[t.group]?.first(where: { $0.lineID == line }) { model.select(s) } else { model.select(group: t.group) }
    }

    /// Clear of the key, the path along the top and the sign in the corner.
    private var insets: EdgeInsets { EdgeInsets(top: 66, leading: 240, bottom: 40, trailing: 40) }
    private func move(_ new: RailCamera) { moved = true; withAnimation(still ? nil : .smooth(duration: 0.5)) { camera = new } }
    private func step(_ by: Double) { if var c = camera, let map { c.zoom(by: by, at: CGPoint(x: room.width / 2, y: room.height / 2), room, map.bounds); move(c) } }
    private func home() {
        guard let map, room.width > 0, let here = map.stop(station.groupID) else { return }
        var c = RailCamera.fitting(map.bounds, room, insets)
        // Names have to be readable: rather part of the map than all of it too small.
        if c.zoom < log(0.82) {
            c.zoom = log(0.82)
            let k = exp(c.zoom)
            c.x = here.at.x - (insets.leading - insets.trailing) / 2 / k; c.y = here.at.y - (insets.top - insets.bottom) / 2 / k + 30
        }
        camera = c
    }
    private func bringIntoView() {
        guard var c = camera, let here = map?.stop(station.groupID) else { return }
        let p = c.screen(here.at.point, room), safe = CGRect(x: insets.leading + 40, y: 110, width: room.width - insets.leading - 160, height: room.height - 220)
        guard safe.width > 0, safe.height > 0, !safe.contains(p) else { return }
        c.x += (p.x - min(max(p.x, safe.minX), safe.maxX)) / exp(c.zoom); c.y += (p.y - min(max(p.y, safe.minY), safe.maxY)) / exp(c.zoom)
        move(c)
    }
}

struct RailCamera: Equatable {
    var x = 0.0, y = 0.0
    var zoom = 0.0
    static func fitting(_ box: CGRect, _ room: CGSize, _ i: EdgeInsets) -> RailCamera {
        let k = min((room.width - i.leading - i.trailing) / max(box.width, 1), (room.height - i.top - i.bottom) / max(box.height, 1))
        let s = min(max(k, 0.3), 1.25)
        return RailCamera(x: box.midX - (i.leading - i.trailing) / 2 / s, y: box.midY - (i.top - i.bottom) / 2 / s, zoom: log(s))
    }
    func screen(_ p: CGPoint, _ room: CGSize) -> CGPoint { CGPoint(x: (p.x - x) * exp(zoom) + room.width / 2, y: (p.y - y) * exp(zoom) + room.height / 2) }
    func world(_ p: CGPoint, _ room: CGSize) -> CGPoint { CGPoint(x: (p.x - room.width / 2) / exp(zoom) + x, y: (p.y - room.height / 2) / exp(zoom) + y) }
    mutating func zoom(by amount: Double, at p: CGPoint, _ room: CGSize, _ box: CGRect) {
        let before = world(p, room)
        zoom = min(max(zoom + amount, log(0.3)), log(3))
        let after = world(p, room)
        x += before.x - after.x; y += before.y - after.y
        settle(box)
    }
    mutating func pan(_ d: CGSize, _ box: CGRect) { x -= d.width / exp(zoom); y -= d.height / exp(zoom); settle(box) }
    private mutating func settle(_ b: CGRect) { x = min(max(x, b.minX - 150), b.maxX + 150); y = min(max(y, b.minY - 100), b.maxY + 100) }
}

extension RGB {
    /// The same line colour, dark enough to follow across white.
    var onPaper: RGB { luminance > 0.8 ? RGB(r * 0.8, g * 0.8, b * 0.8) : self }
}

private struct RailDrawing: View, @MainActor Animatable {
    var camera: RailCamera
    var map: RailMap
    var network: RailNetwork
    var station: Station
    var hover: Int?
    var lit: Int?
    var input: MapInput

    var animatableData: AnimatablePair<AnimatablePair<Double, Double>, Double> {
        get { AnimatablePair(AnimatablePair(camera.x, camera.y), camera.zoom) }
        set { camera = RailCamera(x: newValue.first.first, y: newValue.first.second, zoom: newValue.second) }
    }

    var body: some View {
        ZStack {
            Canvas { c, room in
                let k = exp(camera.zoom)
                var paper = c
                paper.translateBy(x: room.width / 2 - camera.x * k, y: room.height / 2 - camera.y * k)
                paper.scaleBy(x: k, y: k)
                draw(&paper)
                if let hover, let stop = map.stop(hover) {
                    let lines = Set(stop.lines).count
                    MapTip.draw(stop.name, lines == 1 ? network.lines[stop.lines[0]]?.name.romaji ?? "" : "\(lines) lines", at: camera.screen(CGPoint(x: stop.at.x, y: stop.at.y - stop.half.y), room), &c, room)
                }
            }
            input
        }
    }

    private func color(_ line: Int) -> Color { Color(network.lines[line]?.color.onPaper ?? .ink).opacity(lit == nil || lit == line ? 1 : 0.16) }
    private func width(_ line: Int) -> Double { line == station.lineID ? 10 : 5 }

    /// How far each line runs from the middle of the stretch it shares. Lines of one colour lie on top of each other.
    private func offsets(_ lines: [Int]) -> [Double] {
        func hex(_ l: Int) -> String { network.lines[l]?.color.hex ?? "" }
        var stripes: [(hex: String, width: Double)] = []
        for l in lines { if let i = stripes.firstIndex(where: { $0.hex == hex(l) }) { stripes[i].width = max(stripes[i].width, width(l)) } else { stripes.append((hex(l), width(l))) } }
        var x = -(stripes.reduce(0) { $0 + $1.width + 1.5 } - 1.5) / 2, middle: [String: Double] = [:]
        for s in stripes { middle[s.hex] = x + s.width / 2; x += s.width + 1.5 }
        return lines.map { middle[hex($0)]! }
    }
    private func ends(_ path: [Vec], _ o: Double) -> [Vec] {
        path.indices.map { i in
            let before = i > 0 ? (path[i] - path[i - 1]).unit : nil, after = i < path.count - 1 ? (path[i + 1] - path[i]).unit : nil
            guard let before, let after else { return path[i] + (before ?? after ?? Vec(1, 0)).right * o }
            let m = (before.right + after.right).unit
            return path[i] + m * (o / m.dot(before.right))
        }
    }

    private func draw(_ c: inout GraphicsContext) {
        // Tracks: this line last, so it lies on top.
        var pieces: [Int: Path] = [:], arrivals: [Int: [Int: [Vec]]] = [:]
        for e in map.edges {
            for (line, o) in zip(e.lines, offsets(e.lines)) {
                let p = ends(e.path, o)
                let radius = 16 + (p.count == 3 ? ((e.path[1] - e.path[0]).cross(e.path[2] - e.path[1]) > 0 ? -o : o) : 0)
                pieces[line, default: Path()].addPath(Path { path in
                    path.move(to: p[0].point)
                    if p.count == 3 { path.addArc(tangent1End: p[1].point, tangent2End: p[2].point, radius: max(radius, 4)) }
                    path.addLine(to: p[p.count - 1].point)
                })
                arrivals[line, default: [:]][e.a, default: []].append(p[0]); arrivals[line, default: [:]][e.b, default: []].append(p[p.count - 1])
            }
        }
        // Where the neighbours change, a line may sit a little to the side on the next stretch.
        for (line, stops) in arrivals { for ends in stops.values where ends.count > 1 { for e in ends.dropFirst() { pieces[line]!.move(to: ends[0].point); pieces[line]!.addLine(to: e.point) } } }
        for s in map.stubs {
            let path = Path { $0.move(to: s.from.point); $0.addLine(to: (s.from + s.direction * 26).point) }
            c.stroke(path, with: .color(color(s.line)), style: StrokeStyle(lineWidth: width(s.line) * 0.8, lineCap: .butt))
            let tip = s.from + s.direction * 36, back = s.from + s.direction * 25, side = s.direction.right * (width(s.line) * 0.9 + 1)
            c.fill(Path { $0.addLines([tip.point, (back + side).point, (back - side).point]) }, with: .color(color(s.line)))
        }
        for line in map.lines.filter({ $0 != station.lineID && $0 != lit }) + [lit, station.lineID].compactMap({ $0 }) {
            guard let path = pieces[line] else { continue }
            if line == station.lineID || line == lit { c.stroke(path, with: .color(.paper), style: StrokeStyle(lineWidth: width(line) + 3, lineCap: .round, lineJoin: .round)) }
            c.stroke(path, with: .color(color(line)), style: StrokeStyle(lineWidth: width(line), lineCap: .round, lineJoin: .round))
        }
        for s in map.stops { mark(s, &c) }
        for s in map.stops where s.group != station.groupID { name(s, &c) }
        if let here = map.stop(station.groupID) { plate(here, &c) }
    }

    private func mark(_ s: RailMap.Stop, _ c: inout GraphicsContext) {
        let here = s.group == station.groupID, box = CGRect(x: s.at.x - s.half.x, y: s.at.y - s.half.y, width: 2 * s.half.x, height: 2 * s.half.y)
        var c = c
        if let lit, !s.lines.contains(lit), !here { c.opacity = 0.35 }
        if here || hover == s.group {
            c.fill(Path(roundedRect: box.insetBy(dx: -5, dy: -5), cornerRadius: 9), with: .color(here ? .here : .oval))
            c.fill(Path(roundedRect: box.insetBy(dx: -1.5, dy: -1.5), cornerRadius: 6), with: .color(.paper))
        }
        if s.badges.isEmpty {
            let shape = s.isPlate ? Path(roundedRect: box, cornerRadius: 5) : Path(ellipseIn: box)
            c.fill(shape, with: .color(.paper)); c.stroke(shape, with: .color(.ink), lineWidth: 2.2)
            return
        }
        if s.isPlate { let shape = Path(roundedRect: box, cornerRadius: 5); c.fill(shape, with: .color(.paper)); c.stroke(shape, with: .color(.ink), lineWidth: 2.5) }
        for b in s.badges {
            let f = b.frame.offsetBy(dx: s.at.x, dy: s.at.y), shape = Path(roundedRect: f.insetBy(dx: 1, dy: 1), cornerRadius: 4)
            c.fill(shape, with: .color(.paper)); c.stroke(shape, with: .color(Color(b.color.onPaper)), lineWidth: 2)
            // Long codes such as "HK" and three-figure numbers still have to fit.
            c.draw(Text(b.symbol).font(.sign(b.symbol.count > 1 ? 7 : 8.5)).foregroundStyle(Color.ink), at: CGPoint(x: f.midX, y: f.minY + (b.symbol.isEmpty ? 11 : 7)))
            c.draw(Text(b.number).font(.sign(b.number.count > 2 ? 7 : 9.5)).foregroundStyle(Color.ink), at: CGPoint(x: f.midX, y: b.symbol.isEmpty ? f.midY : f.minY + 15.5))
        }
    }

    private func name(_ s: RailMap.Stop, _ c: inout GraphicsContext) {
        var t = c
        if let lit, !s.lines.contains(lit) { t.opacity = 0.3 }
        t.translateBy(x: s.label.anchor.x, y: s.label.anchor.y); t.rotate(by: .radians(s.label.angle))
        let own = s.lines.contains(station.lineID), x: UnitPoint = s.label.side == 1 ? .leading : s.label.side == -1 ? .trailing : .center
        // A white edge keeps names readable where they cross a line.
        t.addFilter(.shadow(color: .paper, radius: 1)); t.addFilter(.shadow(color: .paper, radius: 1)); t.addFilter(.shadow(color: .paper, radius: 1))
        t.draw(Text(s.name.romaji).font(.sign(13, bold: own || s.isPlate)).foregroundStyle(Color.ink), at: CGPoint(x: 0, y: -5), anchor: x)
        t.draw(Text(s.name.kanji).font(.custom("HiraginoSans-W3", fixedSize: 10)).foregroundStyle(Color.ink.opacity(0.75)), at: CGPoint(x: 0, y: 8), anchor: x)
    }

    /// "You are here": the red plate of a fare map.
    private func plate(_ s: RailMap.Stop, _ c: inout GraphicsContext) {
        var t = c
        t.translateBy(x: s.label.anchor.x, y: s.label.anchor.y); t.rotate(by: .radians(s.label.angle))
        let title = t.resolve(Text(station.name.romaji).font(.sign(17)).foregroundStyle(.white)), kanji = t.resolve(Text(station.name.kanji).font(.kanji(12)).foregroundStyle(.white))
        let a = title.measure(in: CGSize(width: 400, height: 80)), b = kanji.measure(in: CGSize(width: 400, height: 80)), w = max(a.width, b.width) + 20, h = 44.0, side = Double(s.label.side), gap = 14.0
        let up = s.label.anchor.y < s.at.y, edge = (up ? s.at.y - s.half.y - gap : s.at.y + s.half.y + gap) - s.label.anchor.y
        let box = side == 0 ? CGRect(x: -w / 2, y: up ? edge - h : edge, width: w, height: h) : CGRect(x: side > 0 ? gap : -gap - w, y: -h / 2, width: w, height: h)
        t.fill(Path { p in
            if side == 0 { let y = up ? box.maxY : box.minY, d = up ? 9.0 : -9; p.addLines([CGPoint(x: -8, y: y - d / 9), CGPoint(x: 8, y: y - d / 9), CGPoint(x: 0, y: y + d)]) }
            else { let x = side > 0 ? box.minX : box.maxX; p.addLines([CGPoint(x: x + side, y: -8), CGPoint(x: x + side, y: 8), CGPoint(x: x - side * 9, y: 0)]) }
        }, with: .color(.here))
        t.fill(Path(roundedRect: box, cornerRadius: 6), with: .color(.here))
        t.draw(title, at: CGPoint(x: box.midX, y: box.minY + 15)); t.draw(kanji, at: CGPoint(x: box.midX, y: box.minY + 32))
    }
}
