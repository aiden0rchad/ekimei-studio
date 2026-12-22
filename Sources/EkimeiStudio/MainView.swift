import SignKit
import StationKit
import SwiftUI

struct MainView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            RouteHeader(model: model).zIndex(1)
            Group {
                switch model.place {
                case .mySigns: MySignsPage(model: model)
                case .sheet: SheetPage(model: model)
                default: wizard
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .bottom) {
                if let notice = model.notice {
                    NoticeView(model: model, notice: notice).padding(.bottom, 22)
                        .padding(.trailing, model.place == .mySigns ? 0 : StepPanel<EmptyView, EmptyView>.width)  // over the stage, not the panel
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.snappy(duration: 0.25), value: model.notice)
        }
        .background(Color.stage)
        .background(WindowTitle(title: model.windowTitle))
        .ignoresSafeArea(edges: .top)
        .alert("Some files need attention", isPresented: Binding { model.library.problem != nil } set: { if !$0 { model.library.problem = nil } }) {
            Button("OK") {}
        } message: { Text(model.library.problem ?? "") }
        .frame(minWidth: Placement.minimum.width, minHeight: 640)
    }

    private var wizard: some View {
        HStack(spacing: 0) {
            Group {
                switch model.step {
                case .station: StationStage(model: model)
                case .words, .look: SignStage(model: model)
                case .size: SizeStage(model: model)
                case .print: PrintStage(model: model)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Group {
                switch model.step {
                case .station: StationPanel(model: model)
                case .words: WordsPanel(model: model)
                case .look: LookPanel(model: model)
                case .size: SizePanel(model: model)
                case .print: PrintPanel(model: model)
                }
            }
        }
    }
}

/// The window has no visible title, but the Window menu and VoiceOver still read it.
private struct WindowTitle: NSViewRepresentable {
    var title: String

    final class View: NSView {
        var title = ""
        override func viewDidMoveToWindow() { apply() }
        func apply() {
            Task { [weak self] in
                guard let self, let window, window.title != title else { return }
                window.title = title
            }
        }
    }
    func makeNSView(context: Context) -> View { View() }
    func updateNSView(_ view: View, context: Context) { view.title = title; view.apply() }
}

/// "Exported  Show in Finder", gone after a few seconds.
private struct NoticeView: View {
    var model: AppModel
    var notice: Notice

    var body: some View {
        HStack(spacing: 14) {
            Text(notice.text).fontWeight(.semibold).lineLimit(2)
            if !notice.reveal.isEmpty {
                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting(notice.reveal) }.buttonStyle(.plain).underline()
            }
        }
        .foregroundStyle(Color.onOval)
        .padding(.horizontal, 16).frame(minHeight: 38)
        .background(Color.oval, in: .rect(cornerRadius: 9))
        .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
        .task(id: notice.id) {
            AccessibilityNotification.Announcement(notice.text).post()
            try? await Task.sleep(for: .seconds(notice.reveal.isEmpty ? 3 : 10))
            if !Task.isCancelled, model.notice?.id == notice.id { model.notice = nil }
        }
    }
}
