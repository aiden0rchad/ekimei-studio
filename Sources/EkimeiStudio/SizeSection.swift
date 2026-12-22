import SignKit
import SwiftUI

// MARK: - 6. Size

struct SizeSection: View {
    @Bindable var model: AppModel
    @State private var note: String?
    @State private var ratio: (Double, Double) = (3, 2)
    @State private var side: SizeMath.Side = .width
    @State private var naming = false

    private var size: SignSize { model.doc.design.size }

    var body: some View {
        Section("Size") {
            Picker("Format", selection: Binding { model.doc.sizeChoice } set: { note = nil; model.setSizeChoice($0) }) {
                ForEach(SizeChoice.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented).labelsHidden()
            LabeledContent("Size") { Menu(SizeMath.label(size)) { presets }.fixedSize() }
            if model.doc.sizeChoice == .custom { customFields }
            LabeledContent("Corner radius") {
                NumberField(label: "Corner radius", value: size.cornerRadius) { v in
                    var s = size
                    s.cornerRadius = SizeMath.corner(v, in: s)
                    model.setSize(s)
                }
            }
            if let note { Text(note).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
        }
        .onChange(of: size, initial: true) { syncRatio() }
        .namePrompt("Save size as preset", isPresented: $naming, suggestion: SizeMath.label(size)) { name in
            model.library.presets.sizes.append(SizePreset(name: name, size: size))
        }
    }

    @ViewBuilder private var presets: some View {
        switch model.doc.sizeChoice {
        case .magnet, .custom:
            ForEach([(60.0, 40.0), (70, 47), (80, 53), (90, 60)], id: \.0) { w, h in
                let s = SignSize(width: w, height: h, cornerRadius: size.cornerRadius)
                Button(SizeMath.label(s)) { model.setSize(s, choice: .magnet) }
            }
        case .long:
            ForEach([100.0, 120, 150, 200], id: \.self) { w in
                var s: SignSize { var s = SignSize.long(for: model.doc.design.template, width: w); s.cornerRadius = size.cornerRadius; return s }
                Button(SizeMath.label(s)) { model.setSize(s, choice: .long) }
            }
        }
        Divider()
        if !model.library.presets.sizes.isEmpty {
            ForEach(model.library.presets.sizes) { p in
                Button(p.name == SizeMath.label(p.size) ? p.name : "\(p.name) (\(SizeMath.label(p.size)))") { model.setSize(p.size, choice: .custom) }
            }
            Menu("Delete saved size") {
                ForEach(model.library.presets.sizes) { p in Button(p.name, role: .destructive) { model.library.presets.sizes.removeAll { $0.id == p.id } } }
            }
            Divider()
        }
        if model.doc.sizeChoice != .custom { Button("Custom…") { model.setSizeChoice(.custom) } }
        Button("Save size as preset…") { naming = true }
    }

    @ViewBuilder private var customFields: some View {
        Picker("Set by", selection: $model.settings.sizeByRatio) {
            Text("Millimetres").tag(false)
            Text("Aspect ratio").tag(true)
        }
        if model.settings.sizeByRatio {
            LabeledContent("Ratio") {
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
            LabeledContent {
                NumberField(label: side == .width ? "Width" : "Height", value: side == .width ? size.width : size.height, range: range(side)) { live(side, $0) } commit: { set(side, $0) }
            } label: {
                Picker("Known side", selection: $side) { Text("Width").tag(SizeMath.Side.width); Text("Height").tag(SizeMath.Side.height) }.labelsHidden().fixedSize()
            }
            LabeledContent("Result") { Text(SizeMath.label(size)).monospacedDigit() }
        } else {
            LabeledContent("Width") { mm(.width, size.width) }
            LabeledContent("Height") { mm(.height, size.height) }
            Toggle(isOn: $model.settings.lockRatio) { Label("Lock proportions", systemImage: model.settings.lockRatio ? "lock" : "lock.open") }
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
