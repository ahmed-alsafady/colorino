// swift-tools-version: 6.0
import PackageDescription

// ColorinoKit: the coloring engine and its building blocks.
// Targets are added step by step through Milestone 01a (see docs/TECHNICAL_ARCHITECTURE.md §3.1).
let package = Package(
    name: "ColorinoKit",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v17),
        .macOS(.v14), // lets `swift test` run the engine tests on a Mac host
    ],
    products: [
        .library(name: "ColoringCore", targets: ["ColoringCore"]),
    ],
    targets: [
        // Pure Swift (Foundation only): artwork model, commands, undo history,
        // reconcile, geometry, view transform and hit-testing rules.
        .target(name: "ColoringCore"),
        .testTarget(name: "ColoringCoreTests", dependencies: ["ColoringCore"]),
    ],
    swiftLanguageModes: [.v6]
)
