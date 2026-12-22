import SignKit
import SwiftUI

// MARK: - Layouts for a custom sign

struct LayoutColumn: View {
    @Bindable var model: AppModel

    var body: some View {
        List(selection: Binding<TemplateID?> { model.doc.design.template } set: { if let t = $0, t != model.doc.design.template { model.setTemplate(t) } }) {
            Section("Layout") {
                ForEach(TemplateID.allCases) { t in
                    HStack(spacing: 12) {
                        SignThumbnail(design: t.customExample, box: CGSize(width: 72, height: 48))
                        Text(t.displayName).lineLimit(2)
                    }
                    .padding(.vertical, 2)
                    .tag(t)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .listStyle(.inset)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack {
                Button("New custom sign…", systemImage: "plus") { model.showsGallery = true }.buttonStyle(.link)
                Spacer()
            }
            .padding(10).background(.bar).overlay(alignment: .top) { Divider() }
        }
    }
}

/// "Start from": every layout with a place outside Japan.
struct GallerySheet: View {
    @Bindable var model: AppModel
    @State private var picked: TemplateID = .jrWest
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("New custom sign").font(.title2.bold())
                Text("Pick a style to start from. You can change every word and colour afterwards.").foregroundStyle(.secondary)
            }
            .padding(20)
            Divider()
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 158), spacing: 16)], spacing: 16) {
                    ForEach(TemplateID.allCases) { t in
                        Button { picked = t } label: {
                            VStack(spacing: 6) {
                                SignThumbnail(design: t.customExample, box: CGSize(width: 150, height: 100))
                                    .padding(4)
                                    .background(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.accentColor, lineWidth: 3).opacity(picked == t ? 1 : 0))
                                Text(t.displayName).font(.callout).lineLimit(1)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .simultaneousGesture(TapGesture(count: 2).onEnded { picked = t; create() })
                        .accessibilityAddTraits(picked == t ? .isSelected : [])
                    }
                }
                .padding(20)
            }
            Divider()
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Create sign") { create() }.keyboardShortcut(.defaultAction)
            }
            .padding(16)
        }
        .frame(width: 760, height: 600)
    }

    private func create() { dismiss(); model.startCustom(picked) }
}

// MARK: - My signs

struct MySignsColumn: View {
    @Bindable var model: AppModel
    @State private var renaming: SavedSign?
    @State private var newName = ""

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: 12)], spacing: 14) {
                ForEach(model.library.signs) { sign in cell(sign) }
            }
            .padding(14)
        }
        .overlay {
            if model.library.signs.isEmpty {
                ContentUnavailableView {
                    Label("No saved signs", systemImage: "square.stack")
                } description: { Text("Save a sign to keep your changes and open it again later.") } actions: {
                    Button("Save the current sign") { model.saveSign() }
                }
            }
        }
        .alert("Rename sign", isPresented: Binding { renaming != nil } set: { if !$0 { renaming = nil } }, presenting: renaming) { sign in
            TextField("Name", text: $newName)
            Button("Rename") { model.rename(sign, to: newName) }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func cell(_ sign: SavedSign) -> some View {
        let selected = model.selectedSign == sign.id
        return VStack(spacing: 4) {
            SignThumbnail(design: sign.document.design, box: CGSize(width: 108, height: 72))
            Text(sign.title).font(.callout).lineLimit(1)
            Text(SizeMath.label(sign.document.design.size)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
        .padding(6)
        .frame(maxWidth: .infinity)
        .background(selected ? AnyShapeStyle(Color.accentColor.opacity(0.18)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 8))
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { model.open(sign) }
        .simultaneousGesture(TapGesture().onEnded { model.selectedSign = sign.id })
        .contextMenu {
            Button("Open") { model.open(sign) }
            Button("Duplicate") { model.duplicate(sign) }
            Button("Rename…") { newName = sign.title; renaming = sign }
            Button("Add to print sheet") { model.addToSheet([(sign.title, sign.document.design)]) }
            Divider()
            Button("Delete", role: .destructive) { model.delete(sign) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { model.open(sign) }
    }
}
