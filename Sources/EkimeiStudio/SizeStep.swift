import SignKit
import SwiftUI

// MARK: - To scale, beside things everyone has held

struct SizeStage: View {
    var model: AppModel
    private static let card = CGSize(width: 85.6, height: 54), coin = 22.6

    var body: some View {
        let art = model.artwork, size = art.size
        GeometryReader { g in
            let room = CGSize(width: g.size.width - 130, height: g.size.height - 180)
            let gap = 14.0, card = Self.card
            let beside = min(room.width / (size.width + gap + card.width), room.height / max(size.height, card.height + 6 + Self.coin))
            let below = min(room.width / max(size.width, card.width + gap + Self.coin), room.height / (size.height + gap + 4 + card.height))
            let stacked = below > beside * 1.4, k = min(max(beside, below), 6)
            let block = stacked ? CGSize(width: max(size.width, card.width + gap + Self.coin), height: size.height + gap + 4 + card.height)
                : CGSize(width: size.width + gap + card.width, height: max(size.height, card.height + 6 + Self.coin))
            let origin = CGPoint(x: (g.size.width + 30 - block.width * k) / 2, y: (g.size.height + 40 - block.height * k) / 2)
            let sign = CGRect(x: origin.x, y: origin.y + (stacked ? 0 : (block.height - size.height) / 2 * k), width: size.width * k, height: size.height * k)
            let pass = stacked ? CGPoint(x: origin.x, y: sign.maxY + (gap + 4) * k) : CGPoint(x: sign.maxX + gap * k, y: origin.y)
            let coin = stacked ? CGPoint(x: pass.x + (card.width + gap) * k, y: pass.y + (card.height - Self.coin) / 2 * k) : CGPoint(x: pass.x, y: pass.y + (card.height + 6) * k)
            ZStack(alignment: .topLeading) {
                Color.clear
                Acrylic(artwork: art).frame(width: sign.width, height: sign.height).offset(x: sign.minX, y: sign.minY)
                Measure(text: SizeMath.text(size.width) + " mm", vertical: false).frame(width: sign.width, height: 24).offset(x: sign.minX, y: sign.minY - 34)
                Measure(text: SizeMath.text(size.height) + " mm", vertical: true).frame(width: 24, height: sign.height).offset(x: sign.minX - 34, y: sign.minY)
                thing(RoundedRectangle(cornerRadius: 3.2 * k), "Bank or IC card").frame(width: card.width * k, height: card.height * k).offset(x: pass.x, y: pass.y)
                thing(Circle(), "¥100").frame(width: Self.coin * k, height: Self.coin * k).offset(x: coin.x, y: coin.y)
            }
            .animation(.smooth(duration: 0.3), value: size)
        }
        .background(Color.stage)
        .overlay(alignment: .topLeading) { Text("Everything here is to the same scale").font(.sign(15, bold: false)).foregroundStyle(.white.opacity(0.85)).padding(.leading, 20).padding(.top, 25) }
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("The sign, \(SizeMath.label(size)), beside a bank card and a 100 yen coin")
    }

    private func thing(_ shape: some InsettableShape, _ name: String) -> some View {
        shape.fill(.white.opacity(0.06)).overlay { shape.strokeBorder(.white.opacity(0.55), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])) }
            .overlay { Text(name).font(.sign(13, bold: false)).foregroundStyle(.white.opacity(0.85)).multilineTextAlignment(.center).minimumScaleFactor(0.6).padding(4) }
    }
}

/// A dimension line, as on a drawing.
private struct Measure: View {
    var text: String
    var vertical: Bool
    var body: some View {
        Canvas { c, size in
            let long = vertical ? size.height : size.width, mid = (vertical ? size.width : size.height) / 2
            func p(_ a: Double, _ b: Double) -> CGPoint { vertical ? CGPoint(x: b, y: a) : CGPoint(x: a, y: b) }
            var line = Path()
            line.move(to: p(0.75, mid)); line.addLine(to: p(long - 0.75, mid))
            for x in [0.75, long - 0.75] { line.move(to: p(x, mid - 6)); line.addLine(to: p(x, mid + 6)) }
            c.stroke(line, with: .color(.stripe), lineWidth: 1.5)
            if vertical { c.translateBy(x: mid, y: long / 2); c.rotate(by: .degrees(-90)) } else { c.translateBy(x: long / 2, y: mid) }
            let label = c.resolve(Text(text).font(.sign(14)).foregroundStyle(.white)), box = label.measure(in: CGSize(width: 300, height: 40))
            c.fill(Path(CGRect(x: -box.width / 2 - 7, y: -box.height / 2, width: box.width + 14, height: box.height)), with: .color(.stage))
            c.draw(label, at: .zero)
        }
    }
}

// MARK: - The controls

struct SizePanel: View {
    var model: AppModel
    var body: some View {
        StepPanel(title: "How big?", intro: "Pick the size of your acrylic blanks.") {
            PanelScroll { SizeControls(model: model) }
        } footer: { StepFooter(model: model) }
    }
}

struct SizeControls: View {
    @Bindable var model: AppModel
    @State private var note: String?
    @State private var ratio: (Double, Double) = (3, 2)
    @State private var side: SizeMath.Side = .width
    @State private var naming = false

    private var size: SignSize { model.doc.design.size }

    var body: some View {
        PanelGroup(title: "Shape") {
            HStack(spacing: 10) {
                shape(.magnet, "Magnet", CGSize(width: 48, height: 32))
                shape(.long, "Long sign", CGSize(width: 66, height: 19))
                shape(.custom, "Any size", CGSize(width: 40, height: 32))
            }
        }
        if model.doc.sizeChoice == .custom {
            PanelGroup(title: "Measurements") { customFields }
        } else {
            PanelGroup(title: "Size", note: model.doc.sizeChoice == .long ? "The height follows the real sign over the platform." : nil) {
                VStack(spacing: 6) { ForEach(sizes, id: \.width) { s in choice(s) } }
            }
        }
        if !model.library.presets.sizes.isEmpty {
            PanelGroup(title: "Your sizes") {
                VStack(spacing: 6) {
                    ForEach(model.library.presets.sizes) { p in
                        row(p.name, p.name == SizeMath.label(p.size) ? "" : SizeMath.label(p.size), on: model.doc.sizeChoice == .custom && size == p.size) { model.setSize(p.size, choice: .custom) }
                            .contextMenu { Button("Delete saved size", role: .destructive) { model.library.presets.sizes.removeAll { $0.id == p.id } } }
                    }
                }
            }
        }
        PanelGroup(title: "Corners") {
            PanelRow(label: size.cornerRadius == 0 ? "Square" : "Rounded") {
                NumberField(label: "Corner radius", value: size.cornerRadius) { v in
                    var s = size
                    s.cornerRadius = SizeMath.corner(v, in: s)
                    model.setSize(s)
                }
            }
            if let note { Label(note, systemImage: "info.circle").font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
            Button("Save this size…") { naming = true }.buttonStyle(PlateButtonStyle())
        }
        .onChange(of: size, initial: true) { syncRatio() }
        .namePrompt("Save this size", isPresented: $naming, suggestion: SizeMath.label(size)) { name in
            model.library.presets.sizes.append(SizePreset(name: name, size: size))
        }
    }

    private var sizes: [SignSize] {
        let r = size.cornerRadius
        if model.doc.sizeChoice == .long {
            return [100.0, 120, 150, 200].map { var s = SignSize.long(for: model.doc.design.template, width: $0); s.cornerRadius = r; return s }
        }
        return [(60.0, 40.0), (70, 47), (80, 53), (90, 60)].map { SignSize(width: $0, height: $1, cornerRadius: r) }
    }

    private func shape(_ choice: SizeChoice, _ name: String, _ box: CGSize) -> some View {
        let on = model.doc.sizeChoice == choice
        return Button { note = nil; model.setSizeChoice(choice) } label: {
            VStack(spacing: 10) {
                ZStack {
                    Rectangle().strokeBorder(on ? Color.key : .secondary, style: StrokeStyle(lineWidth: 2, dash: choice == .custom ? [4, 3] : [])).frame(width: box.width, height: box.height)
                    if choice != .custom { Rectangle().fill(on ? Color.key : .secondary).frame(width: box.width, height: box.height * 0.28).offset(y: box.height * (choice == .long ? 0.05 : 0.36)) }
                    else { Image(systemName: "arrow.up.left.and.arrow.down.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(on ? Color.key : .secondary) }
                }
                .frame(height: 36)
                Text(name).fontWeight(on ? .semibold : .medium)
            }
            .frame(maxWidth: .infinity).frame(height: 92)
            .background(Color.well, in: .rect(cornerRadius: 9))
            .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(Color.key, lineWidth: 2.5).opacity(on ? 1 : 0) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func choice(_ s: SignSize) -> some View {
        let hint = model.doc.sizeChoice == .magnet && s.width == 60 ? "Same as the souvenir magnets" : model.doc.sizeChoice == .magnet && s.width == 90 ? "About a bank card" : ""
        return row(SizeMath.label(s), hint, on: size.width == s.width && size.height == s.height) { model.setSize(s, choice: model.doc.sizeChoice) }
    }

    private func row(_ title: String, _ detail: String, on: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Image(systemName: on ? "largecircle.fill.circle" : "circle").font(.system(size: 15)).foregroundStyle(on ? Color.key : .secondary)
                Text(title).fontWeight(on ? .semibold : .regular).monospacedDigit()
                Spacer()
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12).frame(height: 36)
            .background(on ? Color.well : .clear, in: .rect(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    @ViewBuilder private var customFields: some View {
        Tabs(label: "Set by", selection: $model.settings.sizeByRatio, items: [(false, "Millimetres"), (true, "Aspect ratio")])
        if model.settings.sizeByRatio {
            PanelRow(label: "Ratio") {
                HStack(spacing: 6) {
                    NumberField(label: "Ratio, width part", value: ratio.0, unit: nil, width: 46) { setRatio($0, ratio.1) }
                    Text(":")
                    NumberField(label: "Ratio, height part", value: ratio.1, unit: nil, width: 46) { setRatio(ratio.0, $0) }
                    Menu {
                        ForEach(SizeMath.common, id: \.0) { r in Button("\(SizeMath.text(r.0)) : \(SizeMath.text(r.1))") { setRatio(r.0, r.1) } }
                    } label: { Image(systemName: "aspectratio") }
                    .menuStyle(.borderlessButton).fixedSize().help("Common ratios").accessibilityLabel("Common ratios")
                }
            }
            HStack {
                Picker("Known side", selection: $side) { Text("Width").tag(SizeMath.Side.width); Text("Height").tag(SizeMath.Side.height) }.labelsHidden().fixedSize()
                Spacer()
                NumberField(label: side == .width ? "Width" : "Height", value: side == .width ? size.width : size.height, range: range(side)) { live(side, $0) } commit: { set(side, $0) }
            }
            PanelRow(label: "Result") { Text(SizeMath.label(size)).fontWeight(.semibold).monospacedDigit() }
        } else {
            PanelRow(label: "Width") { mm(.width, size.width) }
            PanelRow(label: "Height") { mm(.height, size.height) }
            PanelRow(label: "Keep proportions") { Toggle("Keep proportions", isOn: $model.settings.lockRatio).labelsHidden().toggleStyle(.switch).controlSize(.small) }
        }
    }

    private func mm(_ side: SizeMath.Side, _ value: Double) -> some View {
        NumberField(label: side == .width ? "Width" : "Height", value: value, range: range(side)) { live(side, $0) } commit: { set(side, $0) }
    }

    private func range(_ side: SizeMath.Side) -> ClosedRange<Double> { side == .width ? SignSize.allowedWidth : SignSize.allowedHeight }

    private var lockedRatio: Double? {
        model.settings.sizeByRatio ? ratio.0 / ratio.1 : model.settings.lockRatio ? model.sizeRatioLock ?? size.aspect : nil
    }

    /// While typing: show it if nothing has to be corrected.
    private func live(_ side: SizeMath.Side, _ v: Double) {
        if model.sizeRatioLock == nil { model.sizeRatioLock = size.aspect }
        let r = SizeMath.set(side, to: v, of: size, ratio: lockedRatio)
        if r.note == nil { model.setSize(r.size, key: "size") }
    }
    private func set(_ side: SizeMath.Side, _ v: Double) {
        let r = SizeMath.set(side, to: v, of: size, ratio: lockedRatio)
        note = r.note
        model.setSize(r.size, key: "size")
        model.endBurst()
        model.sizeRatioLock = nil
    }
    private func setRatio(_ a: Double, _ b: Double) {
        guard a > 0, b > 0 else { return }
        ratio = (a, b)
        let r = SizeMath.fit(ratio: a / b, side, side == .width ? size.width : size.height, corner: size.cornerRadius)
        note = r.note
        model.setSize(r.size)
        if r.note?.hasPrefix("Ratios") == true { ratio = SizeMath.ratioPair(r.size) }
    }
    /// Keeps "16 : 9" as typed while the size still has that shape.
    private func syncRatio() {
        let now = SizeMath.fit(ratio: ratio.0 / ratio.1, .width, size.width, corner: size.cornerRadius).size
        if abs(now.height - size.height) > 0.11 { ratio = SizeMath.ratioPair(size) }
    }
}
