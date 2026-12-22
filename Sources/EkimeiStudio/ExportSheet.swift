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

struct ExportSheet: View {
    @Bindable var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var busy = false
    @State private var failure: String?
    @State private var showsSteps = true

    private var isSheet: Bool { model.place == .sheet }
    private var options: SignExporter.Options { model.settings.export }
    private var size: SignSize { model.doc.design.size }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 0) {
                preview.frame(width: 300).frame(maxHeight: .infinity).background(Color.table)
                Divider()
                Form { formatSection; printSection; if !notes.isEmpty { warnings }; steps }
                    .formStyle(.grouped)
            }
            Divider()
            HStack {
                if let failure { Label(failure, systemImage: "exclamationmark.triangle").font(.callout).lineLimit(2) }
                if isSheet { Button("Export jig (SVG)…") { exportJig() }.disabled(busy || model.sheetPages.isEmpty).help("Outlines of pockets that hold the blanks in place") }
                Spacer()
                if busy { ProgressView().controlSize(.small) }
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Export…") { export() }.keyboardShortcut(.defaultAction).disabled(busy || (isSheet && model.library.sheet.items.isEmpty))
            }
            .padding(16)
        }
        .frame(width: 800, height: 580)
    }

    // MARK: Left

    private var preview: some View {
        VStack(spacing: 12) {
            Spacer()
            if isSheet {
                let items = Array(model.library.sheet.items.prefix(6))
                LazyVGrid(columns: [GridItem(.fixed(120), spacing: 14), GridItem(.fixed(120))], spacing: 14) {
                    ForEach(items) { SignThumbnail(design: $0.design, box: CGSize(width: 120, height: 80)).scaleEffect(x: options.mirrored ? -1 : 1) }
                }
                if model.library.sheet.items.count > 6 { Text("and \(model.library.sheet.items.count - 6) more").font(.callout).foregroundStyle(.secondary) }
            } else {
                let w = size.width + 2 * options.bleed, h = size.height + 2 * options.bleed, k = min(252 / w, 330 / h)
                SignView(artwork: model.artwork, mirrored: options.mirrored, bleed: options.bleed)
                    .frame(width: w * k, height: h * k)
                    .overlay {
                        if options.bleed > 0 {
                            Rectangle().inset(by: options.bleed * k).strokeBorder(.red, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        }
                    }
                    .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
                    .accessibilityLabel(options.mirrored ? "Preview, mirrored" : "Preview")
            }
            Text(options.mirrored ? "Text reads backwards. That’s right for the back of clear acrylic." : "Not mirrored: this prints for viewing from the printed side.")
                .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal, 24)
            Spacer()
        }
    }

    // MARK: Right

    private var formatSection: some View {
        Section {
            if isSheet {
                Picker("Export", selection: $model.settings.sheetPerSign) {
                    Text("One file per sign").tag(true)
                    Text("One file per page").tag(false)
                }
                Text(model.settings.sheetPerSign ? "Each different sign once. Use Batch fill in xTool Studio to repeat it over the blanks." : "The whole bed, \(SizeMath.text(model.library.sheet.layout.bedWidth)) × \(SizeMath.text(model.library.sheet.layout.bedHeight)) mm, matching the jig.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Picker("Format", selection: $model.settings.export.format) {
                Text("PNG (recommended)").tag(SignExporter.Format.png)
                Text("PDF").tag(SignExporter.Format.pdf)
                Text("SVG").tag(SignExporter.Format.svg)
            }
            if options.format == .png {
                Picker("Resolution", selection: $model.settings.export.dpi) {
                    Text("720 dpi").tag(720)
                    Text("1440 dpi").tag(1440)
                }
                if wholePages && options.dpi > 720 { Text("Whole pages are exported at 720 dpi to keep the files usable.").font(.caption).foregroundStyle(.secondary) }
            }
        }
    }

    private var printSection: some View {
        Section {
            Toggle(isOn: $model.settings.export.mirrored) {
                Text("Mirror for printing on the back")
                Text("Leave mirroring off in xTool Studio, or it will be flipped twice.")
            }
            Picker("Bleed", selection: $model.settings.export.bleed) {
                Text("None (pre-cut blanks)").tag(0.0)
                Text("0.5 mm").tag(0.5)
                Text("2 mm (cut after printing)").tag(2.0)
            }
            if options.bleed > 0 {
                if !wholePages { Toggle("Also save cut line (SVG)", isOn: $model.settings.cutLine) }
                if wholePages, options.bleed > model.library.sheet.layout.gap / 2 {
                    Text("The gap between signs limits bleed to \(SizeMath.text(model.library.sheet.layout.gap / 2)) mm.").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var wholePages: Bool { isSheet && !model.settings.sheetPerSign }

    private var notes: [String] {
        guard isSheet else { return model.artwork.warnings.map(\.message) }
        guard !model.tooBig.isEmpty, wholePages else { return [] }
        let n = model.tooBig.reduce(0) { $0 + $1.count }
        return ["\(n == 1 ? "1 sign is" : "\(n) signs are") too big for the bed and won’t be exported: \(model.tooBig.map(\.title).joined(separator: ", "))."]
    }
    private var warnings: some View {
        Section { ForEach(notes, id: \.self) { Label($0, systemImage: "exclamationmark.triangle").font(.callout).fixedSize(horizontal: false, vertical: true) } }
    }

    private var steps: some View {
        Section {
            DisclosureGroup("In xTool Studio", isExpanded: $showsSteps) {
                ForEach(Array(instructions.enumerated()), id: \.offset) { i, t in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(i + 1).").monospacedDigit().foregroundStyle(.secondary)
                        Text(t).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .font(.callout)
                }
            }
        }
    }

    private var instructions: [String] {
        let measure = wholePages ? "\(SizeMath.text(model.library.sheet.layout.bedWidth)) × \(SizeMath.text(model.library.sheet.layout.bedHeight)) mm"
            : isSheet ? "the size in its name" : "\(SizeMath.text(size.width + 2 * options.bleed)) × \(SizeMath.text(size.height + 2 * options.bleed)) mm"
        return ["Import the \(options.format.rawValue.uppercased()) and check it measures \(measure).",
                "Choose Color + White, so colour prints first and white goes behind it.",
                options.mirrored ? "Leave Mirror off. Text should read backwards on the canvas." : "This file isn’t mirrored. Turn on Mirror if you print on the back.",
                "Place the acrylic with the side you’ll put the magnet on facing up.",
                "Test on one piece first."]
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
        busy = true; failure = nil
        Task {
            let result = await Task.detached(priority: .userInitiated) { Result { try job() } }.value
            busy = false
            switch result {
            case let .success(urls):
                model.notice = Notice(text: urls.count == 1 ? "Exported" : "Exported \(urls.count) files", reveal: urls)
                dismiss()
            case let .failure(error): failure = error.localizedDescription
            }
        }
    }
}
