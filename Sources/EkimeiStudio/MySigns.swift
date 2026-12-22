import SignKit
import SwiftUI

/// Everything saved, hung on one wall.
struct MySignsPage: View {
    @Bindable var model: AppModel
    @State private var renaming: SavedSign?
    @State private var newName = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text("My signs").font(.sign(25)).foregroundStyle(.white).accessibilityAddTraits(.isHeader)
                if !model.library.signs.isEmpty { Text("\(model.library.signs.count) saved. Click one to work on it.").foregroundStyle(.white.opacity(0.75)) }
                Spacer()
                Button { model.show(.station) } label: { Text("Make a new sign") }.buttonStyle(OvalButtonStyle())
            }
            .padding(.horizontal, 32).padding(.top, 28).padding(.bottom, 12)
            if model.library.signs.isEmpty { empty } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 220, maximum: 300), spacing: 28)], alignment: .leading, spacing: 30) {
                        ForEach(model.library.signs) { sign in SavedTile(model: model, sign: sign) { newName = sign.title; renaming = sign } }
                    }
                    .padding(.horizontal, 32).padding(.vertical, 20)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.stage)
        .alert("Rename sign", isPresented: Binding { renaming != nil } set: { if !$0 { renaming = nil } }, presenting: renaming) { sign in
            TextField("Name", text: $newName)
            Button("Rename") { model.rename(sign, to: newName) }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var empty: some View {
        VStack(spacing: 16) {
            RoundedRectangle(cornerRadius: 4).strokeBorder(.white.opacity(0.5), style: StrokeStyle(lineWidth: 2, dash: [7, 6])).frame(width: 240, height: 160)
                .overlay { Text("駅").font(.kanji(64)).foregroundStyle(.white.opacity(0.2)) }
            Text("Your wall is empty").font(.sign(20)).foregroundStyle(.white)
            Text("Saved signs hang here, ready to change or print again.").foregroundStyle(.white.opacity(0.75))
            Button("Save the current sign") { model.saveSign() }.buttonStyle(StageButtonStyle())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct SavedTile: View {
    @Bindable var model: AppModel
    var sign: SavedSign
    var rename: () -> Void
    @State private var hovering = false

    var body: some View {
        Button { model.open(sign) } label: {
            VStack(alignment: .leading, spacing: 10) {
                SignThumbnail(design: sign.document.design, box: CGSize(width: 220, height: 147))
                    .shadow(color: .black.opacity(0.35), radius: hovering ? 12 : 6, y: hovering ? 8 : 4)
                    .offset(y: hovering ? -3 : 0)
                VStack(alignment: .leading, spacing: 1) {
                    Text(sign.title).font(.sign(16)).lineLimit(1)
                    Text(SizeMath.label(sign.document.design.size)).font(.callout).opacity(0.75)
                }
                .foregroundStyle(.white)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
        .overlay(alignment: .bottomTrailing) {
            Menu { actions } label: { Image(systemName: "ellipsis").foregroundStyle(.white).frame(width: 30, height: 30).contentShape(Rectangle()) }
                .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().help("More").accessibilityLabel("More for \(sign.title)")
        }
        .contextMenu { Button("Open") { model.open(sign) }; actions }
        .accessibilityLabel("\(sign.title), \(SizeMath.label(sign.document.design.size))")
    }

    @ViewBuilder private var actions: some View {
        Button("Duplicate") { model.duplicate(sign) }
        Button("Rename…", action: rename)
        Button("Add to print sheet") { model.addToSheet([(sign.title, sign.document.design)]) }
        Divider()
        Button("Delete", role: .destructive) { model.delete(sign) }
    }
}
