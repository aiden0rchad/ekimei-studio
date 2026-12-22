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

        if want("default") { try await shoot("default", wait: 2) }
        if want("shinjuku-yamanote") { station(1130208); try await shoot("shinjuku-yamanote") }
        if want("smallest-window") { try await shoot("smallest-window", size: CGSize(width: 1040, height: 640)) }
        if want("metro") { station(2800111); try await shoot("metro") }
        if want("search") { model.query = "shinj"; try await shoot("search"); model.query = "" }
        if want("search-empty") { model.query = "zzzz"; try await shoot("search-empty"); model.query = "" }
        station(100922)
        if want("prefecture") { model.settings.byRegion = true; model.go(to: .prefecture(18)); try await shoot("prefecture"); model.settings.byRegion = false }
        if want("gallery") { model.showsGallery = true; try await shoot("gallery", wait: 2); model.showsGallery = false; try await Task.sleep(for: .seconds(0.6)) }
        if want("custom") {
            model.startCustom(.tokyoMetro)
            model.edit("Edit") { $0.design.name.kanji = "San Francisco"; $0.design.left[0].name.kanji = "Millbrae"; $0.design.right[0].name.kanji = "Oakland" }
            try await shoot("custom", wait: 1.5)
        }
        station(100922)
        if want("export") { model.showsExport = true; try await shoot("export", wait: 1.2); model.showsExport = false; try await Task.sleep(for: .seconds(0.6)) }
        if want("long-jrwest") { model.setSizeChoice(.long); try await shoot("long-jrwest") }
        if want("long-shinjuku") { model.setSizeChoice(.long); station(1130208); try await shoot("long-shinjuku"); station(100922) }
        if want("print-sheet-empty") { model.go(to: .sheet); try await shoot("print-sheet-empty") }
        if want("print-sheet") || want("my-signs") {
            for (id, choice) in [(100922, SizeChoice.magnet), (1130208, .long), (2800111, .magnet), (9961806, .long), (2500101, .magnet), (1131211, .magnet)] {
                station(id); model.setSizeChoice(choice); model.addCurrentToSheet(); model.saveSign()
            }
            model.notice = nil
        }
        model.setSizeChoice(.magnet)
        if want("print-sheet") {
            let first = model.library.sheet.items[0].id
            model.editSheet("Quantity") { $0.items[0].count = 9; $0.items[2].count = 4 }
            model.selectedSheetItem = first
            model.go(to: .sheet); try await shoot("print-sheet", wait: 1.5)
        }
        if want("my-signs") { model.go(to: .mySigns); try await shoot("my-signs") }
        station(100922)
        if want("custom-size") {
            model.setSizeChoice(.custom); model.settings.sizeByRatio = true
            model.setSize(SizeMath.fit(ratio: 3.5, .width, 120, corner: 0).size)
            try await scrollInspector(window, to: 1); try await shoot("custom-size")
            model.setSizeChoice(.magnet)
        }
        if want("pink") {
            model.showsColorParts = true
            model.settings.inspector = false; try await Task.sleep(for: .seconds(0.6)); model.settings.inspector = true
            model.setMainColor(ColorSection.ready[0].color)
            try await Task.sleep(for: .seconds(0.6))
            try await scrollInspector(window, to: 0.62); try await shoot("pink")
            model.resetColors()
        }
        window.appearance = NSAppearance(named: .darkAqua)
        model.settings.inspector = false; try await Task.sleep(for: .seconds(0.6)); model.settings.inspector = true
        if want("dark") { try await shoot("dark", wait: 1.5) }
        if want("dark-shinjuku") { station(1130208); try await shoot("dark-shinjuku") }
        window.orderOut(nil)
    }

    /// The app's main view in a window nobody sees.
    static func stage(_ model: AppModel) -> StageWindow {
        let host = NSHostingController(rootView: AnyView(MainView(model: model).environment(\.controlActiveState, .key)))
        host.sceneBridgingOptions = [.toolbars, .title]
        let window = StageWindow(contentRect: NSRect(x: 0, y: 0, width: 1320, height: 820), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.toolbarStyle = .unified
        window.contentViewController = host
        window.appearance = NSAppearance(named: .aqua)
        Backstage.hide(window)
        window.place(Placement.standard)
        window.orderFrontRegardless()
        return window
    }

    /// Scrolls the rightmost scroll view, as a fraction of its length.
    private static func scrollInspector(_ window: NSWindow, to fraction: Double) async throws {
        try await Task.sleep(for: .seconds(0.4))
        func all(_ v: NSView) -> [NSScrollView] { (v as? NSScrollView).map { [$0] } ?? v.subviews.flatMap(all) }
        guard let root = window.contentView, let scroll = all(root).max(by: { $0.convert($0.bounds, to: nil).minX < $1.convert($1.bounds, to: nil).minX }),
              let document = scroll.documentView else { return }
        for _ in 0..<3 {
            let y = max(0, document.frame.height - scroll.contentView.bounds.height) * fraction
            scroll.contentView.scroll(to: NSPoint(x: 0, y: document.isFlipped ? y : document.frame.height - scroll.contentView.bounds.height - y))
            scroll.reflectScrolledClipView(scroll.contentView)
            try await Task.sleep(for: .seconds(0.2))
        }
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
