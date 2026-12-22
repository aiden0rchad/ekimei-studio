import AppKit
import ImageIO
import SignKit
import StationKit
import SwiftUI

/// `EkimeiStudio --self-test`: drives the real model against a throwaway library and exits 1 if anything is wrong.
@MainActor enum SelfTest {
    private static var failures = 0
    private static func check(_ ok: Bool, _ what: String, line: Int = #line) {
        print("\(ok ? "ok  " : "FAIL") \(what)\(ok ? "" : " (line \(line))")")
        if !ok { failures += 1 }
    }
    private static func timed<T>(_ what: String, limit: Double, _ work: () throws -> T) rethrows -> T {
        let clock = ContinuousClock(), start = clock.now
        let value = try work()
        let ms = Double((clock.now - start).components.attoseconds) / 1e15 + Double((clock.now - start).components.seconds) * 1000
        check(ms < limit, "\(what): \(String(format: "%.1f", ms)) ms (limit \(Int(limit)))")
        return value
    }

    static func run() {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        Backstage.watch()
        Task {
            do { try await all() } catch { check(false, "threw \(error)") }
            print(Backstage.verdict)
            if !Backstage.seen.isEmpty { failures += 1 }
            print(failures == 0 ? "All checks passed" : "\(failures) checks failed")
            exit(failures == 0 ? 0 : 1)
        }
        app.run()
    }

    private static func all() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "ekimei-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let catalog = try timed("open database", limit: 1500) { try StationCatalog.bundled() }
        let model = timed("start model", limit: 1000) { AppModel(catalog: catalog, library: Library(folder: folder), defaults: nil) }

        placement(); stations(model); editing(model); colours(model); looks(model); steps(model); await railMaps(model); custom(model); sizes(model)
        try storage(model, folder); try sheet(model); try export(model, folder); speed(model)
        try await keyboard(catalog, folder)
    }

    // MARK: Stations, directions, undo

    private static func stations(_ m: AppModel) {
        check(m.doc.stationID == 100922 && m.doc.displayName == "Fukui", "opens on Fukui")
        check(m.doc.design.size == .magnet, "opens as a 60 x 40 mm magnet with square corners")
        check(m.place == .line(1009), "its line is selected")
        m.move(.right)
        check(m.doc.displayName == "Echizen-Takefu", "Command-Right goes to the right neighbour")
        m.move(.left)
        check(m.doc.displayName == "Fukui", "Command-Left comes back")
        check(!m.undoManager.canUndo, "moving without edits leaves no undo")

        let before = m.doc.design
        m.swapDirections()
        check(m.doc.design.left == before.right && m.doc.design.right == before.left && m.doc.isEdited, "swap directions")
        m.move(.right)
        check(m.doc.displayName == "Awaraonsen", "after a swap, right follows the sign")
        m.move(.right)
        check(m.doc.displayName == "Kagaonsen", "and keeps going the same way")
        m.undo()
        check(m.doc.displayName == "Fukui" && m.doc.flipped, "undo returns to the swapped sign")
        m.undo()
        check(m.doc.design.drawingKey == before.drawingKey && !m.doc.isEdited, "undo the swap")
        m.redo()
        check(m.doc.design.left == before.right, "redo the swap")
        m.revert()
        check(m.doc.design.drawingKey == before.drawingKey && m.destination(.right) == m.catalog.next(of: m.station!).first?.id, "revert restores text and destinations")

        m.select(id: 1130208)
        check(m.doc.design.palette.accent == m.line?.color && m.doc.design.number?.number == "17", "Shinjuku on the Yamanote Line has its colour and number")
        check(m.alsoHere.count == 11, "Shinjuku lists 11 other lines (\(m.alsoHere.count))")
        m.setNeighbor(.left, 1, .station(1131211))
        check(m.doc.design.left.count == 2, "second destination on one side")
        m.setNeighbor(.left, 1, .end); m.setNeighbor(.left, 0, .end)
        check(m.doc.design.left.isEmpty && m.artwork.regions[.left] == nil, "end of line leaves the side empty")
        m.revert()
        m.select(id: 100922)
    }

    private static func editing(_ m: AppModel) {
        let name = m.text(\.name.kanji, "name")
        for t in ["福", "福井", "福井駅"] { name.wrappedValue = t }
        check(m.doc.design.name.kanji == "福井駅" && m.doc.isEdited, "typing edits the sign")
        m.undo()
        check(m.doc.design.name.kanji == "福井", "one undo takes back a burst of typing")

        m.select(id: m.catalog.search("Shin-Okubo", limit: 1)[0].id)
        let marked = m.doc.design.name.romaji
        m.setLongVowels(false)
        check(marked == "Shin-Ōkubo" && m.doc.design.name.romaji == "Shin-Okubo" && !m.doc.isEdited, "long vowel switch respells")
        m.edit("t") { $0.design.name.romaji = "My text" }
        m.setLongVowels(true)
        check(m.doc.design.name.romaji == "My text", "hand-edited romaji is left alone")
        m.select(id: 100922)
        m.undo(); check(m.doc.design.name.romaji == "My text", "edits discarded by changing station come back with undo")
        m.select(id: 100922)
    }

    // MARK: Colours

    private static func colours(_ m: AppModel) {
        let pink = RGB(hex: "#E0559A")!, yellow = RGB(hex: "#F5C518")!, original = m.doc.design
        m.setMainColor(pink)
        let p = m.doc.design.palette
        check(p.band == pink && p.mark == pink && p.background == original.palette.background && p.text == original.palette.text && p.bandText == .white, "jrWest: band and mark turn pink, paper and text stay")
        m.setMainColor(yellow)
        check(m.doc.design.palette.bandText == .ink, "text on a yellow band turns near-black")
        m.setMainColor(pink)
        check(m.doc.design.palette == p, "colour changes don't drift")
        m.setColor(.background, RGB(hex: "#FFEEFF")!)
        m.setMainColor(yellow)
        check(m.doc.design.palette.background.hex == "#FFEEFF", "a hand-picked background survives a new main colour")
        m.edit("t") { $0.design.name.kana = "x" }
        m.resetColors()
        check(m.doc.design.palette == original.palette && m.doc.design.name.kana == "x", "reset restores colours only")
        m.revert()

        func recoloured(_ id: Int) -> (SignDesign, SignDesign) {
            let d = m.document(for: m.catalog.stationBy(id: id)!, flipped: false).design
            return (d, d.recolored(from: d, main: pink))
        }
        func first(_ op: Int) -> Int { m.catalog.lines(operatorID: op).lazy.flatMap { m.catalog.stations(lineID: $0.id) }.first { $0.signOperatorID == op && $0.number != nil }!.id }
        var (a, b) = recoloured(1130208)
        check(b.palette.band == pink && b.palette.mark == pink && b.palette.accent == a.palette.accent && b.number == a.number, "jrEast: band changes, line colour square and badge stay")
        (a, b) = recoloured(2800111)
        check(b.palette.band == pink && b.number?.color == pink && b.left[0].number?.color == pink && b.right[0].number?.color == pink && b.palette.background == .white, "tokyoMetro: line, ring and neighbour rings change")
        (a, b) = recoloured(first(17))
        check(a.template == .keikyu && b.palette.background == pink && b.palette.text == .white && b.palette.accent == a.palette.accent, "keikyu: the panel changes, the light blue line stays")
        (a, b) = recoloured(first(24))
        check(a.template == .hankyu && b.palette.background == pink && b.palette.accent == a.palette.accent, "hankyu: the panel changes, the arrow stays")
        b = a.recolored(from: a, main: yellow)
        check(b.palette.text.contrast(with: b.palette.background) >= 3, "text on a yellow panel stays readable")
        for op in m.catalog.operators {
            guard let line = m.catalog.lines(operatorID: op.id).first, let s = m.catalog.stations(lineID: line.id).first else { continue }
            let d = m.document(for: s, flipped: false).design, back = d.recolored(from: d, main: pink).recolored(from: d, main: d.palette.band)
            if back != d { check(false, "\(op.nameEn): pink and back again differs") }
        }
        check(true, "every operator: pink, then original, is unchanged")

        m.setMainColor(pink); m.resetColor(.mark)
        check(m.doc.design.palette.mark == original.palette.mark && m.doc.isChanged(.band) && !m.doc.isChanged(.mark), "one colour can be reset")
        m.saveTheme("Pink"); m.revert(); m.applyTheme(m.library.presets.themes[0])
        check(m.doc.design.palette.band == pink, "a saved theme can be applied")
        m.revert()
    }

    private static func looks(_ m: AppModel) {
        let count = m.outline.looks.flatMap(\.looks).count
        check(count >= 150, "a look for \(count) railways")
        let name = m.doc.design.name
        for look in m.outline.looks.flatMap(\.looks).flatMap(\.looks) {
            var d = m.doc.design
            look.apply(to: &d)
            if SignRenderer.artwork(for: d).elements.isEmpty { check(false, "look \(look.name) draws nothing") }
        }
        let hankyu = m.outline.looks.flatMap(\.looks).first { $0.id == 24 }!.looks[0]
        m.applyLook(hankyu)
        check(m.doc.design.template == .hankyu && m.doc.design.name == name, "Fukui can wear Hankyu's look and keeps its text")
        check(!m.doc.colorsChanged, "the look's colours become the original colours")
        m.saveLook("Mine"); m.revert()
        check(m.doc.design.template == .jrWest, "revert takes the look off")
        m.applyLook(m.library.presets.looks[0].look)
        check(m.doc.design.template == .hankyu, "a saved look can be applied"); m.revert()
    }

    // MARK: The steps

    private static func steps(_ m: AppModel) {
        m.show(.station)
        for step in Step.allCases.dropFirst() { m.show(m.step.next!); check(m.step == step && m.isMakingSign, "next stop: \(step.name)") }
        check(m.step.next == nil, "Print is the last stop")
        m.go(to: .sheet); check(!m.isMakingSign, "the print sheet is off the line")
        m.show(.look); check(m.isMakingSign && m.step == .look && m.place == .line(m.line!.id), "a stop leads back from the print sheet to the same sign")
        m.go(to: .mySigns); m.go(to: m.signPlace); check(m.isMakingSign && m.step == .look, "My signs goes back to the same step")
        m.focus(.kana); check(m.step == .words && m.focusRequest == .kana, "clicking the reading on the sign opens Words")
        m.focus(.markText); check(m.step == .look && m.lookTab == .type, "clicking the mark opens Look")
        m.focusRequest = nil
        m.show(.words); m.export(); check(m.step == .print && m.exportRequest == 0, "Export goes to the last step first")
        m.makeOwnSign(); check(m.doc.isCustom && m.step == .words, "writing your own sign starts at Words")
        m.select(id: 100922); m.show(.look)
        let options = m.lookOptions
        check(Set(options.map(\.id)).count == options.count && options.count >= 30, "\(options.count) looks to choose from")
        check(options.filter(m.wears).map(\.id) == ["own"], "the station's own look is the one marked")
        for o in options { m.wear(o); if options.filter(m.wears).map(\.id) != [o.id] { check(false, "\(o.name) is marked once chosen: \(options.filter(m.wears).map(\.id))") }
            if m.doc.design.drawingKey != { var d = m.preview(o); d.size = m.doc.design.size; return d.drawingKey }() { check(false, "\(o.name) looks like its picture") } }
        m.wear(options[0]); check(!m.doc.isEdited, "the station's own look takes the others off")
        m.show(.station)

        let world = timed("map of Japan", limit: 1500) { MapWorld(m.catalog) }, all = m.catalog.lines.flatMap { m.catalog.stations(lineID: $0.id) }
        check(world.groups.values.reduce(0) { $0 + $1.stations.count } == all.count && world.tracks.count == m.catalog.lines.count, "the map has every station and line")
        check(world.tracks.allSatisfy { !$0.path.isEmpty || m.catalog.stations(lineID: $0.id).count < 2 }, "every line is drawn")
        check(all.allSatisfy { ($0.prefecture == 47) == MapWorld.okinawa.contains(MapWorld.point($0)) }, "Okinawa, and nothing else, is in its box")
        check(world.prefectures.count == 47 && world.prefectures.allSatisfy { !$0.near.isEmpty && !$0.far.isEmpty && !$0.bounds.isNull && $0.stations > 0 }, "47 prefectures with an outline and stations")
        check(all.allSatisfy { s in world.cityOf[s.id].flatMap { world.cities[$0] }?.prefecture == s.prefecture }, "every station is in a city of its own prefecture")
        check(world.groups.values.allSatisfy { world.cities[$0.city]?.groups.contains($0.id) == true }, "every station can be reached by prefecture and city")
        for p in world.prefectures { if !(world.citiesByPrefecture[p.id] ?? []).contains(where: { id in let c = world.cities[id]!; return world.city(at: c.label)?.id == id }) { check(false, "\(p.name.romaji) can be clicked") } }
        check(world.city(at: MapWorld.point(m.catalog.stationBy(id: 1130205)!))?.name.romaji == "Shibuya", "a click on Shibuya Station lands in Shibuya")
        let room = CGSize(width: 900, height: 700)
        var cam = MapCamera.fitting(world.country, in: room, insets: EdgeInsets(top: 24, leading: 24, bottom: 24, trailing: 24))
        check(world.groups.values.allSatisfy { CGRect(origin: .zero, size: room).contains(cam.screen($0.point, room)) }, "all of Japan fits")
        let p = CGPoint(x: 500, y: 300), before = cam.world(p, room)
        cam.zoom(by: 2, at: p, room)
        check(abs(cam.world(p, room).x - before.x) < 1e-6 && abs(cam.world(p, room).y - before.y) < 1e-6, "zooming keeps the place under the pointer")
    }

    /// Rail maps all over the country, and what must be true of each.
    private static func railMaps(_ m: AppModel) async {
        await m.loadMap()
        guard let world = m.world else { check(false, "the map loads"); return }
        m.showMap(.prefecture(26)); check(m.finder == .areas && m.mapLevel == .prefecture(26), "a prefecture opens with its cities beside it")
        m.showMap(.city(26100)); check(world.cities[26100]?.name.romaji == "Kyoto" && world.cities[26100]!.groups.count > 80, "a big city is one place")
        m.select(group: world.groups.values.first { $0.name.kanji == "京都" }!.id)
        check(m.mapLevel == .rail && m.stationCity?.id == 26100, "choosing a station opens its rail map")
        m.select(id: 100922)

        let every = m.catalog.lines.flatMap { m.catalog.stations(lineID: $0.id) }, some = [1130208, 1130205, 100922, 2800111, 9961810].compactMap(m.catalog.stationBy) + stride(from: 0, to: every.count, by: 260).map { every[$0] }
        let clock = ContinuousClock(), network = world.network
        let results = await withTaskGroup(of: (Station, RailMap, Double).self) { g in
            for s in some { g.addTask { let start = clock.now, map = RailMap(network, around: s.groupID, line: s.lineID); return (s, map, Double((clock.now - start).components.attoseconds) / 1e15 + Double((clock.now - start).components.seconds) * 1000) } }
            var all: [(Station, RailMap, Double)] = []; for await r in g { all.append(r) }; return all
        }
        var straight = 0, tracks = 0, crossed = 0, names = 0
        for (s, map, _) in results {
            let what = "\(s.name.romaji), \(network.lines[s.lineID]!.name.romaji)"
            if map.stop(s.groupID) == nil { check(false, "\(what) is on its own map") }
            if Set(map.stops.map(\.group)).count != map.stops.count { check(false, "\(what): a station appears twice") }
            if !map.stops.allSatisfy({ $0.at.x.isFinite && $0.at.y.isFinite }) || !map.bounds.width.isFinite { check(false, "\(what): a station is nowhere") }
            for e in map.edges { for (a, b) in zip(e.path, e.path.dropFirst()) {
                let d = b - a; if abs(d.x) > 0.01, abs(d.y) > 0.01, abs(abs(d.x) - abs(d.y)) > 0.01 { check(false, "\(what): a track at an odd angle \(d)") }
            } }
            if m.catalog.stations(lineID: s.lineID).count > 1, map.edges.allSatisfy({ !$0.lines.contains(s.lineID) }) { check(false, "\(what): its line is missing") }
            tracks += map.edges.count; straight += map.edges.filter { $0.path.count == 2 }.count
            for (i, a) in map.stops.enumerated() { for b in map.stops[(i + 1)...] { names += 1; if abs(a.at.x - b.at.x) < a.half.x + b.half.x, abs(a.at.y - b.at.y) < a.half.y + b.half.y { crossed += 1 } } }
        }
        let times = results.map(\.2).sorted()
        check(true, "\(results.count) rail maps, \(straight) of \(tracks) stretches without a bend, \(crossed) stations touching another")
        check(times.last! < 3000, String(format: "rail maps: median %.0f ms, worst %.0f ms, side by side", times[times.count / 2], times.last!))
    }

    // MARK: Custom signs and sizes

    private static func custom(_ m: AppModel) {
        m.startCustom(.osakaMetro)
        check(m.doc.isCustom && m.place == .custom, "custom sign opens")
        m.edit("t") { $0.design.name.kanji = "San Francisco"; $0.design.left[0].name.kanji = "Millbrae"; $0.design.right = [] }
        check(m.artwork.regions[.name] != nil && m.artwork.regions[.left] != nil && m.artwork.regions[.right] == nil, "custom terminus draws")
        m.setTemplate(.hankyu)
        check(m.doc.design.palette == TemplateID.hankyu.customExample.palette && m.doc.design.name.kanji == "San Francisco", "a new layout brings its colours, keeps the text")
        m.setMainColor(RGB(hex: "#E0559A")!); m.setTemplate(.jrWest)
        check(m.doc.design.palette.band.hex == "#E0559A", "changed colours survive a new layout")
        m.select(id: 100922); m.go(to: .custom)
        check(m.doc.design.name.kanji == "San Francisco", "Custom sign brings back the sign in progress")
        m.select(id: 100922)
    }

    private static func sizes(_ m: AppModel) {
        m.setSizeChoice(.long)
        check(m.doc.design.size == .long(for: .jrWest) && m.artwork.size.format == .long, "long sign: \(SizeMath.label(m.doc.design.size))")
        m.select(id: 1130208)
        check(m.doc.design.size == .long(for: .jrEast), "the format carries over to the next station")
        m.setTemplate(.tokyoMetro)
        check(m.doc.design.size == .long(for: .tokyoMetro), "a new layout takes its own height"); m.revert()
        m.undo(); m.select(id: 100922)

        var r = SizeMath.fit(ratio: 3.5, .width, 120, corner: 0)
        check(r.size.width == 120 && r.size.height == 34.3 && r.note == nil, "3.5 : 1 at 120 mm wide is \(SizeMath.label(r.size))")
        r = SizeMath.fit(ratio: 16.0 / 9, .height, 45, corner: 0)
        check(r.size == SignSize(width: 80, height: 45, cornerRadius: 0), "16 : 9 at 45 mm high is \(SizeMath.label(r.size))")
        r = SizeMath.set(.width, to: 900, of: .magnet, ratio: nil)
        check(r.size.width == 400 && r.note != nil, "too wide is clamped with a note")
        r = SizeMath.set(.height, to: 70, of: .magnet, ratio: 1.5)
        check(r.size == SignSize(width: 105, height: 70, cornerRadius: 0), "locked proportions")
        for w in stride(from: 1.0, through: 500, by: 7) { for h in stride(from: 1.0, through: 400, by: 9) {
            for ratio in [nil, 1.0, 1.5, 6.0, 0.4, 9] as [Double?] {
                let s = SizeMath.set(.height, to: h, of: SizeMath.set(.width, to: w, of: .magnet, ratio: ratio).size, ratio: ratio).size
                if !SignSize.allowedWidth.contains(s.width) || !SignSize.allowedHeight.contains(s.height) || s.aspect < 0.995 || s.aspect > 6.02 {
                    check(false, "\(w) x \(h) ratio \(ratio ?? 0) gave \(SizeMath.label(s))"); return
                }
            }
        } }
        check(true, "every typed size ends inside the limits")

        let size = m.doc.design.size
        m.setSizeChoice(.custom)
        check(m.doc.design.size == size, "Custom starts from the size on screen")
        m.setSize(SizeMath.fit(ratio: 16.0 / 9, .width, 100, corner: 0).size); m.undo()
        check(m.doc.design.size == size, "size changes undo")
        m.setSizeChoice(.magnet)
        check(m.doc.design.size == .magnet && m.doc.design.size.cornerRadius == 0, "back to a magnet with square corners")
    }

    // MARK: Files

    private static func storage(_ m: AppModel, _ folder: URL) throws {
        m.setMainColor(RGB(hex: "#7A4BB5")!)
        m.edit("t") { $0.design.mark = .text("福井 RAIL") }
        m.saveSign()
        let id = m.doc.savedID!, saved = m.library.signs.first { $0.id == id }!
        m.saveSign(); check(m.library.signs.count == 1, "saving twice updates one sign")
        try Data("{ broken".utf8).write(to: folder.appending(path: "signs/broken.json"))
        m.editSheet("t") { $0.items = [SheetItem(title: "Fukui", design: m.doc.design, count: 3)] }
        m.flush()

        let again = Library(folder: folder)
        check(again.signs.map(\.id) == [id] && again.signs.first?.document == saved.document, "saved sign reloads exactly")
        check(again.presets == m.library.presets && again.sheet == m.library.sheet, "presets and print sheet reload")
        check(again.problem != nil && FileManager.default.fileExists(atPath: folder.appending(path: "signs/broken.json").path), "a damaged file is skipped and kept")
        let relaunched = AppModel(catalog: m.catalog, library: again, defaults: nil)
        check(relaunched.doc == m.doc, "relaunch comes back to the same sign")

        m.duplicate(saved); check(m.library.signs.count == 2, "duplicate")
        m.undo(); check(m.library.signs.count == 1, "undo duplicate")
        m.rename(saved, to: "Home"); check(m.library.signs[0].title == "Home", "rename")
        m.delete(m.library.signs[0]); check(Library(folder: folder).signs.isEmpty, "delete removes the file")
        m.undo(); check(Library(folder: folder).signs.map(\.title) == ["Home"], "undo delete restores it")
        m.redo(); check(m.library.signs.isEmpty, "redo delete")
        m.undo()

        let bad = folder.appending(path: "bad"); try FileManager.default.createDirectory(at: bad, withIntermediateDirectories: true)
        try Data("nope".utf8).write(to: bad.appending(path: "presets.json"))
        let library = Library(folder: bad); library.presets.colors = [.ink]; library.flush()
        let files = try FileManager.default.contentsOfDirectory(atPath: bad.path)
        check(files.count == 2 && Library(folder: bad).presets.colors == [.ink], "a damaged presets file is set aside, not overwritten")
        m.select(id: 100922)
    }

    private static func sheet(_ m: AppModel) throws {
        m.editSheet("t") { $0.items = [] }
        m.addCurrentToSheet(); m.addCurrentToSheet()
        check(m.library.sheet.items.count == 1 && m.library.sheet.total == 2, "the same sign twice counts up")
        m.setSizeChoice(.long); m.addCurrentToSheet()
        m.setSizeChoice(.custom); m.setSize(SignSize(width: 350, height: 90, cornerRadius: 0)); m.addCurrentToSheet()
        check(m.sheetPages.flatMap { $0 }.count == 4 && m.tooBig.isEmpty, "magnet, long and a turned 350 mm sign share the bed")
        m.setSize(SignSize(width: 400, height: 320, cornerRadius: 0)); m.addCurrentToSheet()
        check(m.tooBig.count == 1, "a sign too big for the bed is reported")
        m.undo(); check(m.tooBig.isEmpty, "adding to the sheet can be undone")
        // `undo` above may also have moved the place to the sheet's owner; colours apply to every queued sign.
        m.applyThemeToSheet(m.library.presets.themes[0])
        check(m.library.sheet.items.allSatisfy { $0.design.palette == m.library.presets.themes[0].palette }, "apply colours to all")
        m.setSizeChoice(.magnet)
        m.addLineToSheet(m.catalog.lineBy(id: 11302)!)
        check(m.library.sheet.items.count >= 30, "a whole line goes on the sheet")
    }

    private static func export(_ m: AppModel, _ folder: URL) throws {
        let out = folder.appending(path: "out"); try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        m.select(id: 100922); m.setSizeChoice(.magnet)
        let design = m.doc.design
        func image(_ url: URL) throws -> (CGImage, [CFString: Any]) {
            let s = CGImageSourceCreateWithURL(url as CFURL, nil)!
            return (CGImageSourceCreateImageAtIndex(s, 0, nil)!, CGImageSourceCopyPropertiesAtIndex(s, 0, nil) as! [CFString: Any])
        }
        func pixels(_ i: CGImage) -> [UInt32] {
            var p = [UInt32](repeating: 0, count: i.width * i.height)
            p.withUnsafeMutableBytes { b in
                CGContext(data: b.baseAddress, width: i.width, height: i.height, bitsPerComponent: 8, bytesPerRow: i.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.draw(i, in: CGRect(x: 0, y: 0, width: i.width, height: i.height))
            }
            return p
        }
        check(m.settings.export.mirrored && m.settings.export.dpi == 720 && m.settings.export.bleed == 0, "export defaults: mirrored, 720 dpi, no bleed")
        let options = m.settings.export
        let mirrored = try ExportJob.write(design, options: options, to: out.appending(path: SignExporter.fileName(for: design, options: options)), cutLine: false)[0]
        var plainOptions = options; plainOptions.mirrored = false
        let plain = try ExportJob.write(design, options: plainOptions, to: out.appending(path: "plain.png"), cutLine: false)[0]
        let (a, info) = try image(mirrored), (b, _) = try image(plain)
        check(a.width == 1701 && a.height == 1134, "PNG is \(a.width) x \(a.height) px for 60 x 40 mm at 720 dpi")
        check((info[kCGImagePropertyDPIWidth] as? Double).map { abs($0 - 720) < 0.5 } ?? false, "PNG is tagged 720 dpi")
        let pa = pixels(a), pb = pixels(b), w = a.width
        check(pa != pb && (0..<a.height).allSatisfy { y in (0..<w).allSatisfy { x in pa[y * w + x] == pb[y * w + w - 1 - x] } }, "the exported PNG is an exact mirror image")
        check(pa[0] >> 24 == 255 && pa[w - 1] >> 24 == 255, "corners are square: the corner pixels are printed")

        var bleed = options; bleed.bleed = 2
        let files = try ExportJob.write(design, options: bleed, to: out.appending(path: "bleed.png"), cutLine: true)
        check(files.count == 2 && files[1].lastPathComponent == "bleed_cut.svg", "bleed adds a cut line file")
        let sheet = m.library.sheet
        let pages = try ExportJob.writePages(Array(sheet.designs.prefix(12)), layout: sheet.layout, options: options, to: out)
        let (page, _) = try image(pages[0])
        check(page.width == 9354 && page.height == 11906 || abs(page.height - 11906) <= 1, "a page is the size of the bed: \(page.width) x \(page.height) px")
        let twice = try ExportJob.writeEach([design, design], options: options, to: out, cutLine: false)
        check(Set(twice).count == 2 && !twice.contains(mirrored), "exporting never overwrites a file in the folder")
        check(try ExportJob.writeJigs(sheet.designs, layout: sheet.layout, to: out).count == m.sheetPages.count, "one jig per page")
    }

    // MARK: Speed

    private static func speed(_ m: AppModel) {
        let line = m.catalog.stations(lineID: 11302)
        m.select(line[0])
        timed("30 station changes, average x 30", limit: 900) { for s in line { m.select(s) } }
        timed("search “shin”", limit: 200) { _ = m.catalog.search("shin") }
        m.select(id: 100922)
    }

    // MARK: Window placement

    private static func placement() {
        let wide = CGRect(x: 0, y: 61, width: 5120, height: 1349), standard = Placement.standard, low = Placement.minimum
        func place(_ v: CGRect, _ s: CGSize? = nil) -> CGRect { Placement.frame(in: v, wanted: s) }
        check(place(wide) == CGRect(x: 1900, y: 326, width: 1320, height: 820), "5120 x 1440 screen: \(place(wide))")
        let screens: [(String, CGRect)] = [("5120 x 1440", wide), ("second display", CGRect(x: 5120, y: 0, width: 1728, height: 1079)), ("1280 x 720 laptop", CGRect(x: 0, y: 0, width: 1280, height: 695)),
                                           ("laptop with Dock", CGRect(x: 0, y: 70, width: 1280, height: 625)), ("negative origin", CGRect(x: -1920, y: -300, width: 1920, height: 1055))]
        for (name, v) in screens {
            for size in [nil, .zero, CGSize(width: 100_000, height: 100_000), CGSize(width: -5, height: CGFloat.nan), CGSize(width: 1200, height: 700), standard] {
                let f = place(v, size), roomy = v.width >= low.width && v.height >= low.height
                let good = f.width >= low.width && f.height >= low.height && f.maxY <= v.maxY && f.minX >= v.minX && f.maxX <= v.maxX
                    && abs(f.midX - v.midX) <= 1 && (!roomy || (v.contains(f) && abs(f.midY - v.midY) <= 1)) && Placement.isReachable(f, on: [v])
                    && place(v, f.size) == f
                if !good { check(false, "window on \(name), saved \(String(describing: size)): \(f)") }
            }
        }
        check(true, "window placement on \(screens.count) screens, six saved sizes each")
        check(place(wide, CGSize(width: 1500, height: 900)).size == CGSize(width: 1500, height: 900), "a size that fits is kept")
        let big = CGRect(x: 0, y: 0, width: 5120, height: 1440), laptop = CGRect(x: 5120, y: 0, width: 1728, height: 1117)
        check(Placement.biggest(of: [big, laptop]) == 0 && Placement.biggest(of: [laptop, big]) == 1, "opens on the biggest display, whichever is the main one")
        check(Placement.biggest(of: [laptop]) == 0 && Placement.biggest(of: [laptop, laptop]) == 0 && Placement.biggest(of: []) == nil, "opens on the only display when the big one is unplugged")
        check(!Placement.isReachable(CGRect(x: 5300, y: 100, width: 1320, height: 820), on: [wide]), "a window left on an unplugged display is noticed")
        check(!Placement.isReachable(CGRect(x: 100, y: 900, width: 1320, height: 820), on: [wide]), "a title bar above the screen is noticed")
        check(Placement.isReachable(CGRect(x: -900, y: -500, width: 1320, height: 820), on: [wide]), "a window half off the screen by choice is left alone")
        check(!Placement.isWorthKeeping(CGSize(width: 5120, height: 1440), fullScreen: true, zoomed: false) && !Placement.isWorthKeeping(CGSize(width: 5120, height: 1349), fullScreen: false, zoomed: true)
              && Placement.isWorthKeeping(standard, fullScreen: false, zoomed: false), "full screen and zoomed sizes aren't saved")
    }

    // MARK: The real window

    private static func keyboard(_ catalog: StationCatalog, _ folder: URL) async throws {
        let model = AppModel(catalog: catalog, library: Library(folder: folder.appending(path: "keys")), defaults: nil)
        check(model.finder == .famous && model.step == .station, "the first launch opens on famous stations")
        model.finder = .line
        await model.loadMap()
        let window = SnapshotRunner.stage(model)
        try await Task.sleep(for: .seconds(1.5))
        func tables(_ v: NSView) -> [NSTableView] { (v as? NSTableView).map { [$0] } ?? v.subviews.flatMap(tables) }
        let lists = window.contentView.map(tables) ?? []
        guard let list = lists.first(where: { $0.numberOfRows == 24 }) else { check(false, "found the station list among \(lists.map(\.numberOfRows))"); return }
        check(window.firstResponder === list, "the station list has the keyboard at launch")
        window.makeFirstResponder(list)
        func press(_ code: UInt16, _ key: Int) async throws {
            let c = String(UnicodeScalar(key)!)
            for type in [NSEvent.EventType.keyDown, .keyUp] {
                window.sendEvent(NSEvent.keyEvent(with: type, location: .zero, modifierFlags: [.numericPad, .function], timestamp: ProcessInfo.processInfo.systemUptime,
                                                  windowNumber: window.windowNumber, context: nil, characters: c, charactersIgnoringModifiers: c, isARepeat: false, keyCode: code)!)
            }
            try await Task.sleep(for: .milliseconds(250))
        }
        try await press(125, NSDownArrowFunctionKey)
        check(model.doc.displayName == "Echizen-Takefu", "Down arrow: \(model.doc.displayName)")
        try await press(126, NSUpArrowFunctionKey); try await press(126, NSUpArrowFunctionKey)
        check(model.doc.displayName == "Awaraonsen", "Up arrow twice: \(model.doc.displayName)")

        // The mouse, all the way from Japan to a rail map.
        guard let world = model.world else { check(false, "the map is ready"); return }
        func click(_ at: CGPoint) async throws {
            guard let v = SnapshotRunner.mapInput(in: window), let c = JapanMap.camera(model.mapLevel, world, v.bounds.size) else { check(false, "found the map"); return }
            let p = v.convert(c.screen(at, v.bounds.size), to: nil)
            guard window.contentView?.superview?.hitTest(p) === v else { check(false, "the map is on top at \(p)"); return }
            // Straight to the view: a window behind the desktop belongs to an inactive app, where AppKit swallows the first click.
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                let e = NSEvent.mouseEvent(with: type, location: p, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
                if type == .leftMouseDown { v.mouseDown(with: e) } else { v.mouseUp(with: e) }
            }
            try await Task.sleep(for: .seconds(1.2))
        }
        let goal = world.groups.values.first { $0.name.kanji == "宇治" }!, city = world.cities[goal.city]!
        model.showMap(.country); try await Task.sleep(for: .seconds(1.2))
        try await click(world.prefecture(26)!.label); check(model.mapLevel == .prefecture(26), "clicking Kyoto on the map of Japan opens Kyoto: \(model.mapLevel)")
        try await click(city.label); check(model.mapLevel == .city(city.id), "clicking \(city.name.romaji) opens the city: \(model.mapLevel)")
        try await click(goal.point); check(model.mapLevel == .rail && model.station?.groupID == goal.id && model.finder == .line, "clicking \(goal.name.romaji) opens its rail map: \(model.doc.displayName)")

        // Frame times while a long line changes station and scrolls.
        let long = catalog.lines.map(\.id).max { catalog.stations(lineID: $0).count < catalog.stations(lineID: $1).count }!
        model.go(to: .line(long))
        try await Task.sleep(for: .seconds(1))
        let stations = catalog.stations(lineID: long), clock = ContinuousClock()
        for step in Step.allCases {
            model.show(step)
            try await Task.sleep(for: .seconds(1))
            var times: [Double] = []
            for s in stations.prefix(60) {
                let start = clock.now
                model.select(s)
                window.contentView?.layoutSubtreeIfNeeded(); window.displayIfNeeded(); CATransaction.flush()
                times.append(Double((clock.now - start).components.attoseconds) / 1e15)
                try await Task.sleep(for: .milliseconds(5))
            }
            times.sort()
            check(times[30] < 80, String(format: "60 stations in the window, step \(step.name): median %.1f ms, worst %.1f ms", times[30], times[59]))
        }
        window.orderOut(nil)
    }
}
