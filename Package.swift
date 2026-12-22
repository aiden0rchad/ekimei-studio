// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "EkimeiStudio",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "EkimeiStudio", targets: ["EkimeiStudio"]),
        .executable(name: "ekimei", targets: ["ekimei"]),
    ],
    targets: [
        // Pure drawing: SignDesign in, vector artwork out. No UI, no database.
        .target(name: "SignKit"),
        // Read-only station database, and station -> SignDesign mapping.
        .target(name: "StationKit", dependencies: ["SignKit"], resources: [.copy("Resources/stations.sqlite"), .copy("Resources/map.json")]),
        .executableTarget(name: "EkimeiStudio", dependencies: ["SignKit", "StationKit"]),
        // Command-line renderer, used for checks and batch jobs.
        .executableTarget(name: "ekimei", dependencies: ["SignKit", "StationKit"]),
        .testTarget(name: "SignKitTests", dependencies: ["SignKit"]),
        .testTarget(name: "StationKitTests", dependencies: ["StationKit"]),
    ]
)
