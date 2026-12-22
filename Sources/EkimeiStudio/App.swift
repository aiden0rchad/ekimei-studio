import AppKit
import SignKit
import StationKit
import SwiftUI

struct EkimeiStudioApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var launch = Launch.start()

    var body: some Scene {
        Window("Ekimei Studio", id: "main") {
            switch launch {
            case let .ready(model): MainView(model: model).background(WindowKeeping())
            case let .failed(message):
                ContentUnavailableView("The station database couldn't be opened", systemImage: "exclamationmark.triangle", description: Text(message))
                    .frame(minWidth: 600, minHeight: 400)
            }
        }
        .defaultSize(Placement.standard)
        .defaultWindowPlacement { _, _ in
            // The window exists by now but isn't shown: the last moment to take charge of its frame.
            if let window = NSApp.windows.first(where: { $0.identifier?.rawValue == "main" }) { WindowKeeper.shared.attach(window) }
            return WindowPlacement(.center, size: WindowKeeper.openingFrame(wanted: launch.model?.settings.windowSize).size)
        }
        .restorationBehavior(.disabled)
        .windowResizability(.contentMinSize)
        .commands { AppCommands(model: launch.model) }
    }
}

@MainActor enum Launch {
    case ready(AppModel)
    case failed(String)

    var model: AppModel? { if case let .ready(m) = self { m } else { nil } }

    static func start() -> Launch {
        do {
            let own = LaunchProbe.home?.appending(path: "library")
            let model = AppModel(catalog: try StationCatalog.bundled(), library: Library(folder: own ?? Library.standardFolder), defaults: .standard)
            AppDelegate.model = model
            return .ready(model)
        } catch { return .failed(error.localizedDescription) }
    }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    static weak var model: AppModel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // `swift run` starts a bare executable, which has no Dock icon or menu bar by default.
        if Bundle.main.bundleIdentifier == nil, !LaunchProbe.isActive { NSApp.setActivationPolicy(.regular); NSApp.activate() }
        NSWindow.allowsAutomaticWindowTabbing = false
    }
    func applicationWillFinishLaunching(_ notification: Notification) {
        if LaunchProbe.isActive { LaunchProbe.watch() }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        WindowKeeper.shared.bringBack()
        return true
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationWillTerminate(_ notification: Notification) { Self.model?.flush() }
}

struct AppCommands: Commands {
    var model: AppModel?

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New custom sign…") { model?.showsGallery = true }.keyboardShortcut("n")
            Divider()
            Button("Save to My signs") { model?.saveSign() }.keyboardShortcut("s").disabled(onSheet)
            Button("Add to print sheet") { model?.addCurrentToSheet() }.keyboardShortcut("a", modifiers: [.command, .shift]).disabled(onSheet)
            Divider()
            Button("Export…") { model?.showsExport = true }.keyboardShortcut("e").disabled(onSheet && model?.library.sheet.items.isEmpty != false)
        }
        CommandGroup(replacing: .help) {}
        SidebarCommands()
        CommandGroup(replacing: .undoRedo) {
            // One undo history for the sign, text fields included.
            let manager = model?.undoCount == nil ? nil : model?.undoManager
            Button(manager?.undoMenuItemTitle ?? "Undo") { undo(redo: false) }.keyboardShortcut("z")
            Button(manager?.redoMenuItemTitle ?? "Redo") { undo(redo: true) }.keyboardShortcut("z", modifiers: [.command, .shift])
        }
        CommandGroup(after: .textEditing) {
            Button("Find station") { model?.searchRequest += 1 }.keyboardShortcut("f")
        }
        CommandGroup(after: .sidebar) {
            Button("Show or hide inspector") { model?.settings.inspector.toggle() }.keyboardShortcut("i", modifiers: [.command, .option])
        }
        CommandMenu("Sign") {
            Button("Swap directions") { model?.swapDirections() }.keyboardShortcut("f", modifiers: [.command, .shift]).disabled(onSheet)
            Button("Revert to original") { model?.revert() }.disabled(onSheet || model?.doc.isEdited != true)
            Divider()
            Button("Go to station on the left") { move(.left) }.keyboardShortcut(.leftArrow).disabled(onSheet)
            Button("Go to station on the right") { move(.right) }.keyboardShortcut(.rightArrow).disabled(onSheet)
            Divider()
            Button(model?.asPrinted == true ? "Show front" : "Show as printed") { model?.asPrinted.toggle() }.keyboardShortcut("m", modifiers: [.command, .shift])
        }
    }

    private var onSheet: Bool { model?.place == .sheet || model == nil }

    /// In a text field, Command-arrow still jumps to the start or end of the text.
    private func move(_ side: SignSide) {
        if let editor = NSApp.keyWindow?.firstResponder as? NSTextView {
            if side == .left { editor.moveToLeftEndOfLine(nil) } else { editor.moveToRightEndOfLine(nil) }
        } else { model?.move(side) }
    }

    private func undo(redo: Bool) {
        if let editor = NSApp.keyWindow?.firstResponder as? NSTextView, editor.delegate is NSSearchField, let own = editor.undoManager {
            if redo, own.canRedo { own.redo() } else if !redo, own.canUndo { own.undo() }
            return
        }
        redo ? model?.redo() : model?.undo()
    }
}
