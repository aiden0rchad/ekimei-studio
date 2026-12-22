import AppKit
import os
import SwiftUI

/// Runs from a copy of the app under another bundle identifier, so the person's preferences are neither read nor written.
/// `--launch-check <dir>`: starts the real app several times, invisibly, and reports where its window opens.
@MainActor enum LaunchCheck {
    static let identifier = "com.ekimeistudio.launchcheck"
    static let poison = "-9000 -9000 1320 820 0 0 5120 1410 "

    static func run(into folder: URL) -> Never {
        var lines: [String] = [], good = true
        func tool(_ path: String, _ arguments: [String]) {
            let p = Process(); p.executableURL = URL(filePath: path); p.arguments = arguments; p.standardError = FileHandle.nullDevice
            try? p.run(); p.waitUntilExit()
        }
        guard Bundle.main.bundlePath.hasSuffix(".app") else { print("--launch-check needs the packaged app: run scripts/make_app.sh first"); exit(2) }
        let home = FileManager.default.temporaryDirectory.appending(path: "ekimei-launch-\(UUID().uuidString)", directoryHint: .isDirectory)
        let copy = home.appending(path: "Check.app")
        do {
            try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: Bundle.main.bundleURL, to: copy)
        } catch { print("\(error)"); exit(2) }
        tool("/usr/libexec/PlistBuddy", ["-c", "Set :CFBundleIdentifier \(identifier)", copy.appending(path: "Contents/Info.plist").path])
        tool("/usr/bin/codesign", ["--force", "--sign", "-", copy.path])
        func clear() { UserDefaults.standard.removePersistentDomain(forName: identifier) }
        // One pointer position for all, as the window opens on the pointer's screen.
        var pointer = NSEvent.mouseLocation
        func launch(_ what: String, _ extra: [String] = []) -> String {
            let p = Process(), out = home.appending(path: "report.txt")
            try? FileManager.default.removeItem(at: out)
            p.executableURL = copy.appending(path: "Contents/MacOS/EkimeiStudio")
            p.arguments = ["--launch-probe", home.path, "--pointer", NSStringFromPoint(pointer)] + extra
            do { try p.run(); p.waitUntilExit() } catch { return "\(error)" }
            let report = (try? String(contentsOf: out, encoding: .utf8)) ?? "no report (exit \(p.terminationStatus))"
            let parts = report.components(separatedBy: "\n")
            lines.append("\(what): \(parts[0])")
            if !report.contains("[ok]") { good = false; lines += parts.dropFirst() }
            else if what == "launch 1" { lines += parts.dropFirst() }
            return parts[0]
        }
        clear()
        let frames = (1...5).map { launch("launch \($0)") }
        let same = Set(frames).count == 1
        lines.append(same ? "ok   five launches, one frame" : "FAIL the window moved between launches")
        let poisoned = launch("poisoned NSWindow Frame main", ["--poison"])
        lines.append(poisoned == frames[0] ? "ok   ignores a saved position" : "FAIL a saved position moved the window")
        clear()
        for (i, screen) in NSScreen.screens.enumerated() {
            pointer = CGPoint(x: screen.frame.midX, y: screen.frame.midY)
            _ = launch("opened from screen \(i + 1)")
        }
        _ = launch("saved size 100000 x 100000", ["--size", "100000"])
        clear()
        _ = launch("resized to 1400 x 750 and moved", ["--resize"])
        let kept = launch("launch after that")
        clear()
        try? FileManager.default.removeItem(at: home)
        good = good && same && poisoned == frames[0]
        lines.append(kept.contains("{1400, 750}") ? "ok   keeps the size, not the position" : "FAIL the size wasn't kept")
        good = good && kept.contains("{1400, 750}")
        lines.append(good ? "All launch checks passed" : "Launch checks FAILED")
        let text = lines.joined(separator: "\n")
        print(text)
        try? text.write(to: folder.appending(path: "launch.txt"), atomically: true, encoding: .utf8)
        exit(good ? 0 : 1)
    }
}

/// One of those starts: the ordinary app, except that its window is transparent and behind the desktop picture.
@MainActor enum LaunchProbe {
    static let home = folder(after: "--launch-probe")
    static var isActive: Bool { home != nil }
    static let pointer: CGPoint? = arguments.firstIndex(of: "--pointer").map { NSPointFromString(arguments[$0 + 1]) }
    private static var events: [String] = []
    /// Frames the window server had on screen, in order.
    private static var shown: [CGRect] = []
    private static var shownBefore = false

    static func prepare() {
        guard isActive else { return }
        // Never go on with the person's own preferences.
        guard Bundle.main.bundleIdentifier == LaunchCheck.identifier else { print("only for --launch-check"); exit(2) }
        if arguments.contains("--poison") { UserDefaults.standard.set(LaunchCheck.poison, forKey: "NSWindow Frame main") }
        if let i = arguments.firstIndex(of: "--size"), let n = Double(arguments[i + 1]) {
            var s = Settings(); s.windowSize = CGSize(width: n, height: n); s.store(.standard)
        }
    }

    static func hide(_ window: NSWindow) {
        shownBefore = Backstage.server(window) != nil
        window.alphaValue = 0; Backstage.hide(window); note("attached")
    }

    static func watch() {
        NSApp.setActivationPolicy(.accessory)  // no Dock icon, never in front
        Backstage.watch()
        Task {
            for _ in 0..<500 { note("frame"); try? await Task.sleep(for: .milliseconds(4)) }
            finish()
        }
    }

    private static func note(_ what: String) {
        guard let w = WindowKeeper.shared.window else { return }
        if let f = Backstage.server(w), f != shown.last { shown.append(f) }
        let line = "\(NSStringFromRect(w.frame)) \(w.isVisible ? "visible" : "not shown yet") level \(w.level.rawValue)"
        if events.last?.hasSuffix(line) != true { events.append("  \(what): \(line)") }
    }

    private static func finish() {
        let w = WindowKeeper.shared.window
        let visible = w?.screen?.visibleFrame ?? .zero, f = w?.frame ?? .zero
        let inside = visible.contains(f), centred = abs(f.midX - visible.midX) <= 1 && abs(f.midY - visible.midY) <= 1
        let steady = !shownBefore && shown.count == 1 && shown[0].size == f.size && shown[0].minX == f.minX, saved = UserDefaults.standard.string(forKey: "NSWindow Frame main")
        let ok = inside && centred && steady && saved == nil && w?.minSize.width ?? 0 <= Placement.minimum.width && Backstage.seen.isEmpty
        // A display goes away: the window is out of reach until the keeper hears of it.
        var back = true
        if let w {
            w.setFrame(f.offsetBy(dx: -9000, dy: -9000), display: false)
            let away = !Placement.isReachable(w.frame, on: NSScreen.screens.map(\.visibleFrame))
            NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: NSApp)
            back = !away || Placement.isReachable(w.frame, on: NSScreen.screens.map(\.visibleFrame))
            events.append("  \(back ? "ok  " : "FAIL") moved off every screen (\(away)), then brought back to \(NSStringFromRect(w.frame))")
        }
        if arguments.contains("--resize"), let w {
            w.setFrame(NSRect(x: visible.minX + 30, y: visible.minY + 30, width: 1400, height: 750), display: false)
            NotificationCenter.default.post(name: NSWindow.didEndLiveResizeNotification, object: w)
        }
        let menus = NSApp.mainMenu?.items.map { m in "  \(m.title): " + (m.submenu?.items.map(\.title).filter { !$0.isEmpty }.joined(separator: " | ") ?? "") } ?? []
        let report = ["\(NSStringFromRect(f)) in \(NSStringFromRect(visible)) \(ok && back ? "[ok]" : "[FAIL]") inside \(inside), centred \(centred), no jump \(steady), position saved \(saved ?? "no")",
                      "  “\(w?.title ?? "no window")”, station \(AppDelegate.model?.station?.name.kanji ?? "none"), minimum \(w.map { "\($0.minSize) content \($0.contentMinSize)" } ?? ""), \(Backstage.verdict)", "  on screen, from the top left: \(shown)\(shownBefore ? ", shown before the keeper had it" : "")"] + events + menus
        try? report.joined(separator: "\n").write(to: home!.appending(path: "report.txt"), atomically: true, encoding: .utf8)
        exit(0)
    }
}

/// Test windows live behind the desktop picture, where the window server still draws them in full.
@MainActor enum Backstage {
    static func hide(_ window: NSWindow) {
        window.level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopWindow)) - 1)
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.stationary, .ignoresCycle, .canJoinAllSpaces]
    }

    /// The window's frame as the window server has it on screen, from the top left; nil if it isn't on screen.
    static func server(_ window: NSWindow) -> CGRect? {
        guard window.windowNumber > 0, let w = (CGWindowListCopyWindowInfo(.optionIncludingWindow, CGWindowID(window.windowNumber)) as? [[String: Any]])?.first,
              w[kCGWindowIsOnscreen as String] as? Bool == true, let bounds = w[kCGWindowBounds as String] as? NSDictionary else { return nil }
        return CGRect(dictionaryRepresentation: bounds)
    }

    /// Windows of this process that came up in front of the desktop, and how often we looked.
    private static let watching = OSAllocatedUnfairLock(initialState: (seen: Set<String>(), behind: Set<Int>(), looks: 0))
    static var seen: Set<String> { watching.withLock { $0.seen } }
    static var verdict: String {
        let (seen, behind, looks) = watching.withLock { $0 }
        return "\(seen.isEmpty ? "ok   no window in front of the desktop" : "FAIL windows in front of the desktop: \(seen.sorted())") (\(looks) looks, \(behind.count) window\(behind.count == 1 ? "" : "s") behind it)"
    }

    /// Looks every few milliseconds, also while the main thread is busy.
    static func watch() {
        let watching = watching
        Thread.detachNewThread {
            while true {
                autoreleasepool {
                    let mine = (CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []).filter { $0[kCGWindowOwnerPID as String] as? Int32 == getpid() }
                    let front = mine.filter { ($0[kCGWindowLayer as String] as? Int ?? 0) >= 0 }.map { "layer \($0[kCGWindowLayer as String] ?? "?") \($0[kCGWindowBounds as String] ?? "")" }
                    let numbers = mine.filter { ($0[kCGWindowLayer as String] as? Int ?? 0) < 0 }.compactMap { $0[kCGWindowNumber as String] as? Int }
                    watching.withLock { $0.behind.formUnion(numbers); $0.seen.formUnion(front); $0.looks += 1 }
                }
                usleep(5000)
            }
        }
    }
}
