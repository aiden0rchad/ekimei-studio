import AppKit
import SignKit
import StationKit
import SwiftUI

/// Debug aid: walks the app through its main states in a window behind the desktop picture and writes a picture of each.
/// Uses a throwaway library and no saved settings.
@MainActor enum SnapshotRunner {
    /// Behind the desktop, but drawn as if it were the active window.
    final class StageWindow: NSWindow {
        override var isKeyWindow: Bool { true }
        override var isMainWindow: Bool { true }
        // AppKit asks these private questions when it picks active or greyed-out drawing.
        @objc func _hasActiveAppearance() -> Bool { true }
        @objc func _hasActiveAppearanceIgnoringKeyFocus() -> Bool { true }
        @objc func _hasKeyAppearance() -> Bool { true }
        @objc func _hasMainAppearance() -> Bool { true }
        @objc func _hasActiveControls() -> Bool { true }
        override var canBecomeKey: Bool { true }
        // Sheets and popovers are windows of their own.
        override func beginSheet(_ sheet: NSWindow, completionHandler handler: ((NSApplication.ModalResponse) -> Void)? = nil) {
            Backstage.hide(sheet); super.beginSheet(sheet, completionHandler: handler); Backstage.hide(sheet)
        }
        override func addChildWindow(_ child: NSWindow, ordered place: NSWindow.OrderingMode) {
            Backstage.hide(child); super.addChildWindow(child, ordered: place); Backstage.hide(child)
        }
        func place(_ size: CGSize) {
            let sharpest = NSScreen.screens.max { $0.backingScaleFactor < $1.backingScaleFactor }
            setFrame(Placement.frame(in: sharpest?.visibleFrame ?? CGRect(origin: .zero, size: size), wanted: size, minimum: size), display: true)
        }
        override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
    }

    static func run(into folder: URL) {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        Backstage.watch()
        Task {
            do { try await walk(into: folder) } catch { print("Snapshot failed: \(error)"); exit(1) }
            print(Backstage.verdict)
            exit(Backstage.seen.isEmpty ? 0 : 1)
        }
        app.run()
    }

    private static func walk(into folder: URL) async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let temporary = FileManager.default.temporaryDirectory.appending(path: "ekimei-snapshot-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: temporary) }
        let catalog = try StationCatalog.bundled()
        let model = AppModel(catalog: catalog, library: Library(folder: temporary), defaults: nil)

        await model.loadMap()
        let window = stage(model)

        func shoot(_ name: String, wait: Double = 0.9, size: CGSize = CGSize(width: 1320, height: 820)) async throws {
            window.place(size)
            try await Task.sleep(for: .seconds(wait))
            window.displayIfNeeded()
            // The window server sometimes has no picture for a moment.
            for _ in 0..<10 where grab(window) == nil { try await Task.sleep(for: .seconds(0.3)) }
            if grab(window) == nil { print("\(name): drawn without toolbar materials") }
            guard let image = picture(of: window) else { throw CocoaError(.fileWriteUnknown) }
            try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: folder.appending(path: "\(name).png"))
            print("\(name): \(image.width) x \(image.height), “\(window.title)”")
        }
        func want(_ name: String) -> Bool {
            guard let i = CommandLine.arguments.firstIndex(of: "--only"), CommandLine.arguments.indices.contains(i + 1) else { return true }
            return CommandLine.arguments[i + 1].split(separator: ",").contains(Substring(name))
        }
        func station(_ id: Int) { model.select(id: id) }

        // Every state sets up what it needs, so any of them can be taken alone.
        if want("map-country") { try await shoot("map-country", wait: 2) }
        func on(_ step: Step, _ id: Int = 100922) { station(id); model.show(step) }
        if want("station-line") { on(.station, 1130208); model.finder = .line; try await shoot("station-line", wait: 2) }
        if want("station-fukui") { on(.station, 2800111); station(100922); model.finder = .line; try await shoot("station-fukui", wait: 2) }
        if want("station-railways") { on(.station, 2800111); model.finder = .railways; try await shoot("station-railways", wait: 1.6) }
        if want("map-region") { model.showMap(.prefecture(26)); try await shoot("map-kyoto", wait: 1.8) }
        if want("map-prefecture") { on(.station, 1130208); model.showMap(.prefecture(13)); try await shoot("map-prefecture", wait: 1.8) }
        if want("map-city") { on(.station, 1130208); model.showMap(.city(13104)); try await shoot("map-city", wait: 1.8) }
        if want("map-hover"), let world = model.world {
            func hover(_ level: MapLevel, _ at: CGPoint) async throws {
                model.showMap(level); try await Task.sleep(for: .seconds(1.6))
                if let v = mapInput(in: window), let c = JapanMap.camera(level, world, v.bounds.size) { v.input?.moved(c.screen(at, v.bounds.size)) }
            }
            try await hover(.country, world.prefecture(1)!.label); try await shoot("hover-country")
            try await hover(.prefecture(26), world.cities[26100]!.label); try await shoot("hover-prefecture")
        }
        if want("map-okinawa") { model.showMap(.prefecture(47)); try await shoot("map-okinawa", wait: 1.8) }
        for (name, id) in [("rail-shibuya", 1130205), ("rail-fukui", 100922), ("rail-ginza", 2800111), ("rail-umeda", 9961810), ("rail-shinjuku", 1130208), ("rail-otaru", 1110315)] where want(name) {
            on(.station, id); model.finder = .line; try await shoot(name, wait: 2.5)
        }
        if want("search") { on(.station); model.query = "shinj"; try await shoot("search"); model.query = "zzzz"; try await shoot("search-empty"); model.query = "" }
        if want("words") { on(.words); try await shoot("words") }
        if want("words-shinjuku") { on(.words, 1130208); try await shoot("words-shinjuku") }
        if want("words-own") {
            model.startCustom(.tokyoMetro)
            model.edit("Edit") { $0.design.name.kanji = "San Francisco"; $0.design.left[0].name.kanji = "Millbrae"; $0.design.right[0].name.kanji = "Oakland" }
            try await shoot("words-own"); model.show(.look); try await shoot("look-own", wait: 2)
            model.show(.station); model.finder = .line; try await shoot("station-own")
        }
        if want("look") { on(.look); model.lookTab = .style; try await shoot("look", wait: 2) }
        if want("look-colour") { on(.look); model.lookTab = .colour; model.setMainColor(ColorControls.ready[0].color); try await shoot("look-colour"); model.revert() }
        if want("look-type") { on(.look, 2800111); model.lookTab = .type; try await shoot("look-type", wait: 1.2) }
        if want("size") { on(.size); try await shoot("size") }
        if want("size-long") { on(.size, 1130208); model.setSizeChoice(.long); try await shoot("size-long"); model.setSizeChoice(.magnet) }
        if want("size-custom") {
            on(.size); model.setSizeChoice(.custom); model.settings.sizeByRatio = true
            model.setSize(SizeMath.fit(ratio: 3.5, .width, 180, corner: 0).size)
            try await shoot("size-custom"); model.setSizeChoice(.magnet)
        }
        if want("print") { on(.print); try await shoot("print"); model.asPrinted = true; try await shoot("print-file"); model.asPrinted = false }
        if want("sheet-empty") { model.editSheet("t") { $0.items = [] }; model.go(to: .sheet); try await shoot("sheet-empty") }
        if want("signs-empty") { model.go(to: .mySigns); try await shoot("signs-empty") }
        if want("sheet") || want("signs") {
            for (id, choice) in [(100922, SizeChoice.magnet), (1130208, .long), (2800111, .magnet), (9961806, .long), (2500101, .magnet), (1131211, .magnet)] {
                station(id); model.setSizeChoice(choice); model.addCurrentToSheet(); model.saveSign()
            }
            model.setSizeChoice(.magnet)
            model.editSheet("Quantity") { $0.items[0].count = 9; $0.items[2].count = 4 }
            model.go(to: .sheet); try await shoot("sheet", wait: 1.5)
            model.go(to: .mySigns); model.notice = Notice(text: "Exported", reveal: [folder]); try await shoot("signs"); model.notice = nil
        }
        if want("smallest") {
            let small = CGSize(width: 1040, height: 640)
            on(.station, 1130208); model.finder = .famous; try await shoot("smallest-station", wait: 1.6, size: small)
            for step in Step.allCases.dropFirst() { model.show(step); try await shoot("smallest-\(step.name.lowercased())", size: small) }
        }
        if want("dark") {
            window.appearance = NSAppearance(named: .darkAqua)
            on(.station, 1130208); model.finder = .line; try await shoot("dark-station", wait: 2)
            on(.words); try await shoot("dark-words"); model.show(.look); model.lookTab = .colour; try await shoot("dark-look"); model.show(.size); try await shoot("dark-size")
        }
        window.orderOut(nil)
    }

    /// The map's own view, which takes the mouse.
    static func mapInput(in window: NSWindow) -> MapInput.View? {
        func find(_ v: NSView) -> MapInput.View? { v as? MapInput.View ?? v.subviews.lazy.compactMap(find).first }
        return window.contentView.flatMap(find)
    }

    /// The app's main view in a window nobody sees.
    static func stage(_ model: AppModel) -> StageWindow {
        let host = NSHostingController(rootView: AnyView(MainView(model: model).environment(\.controlActiveState, .key)))
        let window = StageWindow(contentRect: NSRect(x: 0, y: 0, width: 1320, height: 820), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.contentViewController = host
        window.appearance = NSAppearance(named: .aqua)
        Backstage.hide(window)
        window.place(Placement.standard)
        window.orderFrontRegardless()
        return window
    }

    /// The window server's own picture, which has toolbars and materials; plain view drawing if that isn't available.
    private static func picture(of window: NSWindow) -> CGImage? {
        guard let base = grab(window) ?? cached(window) else { return nil }
        let sheet = window.attachedSheet, top = sheet.flatMap { grab($0) ?? cached($0) }
        let k = Double(base.width) / window.frame.width
        guard let c = CGContext(data: nil, width: base.width, height: base.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return base }
        c.draw(base, in: CGRect(x: 0, y: 0, width: base.width, height: base.height))
        guard let sheet, let top else { return c.makeImage() }
        let w = Double(top.width) * k / (Double(top.width) / sheet.frame.width), h = Double(top.height) * k / (Double(top.width) / sheet.frame.width)
        c.draw(top, in: CGRect(x: (sheet.frame.midX - window.frame.minX) * k - w / 2, y: (sheet.frame.midY - window.frame.minY) * k - h / 2, width: w, height: h))
        return c.makeImage()
    }

    private static func grab(_ window: NSWindow) -> CGImage? {
        typealias Grab = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        guard window.windowNumber > 0, let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage") else { return nil }
        let call = unsafeBitCast(symbol, to: Grab.self)
        // Only this window, without its shadow, at full resolution.
        guard let image = call(.null, 1 << 3, UInt32(window.windowNumber), 1 << 0 | 1 << 3)?.takeRetainedValue(), image.width > 100 else { return nil }
        return image
    }

    private static func cached(_ window: NSWindow) -> CGImage? {
        guard let view = window.contentView?.superview ?? window.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return nil }
        view.cacheDisplay(in: view.bounds, to: rep)
        return rep.cgImage
    }
}
