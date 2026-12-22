import SignKit
import SwiftUI

/// Several signs printed together: the bed, and what's on it.
struct SheetPage: View {
    @Bindable var model: AppModel

    var body: some View {
        HStack(spacing: 0) {
            SheetBedView(model: model)
            StepPanel(title: "Print sheet", intro: "Fill the printer bed with as many signs as fit.") {
                if model.library.sheet.items.isEmpty {
                    ContentUnavailableView {
                        Label("Nothing to print yet", systemImage: "square.grid.2x2")
                    } description: { Text("Add a sign from the last step, or a whole line at once from its menu.") } actions: {
                        Button("Add the current sign") { model.addCurrentToSheet() }.buttonStyle(PlateButtonStyle())
                    }
                } else {
                    PanelScroll {
                        PanelGroup(title: "\(model.library.sheet.total) sign\(model.library.sheet.total == 1 ? "" : "s") on \(model.sheetPages.count) page\(model.sheetPages.count == 1 ? "" : "s")") {
                            VStack(spacing: 0) { ForEach(model.library.sheet.items) { SheetRow(model: model, item: $0) } }
                            actions
                        }
                        SheetArrangement(model: model)
                        ExportOptions(model: model, isSheet: true)
                    }
                }
            } footer: {
                Button { model.go(to: model.signPlace) } label: { Label("Back", systemImage: "arrow.left") }.buttonStyle(PlateButtonStyle()).help("Back to the sign")
                Spacer()
                ExportButton(model: model, isSheet: true)
            }
        }
    }

    private var actions: some View {
        HStack {
            Button("Remove all") { model.editSheet("Remove all signs") { $0.items = [] } }.buttonStyle(PlateButtonStyle())
            Spacer()
            if !model.library.presets.themes.isEmpty {
                Menu("Colour them all") { ForEach(model.library.presets.themes) { t in Button(t.name) { model.applyThemeToSheet(t) } } }.fixedSize()
            }
        }
    }
}

private struct SheetRow: View {
    @Bindable var model: AppModel
    var item: SheetItem
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 12) {
            SignThumbnail(design: item.design, box: CGSize(width: 69, height: 46))
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title).fontWeight(.medium).lineLimit(1)
                Text(SizeMath.label(item.design.size)).font(.callout).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 2)
            Button("Remove \(item.title)", systemImage: "trash") { remove() }.labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(.secondary).opacity(hovering ? 1 : 0).help("Remove")
            HStack(spacing: 0) {
                step("minus", "One fewer") { $0 - 1 }.disabled(item.count <= 1)
                Text("\(item.count)").fontWeight(.semibold).monospacedDigit().frame(minWidth: 26)
                step("plus", "One more") { $0 + 1 }.disabled(item.count >= 500)
            }
            .background(Color.well, in: .rect(cornerRadius: 7))
            .accessibilityElement(children: .contain).accessibilityLabel("Quantity of \(item.title), \(item.count)")
        }
        .padding(.vertical, 7)
        .overlay(alignment: .bottom) { Divider().overlay(Color.rule) }
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .contextMenu {
            Button("Open as a new sign") { model.openSheetItem(item) }
            Button("Move up") { move(-1) }.disabled(index == 0)
            Button("Move down") { move(1) }.disabled(index == model.library.sheet.items.count - 1)
            Button("Remove", role: .destructive) { remove() }
        }
    }

    private var index: Int? { model.library.sheet.items.firstIndex { $0.id == item.id } }
    private func remove() { model.editSheet("Remove sign") { $0.items.removeAll { $0.id == item.id } } }
    private func move(_ by: Int) { if let i = index, model.library.sheet.items.indices.contains(i + by) { model.editSheet("Reorder signs") { $0.items.swapAt(i, i + by) } } }
    private func step(_ icon: String, _ name: String, _ change: @escaping (Int) -> Int) -> some View {
        Button(name, systemImage: icon) {
            model.editSheet("Change quantity", key: "count\(item.id)") { s in
                if let i = s.items.firstIndex(where: { $0.id == item.id }) { s.items[i].count = min(max(change(s.items[i].count), 1), 500) }
            }
        }
        .labelStyle(.iconOnly).buttonStyle(.plain).frame(width: 28, height: 28).contentShape(Rectangle()).help(name)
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
                    .fontWeight(.medium).foregroundStyle(Color.onOval).padding(12).frame(maxWidth: .infinity).background(Color.oval)
            }
            GeometryReader { room in
                let k = max(0.05, min((room.size.width - 60) / layout.bedWidth, (room.size.height - 48) / layout.bedHeight))
                ZStack(alignment: .topLeading) {
                    Rectangle().fill(.white).shadow(color: .black.opacity(0.35), radius: 18, y: 8)
                    Rectangle().inset(by: layout.margin * k).strokeBorder(.black.opacity(0.3), style: StrokeStyle(lineWidth: 0.5, dash: [4, 4]))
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
                Text("Bed \(SizeMath.text(layout.bedWidth)) × \(SizeMath.text(layout.bedHeight)) mm").font(.sign(15, bold: false)).foregroundStyle(.white.opacity(0.85))
                if pages.count > 1 {
                    Button("Previous page", systemImage: "chevron.left") { page = max(0, index - 1) }.disabled(index == 0)
                    Text("Page \(index + 1) of \(pages.count)").monospacedDigit().foregroundStyle(.white)
                    Button("Next page", systemImage: "chevron.right") { page = min(pages.count - 1, index + 1) }.disabled(index == pages.count - 1)
                }
            }
            .labelStyle(.iconOnly).buttonStyle(StageButtonStyle())
            .padding(.bottom, 18)
        }
        .background(Color.stage)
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

private struct SheetArrangement: View {
    @Bindable var model: AppModel

    var body: some View {
        let layout = model.library.sheet.layout
        PanelGroup(title: "Arrangement") {
            PanelRow(label: "Columns") {
                Picker("Columns", selection: Binding { layout.columns } set: { v in set { $0.columns = v } }) {
                    Text("As many as fit").tag(Int?.none)
                    ForEach(1..<13) { Text("\($0)").tag(Int?.some($0)) }
                }
                .labelsHidden().fixedSize()
            }
            PanelRow(label: "Gap") { NumberField(label: "Gap", value: layout.gap) { v in set { $0.gap = min(max(v, 0), 50) } } }
            PanelRow(label: "Margin") { NumberField(label: "Margin", value: layout.margin) { v in set { $0.margin = min(max(v, 0), 100) } } }
        }
    }

    private func set(_ change: @escaping (inout SignExporter.SheetLayout) -> Void) { model.editSheet("Change arrangement") { change(&$0.layout) } }
}
