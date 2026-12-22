import Foundation

setvbuf(stdout, nil, _IOLBF, 0)
let arguments = CommandLine.arguments
func folder(after flag: String) -> URL? {
    guard let i = arguments.firstIndex(of: flag), arguments.indices.contains(i + 1) else { return nil }
    return URL(filePath: arguments[i + 1], directoryHint: .isDirectory)
}

if let target = folder(after: "--snapshot") {
    SnapshotRunner.run(into: target)
} else if arguments.contains("--self-test") {
    SelfTest.run()
} else if let target = folder(after: "--launch-check") {
    LaunchCheck.run(into: target)
} else {
    LaunchProbe.prepare()
    EkimeiStudioApp.main()
}
