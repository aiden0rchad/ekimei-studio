import Foundation
import Observation
import SignKit

struct SavedSign: Codable, Identifiable, Equatable, Sendable {
    var id = UUID()
    var title: String
    var created = Date()
    var modified = Date()
    var document: SignDocument
}

struct LookPreset: Codable, Identifiable, Equatable, Sendable {
    var id = UUID()
    var name: String
    var template: TemplateID
    var palette: Palette
    var mark: OperatorMark
    var lead: LeadScript
    var showsNumber: Bool
    var badgeShape: BadgeShape?
    var badgeColor: RGB?
    var fonts: SignFonts
    var size: SignSize
    var sizeChoice: SizeChoice

    var look: Look {
        Look(name: name, template: template, palette: palette, mark: mark, lead: lead, showsNumber: showsNumber,
             badgeShape: badgeShape, badgeColor: badgeColor, fonts: fonts, size: size, sizeChoice: sizeChoice)
    }
}

struct ColorTheme: Codable, Identifiable, Equatable, Sendable {
    var id = UUID()
    var name: String
    var palette: Palette
    var badge: RGB?

    func apply(to design: inout SignDesign) {
        design.palette = palette
        if let badge { design.mapNumbers { $0.color = badge } }
    }
}

struct SizePreset: Codable, Identifiable, Equatable, Sendable {
    var id = UUID()
    var name: String
    var size: SignSize
}

struct Presets: Codable, Equatable, Sendable {
    var looks: [LookPreset] = []
    var themes: [ColorTheme] = []
    var colors: [RGB] = []
    var sizes: [SizePreset] = []
}

struct SheetItem: Codable, Identifiable, Equatable, Sendable {
    var id = UUID()
    var title: String
    var design: SignDesign
    var count = 1
}

struct PrintSheet: Codable, Equatable, Sendable {
    var items: [SheetItem] = []
    var layout = SignExporter.SheetLayout()

    var total: Int { items.reduce(0) { $0 + $1.count } }
    var designs: [SignDesign] { items.flatMap { Array(repeating: $0.design, count: $0.count) } }
}

/// Everything the person keeps, as JSON files in one folder. Unreadable files are left alone.
@Observable @MainActor final class Library {
    let folder: URL
    private(set) var signs: [SavedSign] = []
    var presets = Presets() { didSet { if presets != oldValue { save(presets, "presets.json") } } }
    var sheet = PrintSheet() { didSet { if sheet != oldValue { save(sheet, "sheet.json") } } }
    /// Shown once in the window when something couldn't be read or written.
    var problem: String?

    @ObservationIgnored private var unreadable: Set<String> = []
    @ObservationIgnored private var pending: [String: Data] = [:]
    @ObservationIgnored private var writer: Task<Void, Never>?

    static var standardFolder: URL {
        URL.applicationSupportDirectory.appending(path: "Ekimei Studio", directoryHint: .isDirectory)
    }

    init(folder: URL) {
        self.folder = folder
        let signFolder = folder.appending(path: "signs")
        let files = (try? FileManager.default.contentsOfDirectory(at: signFolder, includingPropertiesForKeys: nil)) ?? []
        var skipped = 0
        for file in files where file.pathExtension == "json" {
            if let data = try? Data(contentsOf: file), let sign = try? Self.decoder.decode(SavedSign.self, from: data) { signs.append(sign) } else { skipped += 1 }
        }
        sortSigns()
        if let p: Presets = load("presets.json") { presets = p }
        if let s: PrintSheet = load("sheet.json") { sheet = s }
        skipped += unreadable.count
        if skipped > 0 { problem = skipped == 1 ? "One saved file couldn't be read. It was left where it is." : "\(skipped) saved files couldn't be read. They were left where they are." }
        pending = [:]  // didSet doesn't run in init, but be sure nothing just loaded is written back
    }

    // MARK: Signs

    func store(_ sign: SavedSign) {
        if let i = signs.firstIndex(where: { $0.id == sign.id }) { signs[i] = sign } else { signs.append(sign) }
        sortSigns()
        save(sign, "signs/\(sign.id.uuidString).json")
        flush()
    }

    func remove(_ id: UUID) {
        signs.removeAll { $0.id == id }
        let name = "signs/\(id.uuidString).json"
        pending[name] = nil
        try? FileManager.default.removeItem(at: folder.appending(path: name))
    }

    private func sortSigns() { signs.sort { $0.created > $1.created } }

    // MARK: Files

    private static let decoder = { let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d }()
    private static let encoder = {
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = [.prettyPrinted, .sortedKeys]; return e
    }()

    func load<T: Decodable>(_ name: String) -> T? {
        guard let data = try? Data(contentsOf: folder.appending(path: name)) else { return nil }
        if let value = try? Self.decoder.decode(T.self, from: data) { return value }
        unreadable.insert(name)
        return nil
    }

    /// Written shortly after, so dragging through colours doesn't hammer the disk.
    func save(_ value: some Encodable, _ name: String) {
        guard let data = try? Self.encoder.encode(value) else { return }
        pending[name] = data
        guard writer == nil else { return }
        writer = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            self?.flush()
        }
    }

    func flush() {
        writer?.cancel(); writer = nil
        for (name, data) in pending {
            let url = folder.appending(path: name)
            do {
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                if unreadable.remove(name) != nil {
                    // Keep the damaged file: someone may be able to rescue it.
                    let stamp = Int(Date().timeIntervalSince1970)
                    try FileManager.default.moveItem(at: url, to: url.deletingPathExtension().appendingPathExtension("unreadable-\(stamp).json"))
                }
                try data.write(to: url, options: .atomic)
            } catch {
                problem = "Your changes couldn't be saved: \(error.localizedDescription)"
            }
        }
        pending = [:]
    }
}

/// Small choices remembered between launches, in UserDefaults.
struct Settings: Codable, Equatable {
    var sizeChoice: SizeChoice = .magnet
    var magnetSize: SignSize = .magnet
    var longWidth = 120.0
    var customSize = SignSize(width: 60, height: 40, cornerRadius: 0)
    var fonts = SignFonts()
    var export = SignExporter.Options()
    var cutLine = false
    var sheetPerSign = true
    var byRegion = false
    var inspector = true
    var longVowels: [Int: Bool] = [:]  // by operator, only where the person chose
    var lockRatio = false
    var sizeByRatio = false
    var windowSize: CGSize?

    private static let key = "settings"
    static func load(_ defaults: UserDefaults?) -> Settings {
        defaults?.data(forKey: key).flatMap { try? JSONDecoder().decode(Settings.self, from: $0) } ?? Settings()
    }
    func store(_ defaults: UserDefaults?) {
        if let defaults, let data = try? JSONEncoder().encode(self) { defaults.set(data, forKey: Self.key) }
    }
}
