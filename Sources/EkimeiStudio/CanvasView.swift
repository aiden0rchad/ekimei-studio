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

/// The finished piece: a slab of clear acrylic with the print behind it. Fills its frame.
struct Acrylic: View {
    let artwork: SignArtwork

    var body: some View {
        GeometryReader { g in
            let shape = RoundedRectangle(cornerRadius: artwork.size.cornerRadius * g.size.width / max(artwork.size.width, 1), style: .circular)
            ZStack {
                shape.fill(.white)
                    .shadow(color: .black.opacity(0.35), radius: 1.5, y: 1.5)
                    .shadow(color: .black.opacity(0.3), radius: g.size.width / 28, y: g.size.width / 45)
                SignView(artwork: artwork)
                shape.strokeBorder(.white.opacity(0.5), lineWidth: 1)
            }
        }
    }
}

/// Steps two and three: the sign as large as it goes, on the indigo card.
struct SignStage: View {
    @Bindable var model: AppModel
    @State private var dropping = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text(model.subtitle).font(.sign(15, bold: false)).foregroundStyle(.white.opacity(0.85)).lineLimit(1).truncationMode(.middle)
                Spacer()
                if model.doc.isEdited { Button("Revert to original") { model.revert() } }
                Button("Undo", systemImage: "arrow.uturn.backward") { model.undo() }.labelStyle(.iconOnly).help("Undo")
                    .disabled(model.undoCount == 0 || !model.undoManager.canUndo)
                Button("Redo", systemImage: "arrow.uturn.forward") { model.redo() }.labelStyle(.iconOnly).help("Redo")
                    .disabled(model.undoCount == 0 || !model.undoManager.canRedo)
            }
            .buttonStyle(StageButtonStyle())
            .frame(height: 30).padding(.horizontal, 20).padding(.top, 20)
            GeometryReader { room in
                let size = fitted(in: room.size)
                AcrylicSign(model: model)
                    .frame(width: size.width, height: size.height)
                    .position(x: room.size.width / 2, y: room.size.height / 2)
            }
            if model.station != nil { LineStrip(model: model).padding(.bottom, 26) }
            else { Text("Click any part of the sign to change it").foregroundStyle(.white.opacity(0.75)).padding(.bottom, 30) }
        }
        .background { Backdrop(text: model.doc.design.name.kanji) }
        .background(Color.stage)
        .clipped()
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first else { return false }
            model.setMarkImage(url)
            return true
        } isTargeted: { dropping = $0 }
        .overlay {
            if dropping {
                RoundedRectangle(cornerRadius: 10).strokeBorder(Color.oval, lineWidth: 3).padding(8)
                    .overlay(alignment: .top) { Text("Drop to use as the operator mark").font(.sign(17)).foregroundStyle(Color.oval).padding(28) }
                    .allowsHitTesting(false)
            }
        }
    }

    private func fitted(in room: CGSize) -> CGSize {
        let s = model.doc.design.size
        let k = max(0.1, min((room.width - 2 * 48) / s.width, (room.height - 2 * 30) / s.height, 14))
        return CGSize(width: s.width * k, height: s.height * k)
    }
}

/// The station's name, enormous, printed tone on tone.
private struct Backdrop: View {
    var text: String
    var body: some View {
        GeometryReader { g in
            Text(text.isEmpty ? "駅" : text)
                .font(.kanji(g.size.height * 0.78)).lineLimit(1).fixedSize()
                .foregroundStyle(.white.opacity(0.045))
                .position(x: g.size.width / 2, y: g.size.height * 0.5)
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// The stops around this one, in the order the sign points. Click to go there.
private struct LineStrip: View {
    @Bindable var model: AppModel

    private var around: [Station?] {
        guard let here = model.station, let line = model.line else { return [] }
        var all = model.catalog.stations(lineID: line.id)
        if model.doc.flipped { all.reverse() }
        guard let i = all.firstIndex(of: here) else { return [] }
        return (-2...2).map { d in
            let j = i + d
            return all.indices.contains(j) ? all[j] : line.isLoop && all.count > 5 ? all[(j + all.count) % all.count] : nil
        }
    }

    var body: some View {
        let stops = around, color = Color(model.line?.color.onStage ?? .white)
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(stops.enumerated()), id: \.offset) { i, stop in
                if let stop {
                    let here = i == 2
                    Button { model.select(stop) } label: {
                        VStack(spacing: 8) {
                            ZStack {
                                HStack(spacing: 0) {
                                    color.opacity(i > 0 && stops[i - 1] != nil ? 1 : 0)
                                    color.opacity(i < 4 && stops[i + 1] != nil ? 1 : 0)
                                }
                                .frame(height: 6)
                                Circle().fill(here ? Color.oval : .white).frame(width: here ? 20 : 13, height: here ? 20 : 13)
                                    .overlay { Circle().strokeBorder(here ? Color.onOval : color, lineWidth: 3) }
                            }
                            .frame(height: 20)
                            Text(stop.name.romaji).font(.sign(13, bold: here)).foregroundStyle(here ? Color.oval : .white).multilineTextAlignment(.center).lineLimit(2, reservesSpace: true)
                                .padding(.horizontal, 4)
                        }
                        .frame(maxWidth: 150).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).help(here ? "This station" : "Go to \(stop.name.romaji)")
                } else { Color.clear.frame(maxWidth: 150).frame(height: 20) }
            }
        }
        .padding(.horizontal, 20)
    }
}

/// The piece itself, with its parts as buttons.
private struct AcrylicSign: View {
    @Bindable var model: AppModel

    var body: some View {
        let art = model.artwork
        GeometryReader { g in
            let k = g.size.width / max(art.size.width, 1)
            ZStack(alignment: .topLeading) {
                Acrylic(artwork: art)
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
            let rect = CGRect(x: r.minX * k, y: r.minY * k, width: r.width * k, height: r.height * k).insetBy(dx: -5, dy: -4)
            return Spot(region: region, rect: rect.intersection(CGRect(x: 0, y: 0, width: art.size.width * k, height: art.size.height * k)))
        }
        .filter { !$0.rect.isEmpty && !$0.rect.isNull }
        .sorted { $0.rect.width * $0.rect.height > $1.rect.width * $1.rect.height }
    }

    private func act(_ region: SignRegion) {
        switch region {
        case .left: model.focus(.neighbor(.left, 0))
        case .right: model.focus(.neighbor(.right, 0))
        case .name: model.focus(.name)
        case .kana: model.focus(.kana)
        case .romaji: model.focus(.romaji)
        case .number: model.focus(.number)
        case .mark: model.focus(.markText)
        case .lineName: model.focus(.lineName)
        case .locality: model.focus(.locality)
        }
    }

    private func label(_ region: SignRegion) -> String {
        switch region {
        case .left: "Change where the left side goes"
        case .right: "Change where the right side goes"
        case .name: "Change the name"
        case .kana: "Change the reading"
        case .romaji: "Change the romaji"
        case .number: "Change the station number"
        case .mark: "Change the operator mark"
        case .lineName: "Change the line name"
        case .locality: "Change the locality"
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
                .strokeBorder(Color.stripe.opacity(hovering ? 1 : 0), lineWidth: 2)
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
