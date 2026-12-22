import AppKit
import SignKit
import SwiftUI
import UniformTypeIdentifiers

/// Writes files. Pure enough to run off the main thread and to test without panels.
enum ExportJob {
    static func write(_ design: SignDesign, options: SignExporter.Options, to url: URL, cutLine: Bool) throws -> [URL] {
        try SignExporter.data(for: design, options: options).write(to: url, options: .atomic)
        guard cutLine, options.bleed > 0 else { return [url] }
        let cut = free(url.deletingLastPathComponent(), url.deletingPathExtension().lastPathComponent + "_cut.svg")
        try SignExporter.cutLineSVG(for: design.size, mirrored: options.mirrored).write(to: cut, options: .atomic)
        return [url, cut]
    }

    /// One file per different sign, for Batch fill in xTool Studio.
    static func writeEach(_ designs: [SignDesign], options: SignExporter.Options, to folder: URL, cutLine: Bool) throws -> [URL] {
        try designs.flatMap { d in
            try write(d, options: options, to: free(folder, SignExporter.fileName(for: d, options: options)), cutLine: cutLine)
        }
    }

    static func writePages(_ designs: [SignDesign], layout: SignExporter.SheetLayout, options: SignExporter.Options, to folder: URL) throws -> [URL] {
        try SignExporter.sheetPages(designs: designs, layout: layout).enumerated().map { i, page in
            let dpi = options.format == .png ? "_\(options.dpi)dpi" : "", mirrored = options.mirrored ? "_MIRRORED" : ""
            let url = free(folder, "print-sheet-\(i + 1)\(dpi)\(mirrored).\(options.format.rawValue)")
            try SignExporter.sheetData(page: page, layout: layout, options: options).write(to: url, options: .atomic)
            return url
        }
    }

    static func writeJigs(_ designs: [SignDesign], layout: SignExporter.SheetLayout, to folder: URL) throws -> [URL] {
        try SignExporter.sheetPages(designs: designs, layout: layout).enumerated().map { i, page in
            let url = free(folder, "print-sheet-\(i + 1)_jig.svg")
            try SignExporter.jigSVG(page: page, layout: layout).write(to: url, options: .atomic)
            return url
        }
    }

    /// Never overwrites: adds -2, -3 when the name is taken.
    static func free(_ folder: URL, _ name: String) -> URL {
        let base = (name as NSString).deletingPathExtension, ext = (name as NSString).pathExtension
        var url = folder.appending(path: name), n = 2
        while FileManager.default.fileExists(atPath: url.path) { url = folder.appending(path: "\(base)-\(n).\(ext)"); n += 1 }
        return url
    }
}

// MARK: - What gets made: the layers, or the file

struct PrintStage: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Tabs(label: "Show", selection: $model.asPrinted, items: [(false, "How it’s built"), (true, "The file")], onStage: true)
                Spacer()
            }
            .padding(20)
            if model.asPrinted { file } else { Layers(artwork: model.artwork, mirrored: model.settings.export.mirrored) }
        }
        .background(Color.stage)
        .clipped()
    }

    private var file: some View {
        let size = model.doc.design.size, options = model.settings.export
        return VStack(spacing: 24) {
            GeometryReader { g in
                let w = size.width + 2 * options.bleed, h = size.height + 2 * options.bleed, k = min((g.size.width - 100) / w, (g.size.height - 40) / h, 12)
                SignView(artwork: model.artwork, mirrored: options.mirrored, bleed: options.bleed)
                    .frame(width: w * k, height: h * k)
                    .overlay {
                        if options.bleed > 0 { Rectangle().inset(by: options.bleed * k).strokeBorder(.red, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])) }
                    }
                    .position(x: g.size.width / 2, y: g.size.height / 2)
                    .accessibilityLabel(options.mirrored ? "The file, mirrored" : "The file")
            }
            Text(options.mirrored ? "It reads backwards on purpose: you print on the back of clear acrylic." : "Not mirrored: this prints for viewing from the printed side.")
                .font(.sign(15, bold: false)).foregroundStyle(.white.opacity(0.85)).padding(.bottom, 32)
        }
    }
}

/// The magnet taken apart, lying on the table, seen from the front.
private struct Layers: View {
    let artwork: SignArtwork
    var mirrored: Bool

    var body: some View {
        Canvas { c, room in
            let s = artwork.size, notes = 215.0
            // Turned a little, then seen from above at an angle.
            let ax = 0.90, ay = -0.21, bx = 0.40, by = 0.50, rise = 0.62
            let wide = s.width * ax + s.height * bx, flat = -s.width * ay + s.height * by, lift = max(s.height, s.width * 0.3) * rise
            let k = min((room.width - notes - 80) / wide, (room.height - 50) / (flat + 3 * lift))
            let left = (room.width - notes - 24 - wide * k) / 2, top = (room.height - 30 - (flat + 3 * lift) * k) / 2 - s.width * ay * k
            let face = CGRect(x: 0, y: 0, width: s.width, height: s.height)
            let outline = Path(roundedRect: face, cornerRadius: s.cornerRadius)
            let layers = [("Clear acrylic", "You look through this side"), ("Colour", mirrored ? "Printed on the back, mirrored" : "Printed as it reads"), ("White ink", "Makes the colours solid"), ("Magnet", "Stuck on last")]
            for i in layers.indices.reversed() {
                let place = CGAffineTransform(a: ax * k, b: ay * k, c: bx * k, d: by * k, tx: left, ty: top + Double(i) * lift * k)
                let shape = outline.applying(place)
                // How thick each really is, exaggerated for ink.
                let depth = [10.0, 2, 2, 8][i]
                let block = (1...Int(depth)).reduce(shape) { $0.union(shape.applying(CGAffineTransform(translationX: 0, y: Double($1)))) }
                var side = c
                side.addFilter(.shadow(color: .black.opacity(0.32), radius: 12, y: 12))
                side.fill(block, with: .color([Color(white: 1).opacity(0.24), Color(white: 0.85), Color(white: 0.8), Color(white: 0.08)][i]))
                if i == 0 { c.stroke(block, with: .color(.white.opacity(0.6)), lineWidth: 1) }
                switch i {
                case 0:
                    c.fill(shape, with: .color(.white.opacity(0.16))); c.stroke(shape, with: .color(.white.opacity(0.95)), lineWidth: 1.5)
                case 1:
                    var art = c
                    art.concatenate(place)
                    art.withCGContext { artwork.draw(in: $0, rect: face) }
                case 2: c.fill(shape, with: .color(.white))
                default: c.fill(shape, with: .color(Color(white: 0.2))); c.stroke(shape, with: .color(.white.opacity(0.25)), lineWidth: 1)
                }
                let edge = CGPoint(x: s.width, y: s.height * 0.5).applying(place), x = left + wide * k + 26
                var lead = Path(); lead.move(to: CGPoint(x: edge.x + 6, y: edge.y)); lead.addLine(to: CGPoint(x: x - 8, y: edge.y))
                c.stroke(lead, with: .color(.stripe), lineWidth: 1.5)
                c.fill(Path(ellipseIn: CGRect(x: edge.x + 3, y: edge.y - 3, width: 6, height: 6)), with: .color(.stripe))
                c.draw(Text(layers[i].0).font(.sign(17)).foregroundStyle(.white), at: CGPoint(x: x, y: edge.y - 10), anchor: .leading)
                c.draw(Text(layers[i].1).font(.callout).foregroundStyle(.white.opacity(0.75)), at: CGPoint(x: x, y: edge.y + 10), anchor: .leading)
            }
        }
        .accessibilityLabel("The finished magnet from front to back: clear acrylic, colour, white ink, magnet")
    }
}

// MARK: - The last step

struct PrintPanel: View {
    @Bindable var model: AppModel

    var body: some View {
        StepPanel(title: "Ready to print", intro: "Export the file for xTool Studio, or keep the sign for later.") {
            PanelScroll {
                PanelGroup(title: "Checked") {
                    VStack(alignment: .leading, spacing: 7) {
                        check(true, "\(model.doc.displayName), \(SizeMath.label(model.doc.design.size))")
                        if model.artwork.warnings.isEmpty { check(true, "Text and lines are big enough to print") }
                        ForEach(model.artwork.warnings, id: \.self) { check(false, $0.message) }
                        check(model.settings.export.mirrored, model.settings.export.mirrored ? "Mirrored for the back of clear acrylic" : "Not mirrored, so it won’t read right through acrylic")
                    }
                }
                HStack(spacing: 10) {
                    Button { model.saveSign() } label: { Label(model.doc.savedID == nil ? "Save sign" : "Save changes", systemImage: "square.and.arrow.down") }
                        .help("Keep it in My signs")
                    Button { model.addCurrentToSheet() } label: { Label("Add to sheet", systemImage: "square.grid.2x2") }
                        .help("Print several signs together")
                }
                .buttonStyle(PlateButtonStyle(fills: true))
                ExportOptions(model: model, isSheet: false)
            }
        } footer: {
            Button { model.show(.size) } label: { Label("Back", systemImage: "arrow.left") }.buttonStyle(PlateButtonStyle())
            Spacer()
            ExportButton(model: model, isSheet: false)
        }
    }

    private func check(_ good: Bool, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: good ? "checkmark.circle.fill" : "exclamationmark.triangle.fill").foregroundStyle(good ? Color(light: "#1E8A4C", dark: "#5CCB8A") : .stripe)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The file's settings and what to do with it afterwards. Used for one sign and for the print sheet.
struct ExportOptions: View {
    @Bindable var model: AppModel
    var isSheet: Bool

    private var options: SignExporter.Options { model.settings.export }
    private var size: SignSize { model.doc.design.size }
    private var wholePages: Bool { isSheet && !model.settings.sheetPerSign }

    var body: some View {
        PanelGroup(title: "The file") {
            if isSheet {
                Tabs(label: "Export", selection: $model.settings.sheetPerSign, items: [(true, "One per sign"), (false, "One per page")])
                note(model.settings.sheetPerSign ? "Each different sign once. Use Batch fill in xTool Studio to repeat it over the blanks."
                     : "The whole bed, \(SizeMath.text(model.library.sheet.layout.bedWidth)) × \(SizeMath.text(model.library.sheet.layout.bedHeight)) mm, matching the jig.")
            }
            PanelRow(label: "Format") {
                Picker("Format", selection: $model.settings.export.format) {
                    Text("PNG (recommended)").tag(SignExporter.Format.png)
                    Text("PDF").tag(SignExporter.Format.pdf)
                    Text("SVG").tag(SignExporter.Format.svg)
                }
                .labelsHidden().fixedSize()
            }
            if options.format == .png {
                PanelRow(label: "Resolution") {
                    Picker("Resolution", selection: $model.settings.export.dpi) { Text("720 dpi").tag(720); Text("1440 dpi").tag(1440) }.labelsHidden().fixedSize()
                }
                if wholePages && options.dpi > 720 { note("Whole pages are exported at 720 dpi to keep the files usable.") }
            }
            PanelRow(label: "Mirror for the back") { Toggle("Mirror for printing on the back", isOn: $model.settings.export.mirrored).labelsHidden().toggleStyle(.switch).controlSize(.small) }
            PanelRow(label: "Bleed") {
                Picker("Bleed", selection: $model.settings.export.bleed) {
                    Text("None (pre-cut blanks)").tag(0.0)
                    Text("0.5 mm").tag(0.5)
                    Text("2 mm (cut after printing)").tag(2.0)
                }
                .labelsHidden().fixedSize()
            }
            if options.bleed > 0 {
                if !wholePages { PanelRow(label: "Also save the cut line (SVG)") { Toggle("Also save cut line (SVG)", isOn: $model.settings.cutLine).labelsHidden().toggleStyle(.switch).controlSize(.small) } }
                if wholePages, options.bleed > model.library.sheet.layout.gap / 2 { note("The gap between signs limits bleed to \(SizeMath.text(model.library.sheet.layout.gap / 2)) mm.") }
            }
        }
        PanelGroup(title: "Then, in xTool Studio") {
            VStack(alignment: .leading, spacing: 9) {
                ForEach(Array(instructions.enumerated()), id: \.offset) { i, t in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(i + 1)").font(.sign(15)).foregroundStyle(Color.stripe).frame(width: 12)
                        Text(t).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private func note(_ text: String) -> some View { Text(text).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }

    private var instructions: [String] {
        let measure = wholePages ? "\(SizeMath.text(model.library.sheet.layout.bedWidth)) × \(SizeMath.text(model.library.sheet.layout.bedHeight)) mm"
            : isSheet ? "the size in its name" : "\(SizeMath.text(size.width + 2 * options.bleed)) × \(SizeMath.text(size.height + 2 * options.bleed)) mm"
        return ["Import the \(options.format.rawValue.uppercased()) and check it measures \(measure).",
                "Choose Color + White, so colour prints first and white goes behind it.",
                options.mirrored ? "Leave Mirror off there, or it will be flipped twice. Text should read backwards." : "This file isn’t mirrored. Turn on Mirror if you print on the back.",
                "Place the acrylic with the side you’ll put the magnet on facing up.",
                "Test on one piece first."]
    }
}

/// Asks where to save, then writes the files. For the sheet it can write the jig as well.
struct ExportButton: View {
    @Bindable var model: AppModel
    var isSheet: Bool
    @State private var busy = false

    private var options: SignExporter.Options { model.settings.export }

    var body: some View {
        if busy { ProgressView().controlSize(.small) }
        if isSheet {
            Button("Export jig…") { exportJig() }.buttonStyle(PlateButtonStyle()).disabled(busy || model.sheetPages.isEmpty).help("An SVG with outlines of pockets that hold the blanks in place")
        }
        Button { export() } label: { HStack(spacing: 8) { Text(isSheet ? "Export" : "Export file"); Image(systemName: "square.and.arrow.up").font(.system(size: 13, weight: .bold)) } }
            .buttonStyle(OvalButtonStyle()).disabled(busy || (isSheet && model.library.sheet.items.isEmpty))
            .onChange(of: model.exportRequest) { export() }
    }

    // MARK: Saving

    private func export() {
        if isSheet {
            let sheet = model.library.sheet, perSign = model.settings.sheetPerSign, cut = model.settings.cutLine
            var options = options
            if !perSign { options.dpi = min(options.dpi, 720) }
            chooseFolder { folder in
                run { [options] in
                    perSign ? try ExportJob.writeEach(sheet.items.map(\.design), options: options, to: folder, cutLine: cut)
                        : try ExportJob.writePages(sheet.designs, layout: sheet.layout, options: options, to: folder)
                }
            }
        } else {
            let design = model.doc.design, options = options, cut = model.settings.cutLine
            let panel = NSSavePanel()
            panel.nameFieldStringValue = SignExporter.fileName(for: design, options: options)
            panel.allowedContentTypes = [options.format == .png ? .png : options.format == .pdf ? .pdf : .svg]
            panel.canCreateDirectories = true
            guard panel.runModal() == .OK, let url = panel.url else { return }
            run { try ExportJob.write(design, options: options, to: url, cutLine: cut) }
        }
    }

    private func exportJig() {
        let sheet = model.library.sheet
        chooseFolder { folder in run { try ExportJob.writeJigs(sheet.designs, layout: sheet.layout, to: folder) } }
    }

    private func chooseFolder(_ then: (URL) -> Void) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true; panel.canChooseFiles = false; panel.canCreateDirectories = true
        panel.prompt = "Export"; panel.message = "Choose a folder for the exported files."
        if panel.runModal() == .OK, let url = panel.url { then(url) }
    }

    private func run(_ job: @escaping @Sendable () throws -> [URL]) {
        busy = true
        Task {
            let result = await Task.detached(priority: .userInitiated) { Result { try job() } }.value
            busy = false
            switch result {
            case let .success(urls):
                model.notice = Notice(text: urls.count == 1 ? "Exported" : "Exported \(urls.count) files", reveal: urls)
            case let .failure(error): model.notice = Notice(text: "The file couldn’t be saved. \(error.localizedDescription)")
            }
        }
    }
}
