import SignKit
import StationKit
import SwiftUI
import UniformTypeIdentifiers

/// The sign as vector art, sharp at any scale.
struct SignView: View {
    let artwork: SignArtwork
    var mirrored = false
    var bleed = 0.0

    var body: some View {
        Canvas { context, size in
            context.withCGContext { c in
                if mirrored { c.translateBy(x: size.width, y: 0); c.scaleBy(x: -1, y: 1) }
                artwork.draw(in: c, rect: CGRect(origin: .zero, size: size), bleed: bleed)
            }
        }
    }
}

/// The current sign, looking like a piece of acrylic on a table.
struct CanvasView: View {
    @Bindable var model: AppModel
    @State private var dropping = false

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { room in
                let size = fitted(in: room.size)
                AcrylicSign(model: model)
                    .frame(width: size.width, height: size.height)
                    .position(x: room.size.width / 2, y: room.size.height / 2)
            }
            controls
        }
        .overlay(alignment: .top) {
            if model.notice == nil {
                HStack(spacing: 8) {
                    Text(model.subtitle + (model.doc.isEdited ? " – Edited" : "")).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    if model.doc.isEdited { Button("Revert to original") { model.revert() }.buttonStyle(.link).fixedSize() }
                }
                .font(.callout).padding(.top, 16).padding(.horizontal, 16)
            }
        }
        .background(Color.table, ignoresSafeAreaEdges: .vertical)
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first else { return false }
            model.setMarkImage(url)
            return true
        } isTargeted: { dropping = $0 }
        .overlay {
            if dropping {
                RoundedRectangle(cornerRadius: 10).strokeBorder(Color.accentColor, lineWidth: 3).padding(6)
                    .overlay(alignment: .top) { Text("Drop to use as the operator mark").padding(20).font(.headline) }
                    .allowsHitTesting(false)
            }
        }
    }

    private func fitted(in room: CGSize) -> CGSize {
        let s = model.doc.design.size, margin = 44.0
        let k = max(0.1, min((room.width - 2 * margin) / s.width, (room.height - 2 * margin) / s.height, 14))
        return CGSize(width: s.width * k, height: s.height * k)
    }

    private var controls: some View {
        VStack(spacing: 14) {
            if !model.alsoHere.isEmpty {
                FlowLayout(spacing: 6) {
                    Text("Also here:").font(.callout).foregroundStyle(.secondary)
                    ForEach(model.alsoHere) { s in
                        if let line = model.catalog.lineBy(id: s.lineID) {
                            Button { model.select(s) } label: {
                                HStack(spacing: 5) { LineDot(color: line.color, size: 8); Text(line.name.romaji).lineLimit(1) }
                            }
                            .buttonStyle(.bordered).buttonBorderShape(.capsule).controlSize(.small)
                            .help("Show the \(line.name.romaji) sign")
                        }
                    }
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { sizeLabel; formatPicker; sidePicker }
                VStack(spacing: 10) { HStack(spacing: 12) { sizeLabel; formatPicker }; sidePicker }
                VStack(spacing: 10) { sizeLabel; formatPicker; sidePicker }
            }
        }
        .padding(.horizontal, 16).padding(.bottom, 18)
    }

    private var sizeLabel: some View {
        Text(SizeMath.label(model.doc.design.size)).monospacedDigit().foregroundStyle(.secondary).fixedSize()
    }
    private var formatPicker: some View {
        Picker("Format", selection: Binding { model.doc.sizeChoice } set: { model.setSizeChoice($0) }) {
            ForEach(SizeChoice.allCases) { Text($0.label).tag($0) }
        }
        .pickerStyle(.segmented).labelsHidden().fixedSize()
        .help("Magnet, the long sign over a platform, or any size")
    }
    private var sidePicker: some View {
        Picker("View", selection: $model.asPrinted) {
            Text("Front").tag(false)
            Text("As printed").tag(true)
        }
        .pickerStyle(.segmented).labelsHidden().fixedSize()
        .help("As printed shows the mirrored art that goes on the back of the acrylic")
    }
}

/// The piece itself, with its parts as buttons.
private struct AcrylicSign: View {
    @Bindable var model: AppModel

    var body: some View {
        let art = model.artwork
        GeometryReader { g in
            let k = g.size.width / max(art.size.width, 1)
            let shape = RoundedRectangle(cornerRadius: art.size.cornerRadius * k, style: .circular)
            ZStack(alignment: .topLeading) {
                shape.fill(.white)
                    .shadow(color: .black.opacity(0.28), radius: 2, y: 1.5)
                    .shadow(color: .black.opacity(0.22), radius: 16, y: 10)
                SignView(artwork: art, mirrored: model.asPrinted)
                shape.strokeBorder(.white.opacity(0.45), lineWidth: 1)
                shape.stroke(.black.opacity(0.18), lineWidth: 0.5)
                ForEach(hotspots(art, k), id: \.region) { spot in
                    Hotspot(label: label(spot.region)) { act(spot.region) }
                        .frame(width: spot.rect.width, height: spot.rect.height)
                        .offset(x: spot.rect.minX, y: spot.rect.minY)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(summary)
    }

    private struct Spot { var region: SignRegion; var rect: CGRect }

    /// Big ones first, so small parts stay on top.
    private func hotspots(_ art: SignArtwork, _ k: Double) -> [Spot] {
        art.regions.map { region, r in
            let x = model.asPrinted ? art.size.width - r.maxX : r.minX
            let rect = CGRect(x: x * k, y: r.minY * k, width: r.width * k, height: r.height * k).insetBy(dx: -5, dy: -4)
            return Spot(region: region, rect: rect.intersection(CGRect(x: 0, y: 0, width: art.size.width * k, height: art.size.height * k)))
        }
        .filter { !$0.rect.isEmpty && !$0.rect.isNull }
        .sorted { $0.rect.width * $0.rect.height > $1.rect.width * $1.rect.height }
    }

    private func act(_ region: SignRegion) {
        switch region {
        case .left, .right:
            let side: SignSide = region == .left ? .left : .right
            if model.destination(side) != nil { model.move(side) } else { focus(.neighbor(side, 0)) }
        case .name: focus(.name)
        case .kana: focus(.kana)
        case .romaji: focus(.romaji)
        case .number: focus(.number)
        case .mark: focus(.markText)
        case .lineName: focus(.lineName)
        case .locality: focus(.locality)
        }
    }
    private func focus(_ field: InspectorField) { model.settings.inspector = true; model.focusRequest = field }

    private func label(_ region: SignRegion) -> String {
        switch region {
        case .left, .right:
            let side: SignSide = region == .left ? .left : .right
            if let id = model.destination(side), let s = model.catalog.stationBy(id: id) { return "Go to \(s.name.romaji)" }
            return "Edit \(side.label.lowercased()) direction"
        case .name: return "Edit name"
        case .kana: return "Edit reading"
        case .romaji: return "Edit romaji"
        case .number: return "Edit number"
        case .mark: return "Edit operator mark"
        case .lineName: return "Edit line name"
        case .locality: return "Edit locality"
        }
    }

    private var summary: String {
        let d = model.doc.design
        func names(_ n: [Neighbor]) -> String { n.isEmpty ? "end of the line" : n.map { $0.name.romaji.isEmpty ? $0.name.kanji : $0.name.romaji }.joined(separator: " and ") }
        return "Station sign for \(d.displayName). Left: \(names(d.left)). Right: \(names(d.right))."
    }
}

private struct Hotspot: View {
    var label: String
    var action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            RoundedRectangle(cornerRadius: 5)
                .strokeBorder(Color.accentColor.opacity(hovering ? 0.75 : 0), lineWidth: 1.5)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .onHover { hovering = $0 }
        .pointerStyle(.link)
        .help(label)
        .accessibilityLabel(label)
    }
}
