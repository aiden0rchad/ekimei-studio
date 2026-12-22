import AppKit
import SwiftUI

/// Where the main window goes. Plain geometry, so the self-test can try any screen.
enum Placement {
    static let standard = CGSize(width: 1320, height: 820)
    /// The view's 1040 x 640 plus the toolbar.
    static let minimum = CGSize(width: 1040, height: 692)

    /// Centred in the screen's visible part, made smaller if need be, never below the minimum. If even that is too big, the title bar and left edge win.
    static func frame(in visible: CGRect, wanted: CGSize?, minimum: CGSize = minimum, margin: CGFloat = 20) -> CGRect {
        func fit(_ value: CGFloat?, _ standard: CGFloat, _ low: CGFloat, _ room: CGFloat) -> CGFloat {
            let v = value.flatMap { $0.isFinite && $0 > 0 ? $0 : nil } ?? standard
            return max(low, min(v, room - 2 * margin)).rounded(.down)
        }
        let w = fit(wanted?.width, standard.width, minimum.width, visible.width), h = fit(wanted?.height, standard.height, minimum.height, visible.height)
        return CGRect(x: max(visible.minX, (visible.midX - w / 2).rounded()), y: min(visible.maxY - h, (visible.midY - h / 2).rounded()), width: w, height: h)
    }

    /// The display with the most room; the first (the main one) if several are equal.
    static func biggest(of screens: [CGRect]) -> Int? {
        screens.indices.max { (screens[$0].width * screens[$0].height, -$0) < (screens[$1].width * screens[$1].height, -$1) }
    }

    /// Whether enough of the title bar is on a screen to drag the window by.
    static func isReachable(_ frame: CGRect, on screens: [CGRect]) -> Bool {
        let bar = CGRect(x: frame.minX, y: frame.maxY - 28, width: frame.width, height: 28)
        return screens.contains { let part = $0.intersection(bar); return part.width >= 200 && part.height >= 20 }
    }

    /// Sizes from full screen or zoom are the screen's, not the person's.
    static func isWorthKeeping(_ size: CGSize, fullScreen: Bool, zoomed: Bool) -> Bool {
        !fullScreen && !zoomed && size.width >= minimum.width && size.height >= minimum.height
    }
}

/// Opens the main window centred at the size last used, and brings it back if its screen goes away.
@MainActor final class WindowKeeper {
    static let shared = WindowKeeper()
    private(set) weak var window: NSWindow?
    private var observers: [any NSObjectProtocol] = []
    /// Before the window is first shown SwiftUI may still move it; this frame wins.
    private var opening: CGRect?

    /// Always the biggest display that is connected, wherever the app was opened from.
    static var screen: NSScreen? {
        let all = NSScreen.screens
        return Placement.biggest(of: all.map(\.frame)).map { all[$0] }
    }

    static func openingFrame(wanted: CGSize?) -> CGRect { Placement.frame(in: screen?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 800), wanted: wanted) }

    func attach(_ window: NSWindow) {
        guard self.window !== window else { return }
        observers.forEach(NotificationCenter.default.removeObserver); observers = []
        self.window = window
        if LaunchProbe.isActive { LaunchProbe.hide(window) }
        forgetSavedFrame()
        opening = Self.openingFrame(wanted: AppDelegate.model?.settings.windowSize)
        place()
        for name in [NSWindow.didMoveNotification, NSWindow.didResizeNotification] {
            observe(name, window) { $0.place() }
        }
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            self?.opening = nil
            self?.forgetSavedFrame()
        }
        observe(NSWindow.didEndLiveResizeNotification, window) { $0.keepSize() }
        observe(NSApplication.didChangeScreenParametersNotification, nil) { $0.bringBack() }
    }

    /// If the title bar can't be reached, centre the window again.
    func bringBack() {
        guard let window, !window.styleMask.contains(.fullScreen), !Placement.isReachable(window.frame, on: NSScreen.screens.map(\.visibleFrame)) else { return }
        window.setFrame(Self.openingFrame(wanted: window.frame.size), display: true)
    }

    private func observe(_ name: Notification.Name, _ object: AnyObject?, _ work: @escaping @MainActor (WindowKeeper) -> Void) {
        observers.append(NotificationCenter.default.addObserver(forName: name, object: object, queue: nil) { [weak self] _ in
            MainActor.assumeIsolated { if let self { work(self) } }
        })
    }

    private func place() {
        guard let window, let opening, window.frame != opening else { return }
        window.setFrame(opening, display: false)
    }

    /// SwiftUI names the window "main", and AppKit then saves and restores its position under that name.
    private func forgetSavedFrame() {
        window?.isRestorable = false
        window?.setFrameAutosaveName("")
        UserDefaults.standard.removeObject(forKey: "NSWindow Frame main")
    }

    private func keepSize() {
        guard let window, Placement.isWorthKeeping(window.frame.size, fullScreen: window.styleMask.contains(.fullScreen), zoomed: window.isZoomed) else { return }
        AppDelegate.model?.settings.windowSize = window.frame.size
    }
}

/// In case the placement closure wasn't asked: hands the scene's window to the keeper when the content goes in.
struct WindowKeeping: NSViewRepresentable {
    final class View: NSView {
        override func viewDidMoveToWindow() { if let window { WindowKeeper.shared.attach(window) } }
    }
    func makeNSView(context: Context) -> View { View() }
    func updateNSView(_ view: View, context: Context) {}
}
