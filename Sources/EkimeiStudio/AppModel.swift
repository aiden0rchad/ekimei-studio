import AppKit
import Observation
import SignKit
import StationKit
import SwiftUI

enum Place: Hashable {
    case custom, mySigns, sheet
    case line(Int)
}

/// How far in the map is: a country to click on, down to the railways around one station.
enum MapLevel: Hashable {
    case country, prefecture(Int), city(Int), rail
}

/// Fields the canvas can send the keyboard to.
enum InspectorField: Hashable {
    case name, kana, romaji, symbol, number, locality, lineName, markText
    case neighbor(SignSide, Int)
}

struct Notice: Equatable { var id = UUID(); var text: String; var reveal: [URL] = [] }

struct NeighborChoice: Identifiable, Hashable { var id: Int; var label: String; var detail: String }

@Observable @MainActor final class AppModel {
    let catalog: StationCatalog
    let library: Library
    let outline: Outline
    @ObservationIgnored private let defaults: UserDefaults?

    // What's on screen
    private(set) var place: Place = .line(0)
    private(set) var mapLevel: MapLevel = .country
    /// Ready a moment after launch.
    private(set) var world: MapWorld?
    private(set) var doc: SignDocument
    private(set) var artwork: SignArtwork
    /// Lists that depend on the station, worked out once per station.
    private(set) var choices: [(title: String, items: [NeighborChoice])] = []
    private(set) var alsoHere: [Station] = []
    private(set) var sheetPages: [[(design: SignDesign, frame: CGRect)]] = []
    private(set) var tooBig: [SheetItem] = []

    private(set) var step: Step = .station
    var finder: Finder = .line
    var lookTab: LookTab = .style
    var query = ""
    /// Goes up when Export is chosen from the menu.
    var exportRequest = 0
    /// In the last step: the file itself rather than the layers of the finished piece.
    var asPrinted = false
    var notice: Notice?
    var focusRequest: InspectorField?
    var searchRequest = 0

    /// The ratio when a locked size began to change, so rounding doesn't add up.
    @ObservationIgnored var sizeRatioLock: Double?

    var settings: Settings { didSet { if settings != oldValue { settings.store(defaults) } } }

    // Undo
    @ObservationIgnored let undoManager = UndoManager()
    private(set) var undoCount = 0  // makes menus follow the undo manager
    @ObservationIgnored private var burst: (key: String, at: Date)?
    @ObservationIgnored private var parkedCustom: SignDocument?

    init(catalog: StationCatalog, library: Library, defaults: UserDefaults?) {
        self.catalog = catalog
        self.library = library
        self.defaults = defaults
        outline = Outline(catalog)
        let settings = Settings.load(defaults)
        self.settings = settings
        undoManager.groupsByEvent = false
        undoManager.levelsOfUndo = 200

        let blank = Self.blankDesign(.jrWest)
        doc = SignDocument(design: blank, original: blank, colorBase: blank)
        artwork = SignRenderer.artwork(for: blank)
        if let last: SignDocument = library.load("current.json"), last.stationID.map({ catalog.stationBy(id: $0) != nil }) ?? true {
            doc = last
        } else if let station = catalog.stationBy(id: 100922) {
            doc = document(for: station, flipped: false)  // first launch: Fukui, Hokuriku Shinkansen
            finder = .famous
        }
        if doc.isCustom { finder = .famous }
        artwork = SignRenderer.artwork(for: doc.design)
        showCurrentStation()
        stationChanged()
        layoutSheet()
    }

    // MARK: Facts about the current sign

    var station: Station? { doc.stationID.flatMap(catalog.stationBy) }
    var line: Line? { station.flatMap { catalog.lineBy(id: $0.lineID) } }
    var railway: Operator? { station.flatMap { catalog.operatorBy(id: $0.signOperatorID) } }
    var fields: Set<SignRegion> { TemplateTraits.fields(doc.design.template, doc.design.size.format) }

    var subtitle: String {
        guard let line, let railway else { return doc.savedID == nil ? "Custom sign" : "Custom sign, in My signs" }
        // "Tokyo Metro Ginza Line" says whose it is already.
        return line.name.romaji.hasPrefix(railway.shortEn) ? line.name.romaji : "\(line.name.romaji), \(railway.shortEn)"
    }

    var windowTitle: String { place == .sheet ? "Print sheet" : doc.displayName }

    /// The line shown in the station column.
    var listedLine: Line? {
        switch place {
        case let .line(id): catalog.lineBy(id: id)
        default: nil
        }
    }

    // MARK: Going places

    /// The steps are on screen, rather than My signs or the print sheet.
    var isMakingSign: Bool { place != .mySigns && place != .sheet }
    /// Where the current sign belongs, to come back from My signs or the print sheet.
    var signPlace: Place { station.map { .line($0.lineID) } ?? .custom }

    func show(_ step: Step) {
        endBurst()
        if !isMakingSign { place = signPlace }
        self.step = step
    }

    /// Takes the person to the control for a part of the sign.
    func focus(_ field: InspectorField) {
        if field == .markText { lookTab = .type; show(.look) } else { show(.words) }
        focusRequest = field
    }

    func export() {
        if isMakingSign, step != .print { show(.print) } else { exportRequest += 1 }
    }

    func loadMap() async {
        guard world == nil else { return }
        let catalog = catalog
        let made = await Task.detached(priority: .userInitiated) { MapWorld(catalog) }.value
        if world == nil { world = made }
    }

    /// One level in or out on the map, with the list beside it.
    func showMap(_ level: MapLevel) {
        mapLevel = level == .rail && station == nil ? .country : level
        if level != .rail { finder = .areas; query = "" }
    }

    /// The city of the current sign.
    var stationCity: MapWorld.City? { doc.stationID.flatMap { world?.cityOf[$0] }.flatMap { world?.cities[$0] } }

    /// An interchange: on the line that's showing if it stops there, otherwise on its first line.
    func select(group: Int) {
        guard let stations = world?.groups[group]?.stations, let first = stations.first else { return }
        select(stations.first { $0.lineID == station?.lineID } ?? first)
    }

    func makeOwnSign() { go(to: .custom); show(.words); focusRequest = .name }

    func go(to place: Place) {
        endBurst()
        switch place {
        case .custom:
            if doc.isCustom, doc.savedID == nil { self.place = .custom } else if let parkedCustom {
                setDocument(parkedCustom, undo: doc.isEdited ? "Change sign" : nil)
                self.place = .custom
            } else { startCustom(.jrWest) }
        case let .line(id):
            self.place = place
            openLine(id)
        case .mySigns, .sheet:
            self.place = place
        }
        query = ""
    }

    /// Keeps the sign in step with the list: the same interchange if this line stops there, otherwise the first station.
    private func openLine(_ id: Int) {
        guard station?.lineID != id else { return }
        let stations = catalog.stations(lineID: id)
        guard let first = stations.first else { return }
        select(stations.first { $0.groupID == station?.groupID } ?? first)
    }

    func select(id: Int) { if let s = catalog.stationBy(id: id) { select(s) } }

    func select(_ new: Station) {
        mapLevel = .rail
        guard new.id != doc.stationID || doc.savedID != nil else { showCurrentStation(); return }
        endBurst()
        // Keep facing the same way while moving along a line.
        let flipped = doc.flipped && station?.lineID == new.lineID
        setDocument(document(for: new, flipped: flipped), undo: doc.isEdited || doc.isCustom ? "Change station" : nil)
        showCurrentStation()
    }

    /// The neighbour on that side of the sign, if it's a real station.
    func destination(_ side: SignSide) -> Int? { doc.ids(side).lazy.compactMap { $0 }.first }
    func move(_ side: SignSide) { if let id = destination(side) { select(id: id) } }

    /// Makes the lists show the station the sign belongs to.
    private func showCurrentStation() {
        guard let station else { if place != .mySigns { place = .custom }; return }
        place = .line(station.lineID)
    }

    private func stationChanged() {
        guard let station else { choices = []; alsoHere = []; return }
        let siblings = catalog.siblings(of: station)
        alsoHere = siblings
        var seen: Set<Int> = []
        func items(_ list: [Station]) -> [NeighborChoice] {
            list.filter { seen.insert($0.id).inserted }.map {
                let line = catalog.lineBy(id: $0.lineID)
                return NeighborChoice(id: $0.id, label: $0.name.romaji, detail: line?.name.romaji ?? "")
            }
        }
        choices = [("This line", items(catalog.previous(of: station) + catalog.next(of: station))),
                   ("Other lines here", items(siblings.flatMap { catalog.previous(of: $0) + catalog.next(of: $0) }))].filter { !$0.1.isEmpty }
    }

    // MARK: Making documents

    func newSize(for template: TemplateID) -> SignSize {
        switch settings.sizeChoice {
        case .magnet: settings.magnetSize
        case .long: .long(for: template, width: settings.longWidth)
        case .custom: settings.customSize
        }
    }

    func document(for station: Station, flipped: Bool) -> SignDocument {
        let long = settings.longVowels[station.signOperatorID] ?? catalog.operatorBy(id: station.signOperatorID)?.usesLongVowels ?? false
        var design = catalog.design(for: station, size: newSize(for: catalog.style(for: station).template), longVowels: long)
        design.fonts = settings.fonts
        var left = catalog.previous(of: station).prefix(2).map { Optional($0.id) }, right = catalog.next(of: station).prefix(2).map { Optional($0.id) }
        if flipped { design = design.flipped; swap(&left, &right) }
        return SignDocument(design: design, original: design, colorBase: design, stationID: station.id, leftIDs: left, rightIDs: right,
                            longVowels: long, flipped: flipped, originalLeftIDs: left, originalRightIDs: right, originalFlipped: flipped,
                            sizeChoice: settings.sizeChoice)
    }

    /// A valid sign with nothing but a name and two directions.
    static func blankDesign(_ template: TemplateID) -> SignDesign {
        var d = template.customExample
        d.name = NameText(kanji: "Your station")
        d.left = [Neighbor(name: NameText(kanji: "Previous"))]
        d.right = [Neighbor(name: NameText(kanji: "Next"))]
        if case .text = d.mark { d.mark = .text("YOUR LINE") }
        return d
    }

    func startCustom(_ template: TemplateID) {
        var design = Self.blankDesign(template)
        design.size = newSize(for: template)
        let new = SignDocument(design: design, original: design, colorBase: design, leftIDs: [nil], rightIDs: [nil],
                               originalLeftIDs: [nil], originalRightIDs: [nil], sizeChoice: settings.sizeChoice)
        setDocument(new, undo: "New custom sign")
        place = .custom
        if mapLevel == .rail { mapLevel = .country }
        query = ""
        step = .words
        focusRequest = .name
    }

    // MARK: Changing the document

    private func setDocument(_ new: SignDocument, undo name: String?) {
        let old = doc
        guard new != old else { return }
        if old.isCustom, old.savedID == nil, !new.isCustom || new.savedID != nil { parkedCustom = old }
        doc = new
        artwork = SignRenderer.artwork(for: new.design)
        if old.stationID != new.stationID { stationChanged() }
        library.save(new, "current.json")
        if let name {
            registerUndo(name) { m in
                m.setDocument(old, undo: name)
                if m.place == .sheet || old.stationID != new.stationID { m.showCurrentStation() }
            }
        }
    }

    /// One undoable edit. Edits with the same `key` in quick succession undo together.
    func edit(_ name: String, key: String? = nil, _ change: (inout SignDocument) -> Void) {
        var new = doc
        change(&new)
        guard new != doc else { return }
        let joins = key != nil && burst?.key == key && Date().timeIntervalSince(burst!.at) < 1.5
        setDocument(new, undo: joins ? nil : name)
        burst = key.map { ($0, Date()) }
    }

    func endBurst() { burst = nil }

    func text(_ path: WritableKeyPath<SignDesign, String>, _ name: String) -> Binding<String> {
        Binding { self.doc.design[keyPath: path] } set: { v in
            self.edit("Edit \(name)", key: "\(path)") { $0.design[keyPath: path] = v }
        }
    }

    func registerUndo(_ name: String, _ action: @escaping @MainActor (AppModel) -> Void) {
        undoManager.beginUndoGrouping()
        undoManager.registerUndo(withTarget: self) { m in MainActor.assumeIsolated { action(m) } }
        undoManager.setActionName(name)
        undoManager.endUndoGrouping()
        undoCount += 1
    }

    func undo() { endBurst(); if undoManager.canUndo { undoManager.undo() }; undoCount += 1 }
    func redo() { endBurst(); if undoManager.canRedo { undoManager.redo() }; undoCount += 1 }

    func revert() {
        edit("Revert to original") {
            var d = $0.original
            d.size = $0.design.size; d.fonts = $0.design.fonts
            $0.design = d
            $0.colorBase = $0.original
            $0.leftIDs = $0.originalLeftIDs; $0.rightIDs = $0.originalRightIDs; $0.flipped = $0.originalFlipped
        }
    }

    // MARK: Directions

    func swapDirections() {
        edit("Swap directions") {
            $0.design = $0.design.flipped
            swap(&$0.leftIDs, &$0.rightIDs)
            $0.flipped.toggle()
        }
    }

    enum NeighborSource { case station(Int), custom, end }

    func setNeighbor(_ side: SignSide, _ index: Int, _ source: NeighborSource) {
        edit("Change direction") { d in
            var list = d.design[side], ids = d.ids(side)
            while ids.count < list.count { ids.append(nil) }
            switch source {
            case .end:
                if list.indices.contains(index) { list.remove(at: index); ids.remove(at: index) }
            case let .station(id):
                guard let s = catalog.stationBy(id: id) else { return }
                let n = Neighbor(name: s.name(longVowels: d.longVowels), number: s.number)
                if list.indices.contains(index) { list[index] = n; ids[index] = id } else { list.append(n); ids.append(id) }
            case .custom:
                if list.indices.contains(index) { ids[index] = nil } else { list.append(Neighbor(name: NameText(kanji: "Station"))); ids.append(nil) }
            }
            d.design[side] = list
            if side == .left { d.leftIDs = ids } else { d.rightIDs = ids }
        }
        if case .custom = source { focusRequest = .neighbor(side, index) }
    }

    func setLongVowels(_ on: Bool) {
        guard let station else { return }
        settings.longVowels[station.signOperatorID] = on
        edit("Long vowel marks") { d in
            let was = d.longVowels
            func respell(_ text: inout String, _ s: Station?) {
                if let s, text == s.name(longVowels: was).romaji { text = s.name(longVowels: on).romaji }
            }
            func respell(_ design: inout SignDesign) {
                respell(&design.name.romaji, station)
                let around = (d.leftIDs + d.rightIDs).compactMap { $0.flatMap(catalog.stationBy) } + catalog.previous(of: station) + catalog.next(of: station)
                for side in SignSide.allCases {
                    for i in design[side].indices { respell(&design[side][i].name.romaji, around.first { $0.name.kanji == design[side][i].name.kanji }) }
                }
            }
            respell(&d.design); respell(&d.original); respell(&d.colorBase)
            d.longVowels = on
        }
    }

    // MARK: Style

    func applyLook(_ look: Look) {
        edit("Railway look") { d in
            look.apply(to: &d.design)
            d.colorBase = d.design
            if let size = look.size, let choice = look.sizeChoice { d.design.size = size; d.sizeChoice = choice } else { fitLongSign(&d) }
        }
    }

    /// The layout only. On a custom sign the layout also brings its colours, unless they've been changed.
    func setTemplate(_ template: TemplateID) {
        edit("Change layout") { d in
            if d.isCustom, !d.colorsChanged {
                let fresh = Self.blankDesign(template)
                d.design.palette = fresh.palette
                if d.design.mark == d.original.mark { d.design.mark = fresh.mark }
                d.original.mark = fresh.mark; d.original.palette = fresh.palette
                d.colorBase = d.design
            }
            d.design.template = template
            fitLongSign(&d)
        }
    }

    /// This sign as it would look in another layout.
    func preview(_ option: LookOption) -> SignDesign {
        var d = doc.design
        if doc.isCustom {
            d.template = option.look.template
            if !doc.colorsChanged {
                let fresh = Self.blankDesign(option.look.template)
                d.palette = fresh.palette
                if d.mark == doc.original.mark { d.mark = fresh.mark }
            }
        } else { option.look.apply(to: &d) }
        d.size = .magnet
        return d
    }
    func wears(_ option: LookOption) -> Bool {
        doc.design.template == option.look.template && (doc.isCustom || doc.colorBase.palette == option.look.palette)
    }
    func wear(_ option: LookOption) { if doc.isCustom { setTemplate(option.look.template) } else { applyLook(option.look) } }

    /// The station's own look first, then one of each kind.
    var lookOptions: [LookOption] {
        guard !doc.isCustom else { return outline.kinds }
        let o = doc.original
        let own = Look(name: "As at the station", template: o.template, palette: o.palette, mark: o.mark, lead: o.lead, showsNumber: o.showsNumber,
                       badgeShape: o.number?.shape, badgeColor: o.number?.color)
        return [LookOption(id: "own", look: own)] + outline.kinds.filter { $0.look.template != o.template || $0.look.palette != o.palette }
    }

    private func fitLongSign(_ d: inout SignDocument) {
        guard d.sizeChoice == .long else { return }
        d.design.size = .long(for: d.design.template, width: d.design.size.width)
    }

    func setMark(_ mark: OperatorMark) { edit("Operator mark", key: "mark") { $0.design.mark = mark } }

    /// From a file picker or a drop. PNG, JPEG, PDF or SVG.
    func setMarkImage(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url), NSImage(data: data) != nil else {
            notice = Notice(text: "\(url.lastPathComponent) isn't an image that can be used. Try PNG, JPEG, PDF or SVG.")
            return
        }
        setMark(.image(data))
    }

    // MARK: Colours

    func setMainColor(_ color: RGB) {
        edit("Main colour", key: "main") { $0.design = $0.design.recolored(from: $0.colorBase, main: color) }
    }
    func setColor(_ part: ColorPart, _ color: RGB) { edit("\(part.label) colour", key: part.rawValue) { $0.design.setColor(part, color) } }
    func resetColor(_ part: ColorPart) {
        edit("Reset \(part.label.lowercased()) colour") { d in
            if part == .number {
                var all = d.design.withColors(of: d.colorBase)
                all.palette = d.design.palette
                d.design = all
            } else if let c = d.colorBase.color(part) { d.design.setColor(part, c) }
        }
    }
    func resetColors() { edit("Reset colours") { $0.design = $0.design.withColors(of: $0.colorBase) } }
    func applyTheme(_ theme: ColorTheme) { edit("Apply theme") { theme.apply(to: &$0.design) } }

    /// Colours of the lines that stop here, without the sign's own.
    var lineColors: [(color: RGB, name: String)] {
        guard let station else { return [] }
        var found: [(color: RGB, name: String)] = []
        for s in [station] + alsoHere {
            guard let line = catalog.lineBy(id: s.lineID), !line.color.isClose(to: doc.colorBase.palette.band),
                  !found.contains(where: { $0.color.isClose(to: line.color) }) else { continue }
            found.append((line.color, line.name.romaji))
        }
        return found
    }

    func saveTheme(_ name: String) {
        library.presets.themes.append(ColorTheme(name: name, palette: doc.design.palette, badge: doc.design.color(.number)))
        notice = Notice(text: "Saved “\(name)” to your themes")
    }
    func saveLook(_ name: String) {
        let d = doc.design
        library.presets.looks.append(LookPreset(name: name, template: d.template, palette: d.palette, mark: d.mark, lead: d.lead, showsNumber: d.showsNumber,
                                                badgeShape: d.number?.shape, badgeColor: d.number?.color, fonts: d.fonts, size: d.size, sizeChoice: doc.sizeChoice))
        notice = Notice(text: "Saved “\(name)” to your looks")
    }

    // MARK: Size

    func setSizeChoice(_ choice: SizeChoice) {
        settings.sizeChoice = choice
        edit("Change format") { d in
            d.sizeChoice = choice
            switch choice {
            case .magnet: d.design.size = settings.magnetSize
            case .long: d.design.size = .long(for: d.design.template, width: settings.longWidth)
            case .custom: break  // starts from the size on screen
            }
        }
        rememberSize()
    }

    func setSize(_ size: SignSize, choice: SizeChoice? = nil, key: String? = nil) {
        edit("Change size", key: key) { $0.design.size = size; $0.sizeChoice = choice ?? $0.sizeChoice }
        rememberSize()
    }

    private func rememberSize() {
        settings.sizeChoice = doc.sizeChoice
        switch doc.sizeChoice {
        case .magnet: settings.magnetSize = doc.design.size
        case .long: settings.longWidth = doc.design.size.width
        case .custom: settings.customSize = doc.design.size
        }
    }

    func setFonts(_ fonts: SignFonts) {
        settings.fonts = fonts
        edit("Change font") { $0.design.fonts = fonts }
    }

    // MARK: My signs

    func saveSign() {
        var saved = library.signs.first { $0.id == doc.savedID } ?? SavedSign(title: doc.displayName, document: doc)
        let isNew = doc.savedID != saved.id
        var d = doc
        d.savedID = saved.id
        // A sign named after its text keeps following it.
        if d.title == nil { saved.title = d.design.displayName }
        saved.document = d
        saved.modified = Date()
        library.store(saved)
        doc = d
        library.save(d, "current.json")
        notice = Notice(text: isNew ? "Saved to My signs" : "Changes saved")
    }

    func open(_ sign: SavedSign) {
        endBurst()
        var d = sign.document
        d.savedID = sign.id
        setDocument(d, undo: doc.isEdited ? "Open sign" : nil)
        show(.words)
    }

    func duplicate(_ sign: SavedSign) {
        var copy = sign
        copy.id = UUID(); copy.created = Date(); copy.modified = Date(); copy.title += " copy"
        copy.document.savedID = copy.id; copy.document.title = copy.title
        library.store(copy)
        registerRemoval(of: copy, "Duplicate sign")
    }

    func rename(_ sign: SavedSign, to title: String) {
        let title = title.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty, title != sign.title, var new = library.signs.first(where: { $0.id == sign.id }) else { return }
        let old = new.title
        new.title = title; new.document.title = title
        library.store(new)
        if doc.savedID == sign.id { doc.title = title }
        registerUndo("Rename sign") { $0.rename(new, to: old) }
    }

    func delete(_ sign: SavedSign) {
        library.remove(sign.id)
        if doc.savedID == sign.id { doc.savedID = nil }
        registerUndo("Delete sign") { m in m.library.store(sign); m.registerRemoval(of: sign, "Delete sign") }
    }
    private func registerRemoval(of sign: SavedSign, _ name: String) {
        registerUndo(name) { m in
            m.library.remove(sign.id)
            m.registerUndo(name) { m in m.library.store(sign); m.registerRemoval(of: sign, name) }
        }
    }

    // MARK: Print sheet

    func editSheet(_ name: String, key: String? = nil, _ change: (inout PrintSheet) -> Void) {
        let old = library.sheet
        var new = old
        change(&new)
        guard new != old else { return }
        let joins = key != nil && burst?.key == key && Date().timeIntervalSince(burst!.at) < 1.5
        library.sheet = new
        layoutSheet()
        if !joins { registerUndo(name) { m in m.editSheet(name) { $0 = old } } }
        burst = key.map { ($0, Date()) }
    }

    func addToSheet(_ designs: [(title: String, design: SignDesign)]) {
        editSheet("Add to print sheet") { sheet in
            for (title, design) in designs {
                if let i = sheet.items.firstIndex(where: { $0.design.drawingKey == design.drawingKey }) { sheet.items[i].count += 1 } else {
                    sheet.items.append(SheetItem(title: title, design: design))
                }
            }
        }
        notice = Notice(text: designs.count == 1 ? "Added to print sheet" : "Added \(designs.count) signs to print sheet")
    }
    func addCurrentToSheet() { addToSheet([(doc.displayName, doc.design)]) }
    func addLineToSheet(_ line: Line) {
        addToSheet(catalog.stations(lineID: line.id).map { let d = document(for: $0, flipped: false); return (d.displayName, d.design) })
    }

    func applyThemeToSheet(_ theme: ColorTheme) {
        editSheet("Apply colours to all") { s in for i in s.items.indices { theme.apply(to: &s.items[i].design) } }
    }

    func openSheetItem(_ item: SheetItem) {
        let d = item.design
        let sides = (d.left.map { _ in Int?.none }, d.right.map { _ in Int?.none })
        setDocument(SignDocument(design: d, original: d, colorBase: d, leftIDs: sides.0, rightIDs: sides.1, originalLeftIDs: sides.0,
                                 originalRightIDs: sides.1, sizeChoice: .custom, title: item.title), undo: "Open sign")
        place = .custom
        step = .words
    }

    private func layoutSheet() {
        let sheet = library.sheet
        sheetPages = SignExporter.sheetPages(designs: sheet.designs, layout: sheet.layout)
        let placed = sheetPages.reduce(0) { $0 + $1.count }
        // SignKit leaves out what can't fit, without saying so.
        tooBig = placed == sheet.total ? [] : sheet.items.filter { SignExporter.sheetPages(designs: [$0.design], layout: sheet.layout).isEmpty }
    }

    func flush() { library.flush() }
}
