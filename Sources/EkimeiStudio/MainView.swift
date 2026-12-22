import SignKit
import StationKit
import SwiftUI

struct MainView: View {
    @Bindable var model: AppModel
    @FocusState private var searching: Bool

    var body: some View {
        NavigationSplitView {
            SidebarView(model: model).navigationSplitViewColumnWidth(min: 220, ideal: 236, max: 340)
        } content: {
            ContentColumn(model: model).navigationSplitViewColumnWidth(min: 260, ideal: 280, max: 420)
        } detail: {
            DetailPane(model: model)
        }
        .searchable(text: $model.query, placement: .toolbar, prompt: "Station, kana or number")
        .searchFocused($searching)
        .onSubmit(of: .search) {
            if let first = model.catalog.search(model.query, limit: 1).first { model.select(first) }
        }
        .onChange(of: model.searchRequest) { searching = true }
        .sheet(isPresented: $model.showsGallery) { GallerySheet(model: model) }
        .sheet(isPresented: $model.showsExport) { ExportSheet(model: model) }
        .alert("Some files need attention", isPresented: Binding { model.library.problem != nil } set: { if !$0 { model.library.problem = nil } }) {
            Button("OK") {}
        } message: { Text(model.library.problem ?? "") }
        .frame(minWidth: 1040, minHeight: 640)  // below this the inspector is cut off
    }
}

/// Apart from the split view, so a new station doesn't lay out the whole window again.
private struct DetailPane: View {
    @Bindable var model: AppModel

    var body: some View {
        detail
            .navigationTitle(model.windowTitle)
            .background(WindowTitle(title: model.windowTitle))
            .toolbar { toolbar }
            .inspector(isPresented: $model.settings.inspector) {
                Group { if isSheet { SheetInspector(model: model) } else { InspectorView(model: model) } }
                    .inspectorColumnWidth(min: 280, ideal: 300, max: 340)
            }
    }

    private var isSheet: Bool { model.place == .sheet }

    private var detail: some View {
        Group { if isSheet { SheetBedView(model: model) } else { CanvasView(model: model) } }
            .overlay(alignment: .top) {
                if let notice = model.notice { NoticeView(model: model, notice: notice).padding(.top, 14).transition(.opacity) }
            }
            .animation(.default, value: model.notice)
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        if !isSheet {
            ToolbarItemGroup {
                Button("Swap directions", systemImage: "arrow.left.arrow.right") { model.swapDirections() }
                    .help("Swap directions")
                Button("Save to My signs", systemImage: "plus.square.on.square") { model.saveSign() }
                    .help(model.doc.savedID == nil ? "Save to My signs" : "Save changes in My signs")
                Button("Add to print sheet", systemImage: "rectangle.stack.badge.plus") { model.addCurrentToSheet() }
                    .help("Add to print sheet")
            }
        }
        ToolbarItem(placement: .primaryAction) {
            Button("Export", systemImage: "square.and.arrow.up") { model.showsExport = true }
                .buttonStyle(.borderedProminent)
                .help("Export for printing").disabled(isSheet && model.library.sheet.items.isEmpty)
        }
        ToolbarItem(placement: .primaryAction) {
            Button("Inspector", systemImage: "sidebar.trailing") { model.settings.inspector.toggle() }
                .help(model.settings.inspector ? "Hide inspector" : "Show inspector")
        }
    }
}

/// Puts the title on the window itself: `navigationTitle` inside a detail column with an inspector doesn't always reach it.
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
        HStack(spacing: 10) {
            Text(notice.text).lineLimit(2)
            if !notice.reveal.isEmpty {
                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting(notice.reveal) }.buttonStyle(.link)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 9)
        .background(.regularMaterial, in: .capsule)
        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
        .task(id: notice.id) {
            AccessibilityNotification.Announcement(notice.text).post()
            try? await Task.sleep(for: .seconds(notice.reveal.isEmpty ? 3 : 10))
            if !Task.isCancelled, model.notice?.id == notice.id { model.notice = nil }
        }
    }
}
