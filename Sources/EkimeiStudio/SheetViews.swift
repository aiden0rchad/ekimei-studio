import SignKit
import SwiftUI

/// The queue, in the middle column.
struct SheetColumn: View {
    @Bindable var model: AppModel

    var body: some View {
        List(selection: $model.selectedSheetItem) {
            ForEach(model.library.sheet.items) { item in row(item).tag(item.id) }
                .onMove { from, to in model.editSheet("Reorder signs") { $0.items.move(fromOffsets: from, toOffset: to) } }
                .onDelete { at in model.editSheet("Remove sign") { $0.items.remove(atOffsets: at) } }
        }
        .listStyle(.inset)
        .onDeleteCommand { if let id = model.selectedSheetItem { remove(id) } }
        .overlay {
            if model.library.sheet.items.isEmpty {
                ContentUnavailableView("Nothing to print yet", systemImage: "square.grid.2x2",
                                       description: Text("Open a sign and choose Add to print sheet. A line's menu can add every station at once."))
            }
        }
    }

    private func remove(_ id: UUID) { model.editSheet("Remove sign") { $0.items.removeAll { $0.id == id } } }

    private func row(_ item: SheetItem) -> some View {
        HStack(spacing: 10) {
            SignThumbnail(design: item.design, box: CGSize(width: 60, height: 40))
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title).lineLimit(1)
                Text(SizeMath.label(item.design.size)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 2)
            Text("\(item.count)").monospacedDigit()
            Stepper("Quantity", value: Binding { item.count } set: { n in
                model.editSheet("Change quantity", key: "count\(item.id)") { s in
                    if let i = s.items.firstIndex(where: { $0.id == item.id }) { s.items[i].count = min(max(n, 1), 500) }
                }
            }, in: 1...500)
            .labelsHidden()
            .accessibilityLabel("Quantity of \(item.title)")
        }
        .padding(.vertical, 3)
        .contextMenu {
            Button("Open as a new sign") { model.openSheetItem(item) }
            Button("Remove", role: .destructive) { remove(item.id) }
        }
    }
}

/// The printer bed to scale.
struct SheetBedView: View {
    @Bindable var model: AppModel
    @State private var page = 0

    var body: some View {
        let pages = model.sheetPages, layout = model.library.sheet.layout
        let index = min(page, max(0, pages.count - 1))
        VStack(spacing: 0) {
            if !model.tooBig.isEmpty {
                Label(tooBigText, systemImage: "exclamationmark.triangle")
                    .font(.callout).padding(12).frame(maxWidth: .infinity)
                    .background(.bar).overlay(alignment: .bottom) { Divider() }
            }
            GeometryReader { room in
                let k = max(0.05, min((room.size.width - 60) / layout.bedWidth, (room.size.height - 48) / layout.bedHeight))
                ZStack(alignment: .topLeading) {
                    Rectangle().fill(Color(nsColor: .textBackgroundColor)).shadow(color: .black.opacity(0.2), radius: 6, y: 3)
                    Rectangle().inset(by: layout.margin * k).strokeBorder(.tertiary, style: StrokeStyle(lineWidth: 0.5, dash: [4, 4]))
                    if pages.indices.contains(index) {
                        ForEach(Array(pages[index].enumerated()), id: \.offset) { _, item in
                            BedSign(design: item.design, frame: item.frame, scale: k)
                        }
                    }
                }
                .frame(width: layout.bedWidth * k, height: layout.bedHeight * k)
                .position(x: room.size.width / 2, y: room.size.height / 2)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Printer bed, page \(index + 1) of \(max(1, pages.count)), \(pages.isEmpty ? 0 : pages[index].count) signs")
            }
            HStack(spacing: 12) {
                Text("Bed \(SizeMath.text(layout.bedWidth)) × \(SizeMath.text(layout.bedHeight)) mm").foregroundStyle(.secondary)
                if pages.count > 1 {
                    Button("Previous page", systemImage: "chevron.left") { page = max(0, index - 1) }.disabled(index == 0)
                    Text("Page \(index + 1) of \(pages.count)").monospacedDigit()
                    Button("Next page", systemImage: "chevron.right") { page = min(pages.count - 1, index + 1) }.disabled(index == pages.count - 1)
                }
            }
            .labelStyle(.iconOnly).buttonStyle(.borderless)
            .padding(.bottom, 18)
        }
        .background(Color.table, ignoresSafeAreaEdges: .vertical)
    }

    private var tooBigText: String {
        let names = model.tooBig.prefix(3).map { "\($0.title) (\(SizeMath.label($0.design.size)))" }.joined(separator: ", ")
        let more = model.tooBig.count > 3 ? " and \(model.tooBig.count - 3) more" : ""
        return "Too big for the bed with these margins, so left off the sheet: \(names)\(more)."
    }
}

private struct BedSign: View {
    let design: SignDesign
    let frame: CGRect
    let scale: Double

    var body: some View {
        let turned = abs(frame.width - design.size.width) > 0.01
        let size = CGSize(width: design.size.width * scale, height: design.size.height * scale)
        SignThumbnail(design: design, box: size)
            .rotationEffect(.degrees(turned ? 90 : 0))
            .frame(width: frame.width * scale, height: frame.height * scale)
            .offset(x: frame.minX * scale, y: frame.minY * scale)
    }
}

struct SheetInspector: View {
    @Bindable var model: AppModel

    var body: some View {
        let layout = model.library.sheet.layout
        Form {
            Section("Arrangement") {
                Picker("Columns", selection: layoutBinding(\.columns)) {
                    Text("As many as fit").tag(Int?.none)
                    ForEach(1..<13) { Text("\($0)").tag(Int?.some($0)) }
                }
                LabeledContent("Rows") { Text(rows).foregroundStyle(.secondary).monospacedDigit() }
                LabeledContent("Gap") { NumberField(label: "Gap", value: layout.gap) { v in set { $0.gap = min(max(v, 0), 50) } } }
                LabeledContent("Margin") { NumberField(label: "Margin", value: layout.margin) { v in set { $0.margin = min(max(v, 0), 100) } } }
            }
            Section("Sheet") {
                LabeledContent("Signs", value: "\(model.library.sheet.total)")
                LabeledContent("Pages", value: "\(model.sheetPages.count)")
                if !model.library.presets.themes.isEmpty {
                    Menu("Apply colours to all") {
                        ForEach(model.library.presets.themes) { t in Button(t.name) { model.applyThemeToSheet(t) } }
                    }
                }
                Button("Remove all signs", role: .destructive) { model.editSheet("Remove all signs") { $0.items = [] } }
                    .disabled(model.library.sheet.items.isEmpty)
            }
        }
        .formStyle(.grouped)
    }

    private var rows: String {
        guard let page = model.sheetPages.first else { return "0" }
        return "\(Set(page.map { $0.frame.minY }).count)" + (model.sheetPages.count > 1 ? " on page 1" : "")
    }
    private func set(_ change: @escaping (inout SignExporter.SheetLayout) -> Void) { model.editSheet("Change arrangement") { change(&$0.layout) } }
    private func layoutBinding<T>(_ path: WritableKeyPath<SignExporter.SheetLayout, T>) -> Binding<T> {
        Binding { model.library.sheet.layout[keyPath: path] } set: { v in set { $0[keyPath: path] = v } }
    }
}
