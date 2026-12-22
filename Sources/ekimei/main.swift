import Foundation
import SignKit

let usage = """
Usage:
  ekimei gallery <out.png> [--custom] [--terminus] [--long] [--junction] [--long-sign] [--aspect 1.5] [--only a,b]
  ekimei render <template> <out.png|pdf|svg> [--front] [--dpi n] [--bleed mm] [--width mm] [same content flags]
"""

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

var words = Array(CommandLine.arguments.dropFirst())
@MainActor func flag(_ name: String) -> Bool {
    guard let i = words.firstIndex(of: name) else { return false }
    words.remove(at: i)
    return true
}
@MainActor func value(_ name: String) -> String? {
    guard let i = words.firstIndex(of: name) else { return nil }
    guard i + 1 < words.count else { fail("\(name) needs a value.") }
    defer { words.removeSubrange(i...(i + 1)) }
    return words[i + 1]
}
@MainActor func number(_ name: String) -> Double? {
    guard let text = value(name) else { return nil }
    guard let n = Double(text), n >= 0, n.isFinite else { fail("\(name) needs a number.") }
    return n
}

let content = Samples.Content(custom: flag("--custom"), terminus: flag("--terminus"), long: flag("--long"), junction: flag("--junction"))
let longSign = flag("--long-sign"), aspect = number("--aspect"), width = number("--width")

@MainActor func sized(_ template: TemplateID) -> SignDesign {
    var design = Samples.design(template, content)
    if longSign { design.size = .long(for: template, width: width ?? 120) } else if let width { design.size.width = width; design.size.height = width / 1.5 }
    if let aspect, aspect > 0 { design.size.height = design.size.width / aspect }
    return design
}

do {
    switch words.first {
    case "gallery":
        let only = value("--only")?.split(separator: ",").map(String.init)
        guard words.count == 2 else { fail(usage) }
        let templates = TemplateID.allCases.filter { only?.contains($0.rawValue) ?? true }
        try Samples.contactSheet(templates.map(sized), columns: longSign ? 2 : 4, cellWidth: longSign ? 1100 : 600).write(to: URL(fileURLWithPath: words[1]))
    case "render":
        let front = flag("--front"), dpi = number("--dpi") ?? 720, bleed = number("--bleed") ?? 0
        guard words.count == 3 else { fail(usage) }
        guard let template = TemplateID(rawValue: words[1]) else { fail("Unknown template. Choose one of: " + TemplateID.allCases.map(\.rawValue).joined(separator: ", ")) }
        let url = URL(fileURLWithPath: words[2])
        guard let format = SignExporter.Format(rawValue: url.pathExtension.lowercased()) else { fail("The file must end in .png, .pdf or .svg.") }
        let design = sized(template)
        try SignExporter.data(for: design, options: .init(format: format, dpi: Int(dpi), mirrored: !front, bleed: bleed)).write(to: url)
        for warning in SignRenderer.artwork(for: design).warnings { print("Note: \(warning.message)") }
    default: fail(usage)
    }
} catch { fail(error.localizedDescription) }
