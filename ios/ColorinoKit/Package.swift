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
        .library(name: "SVGProfile", targets: ["SVGProfile"]),
    ],
    targets: [
        // Pure Swift (Foundation only): artwork model, commands, undo history,
        // reconcile, geometry, view transform and hit-testing rules.
        .target(name: "ColoringCore"),
        .testTarget(name: "ColoringCoreTests", dependencies: ["ColoringCore"]),
        // Strict reader for the Colorino SVG Profile v1 (spec/svg-profile-v1.md),
        // built on Foundation's XMLParser. Not a general SVG engine.
        .target(name: "SVGProfile", dependencies: ["ColoringCore"]),
        .testTarget(name: "SVGProfileTests", dependencies: ["SVGProfile", "ColoringCore"]),
    ],
    swiftLanguageModes: [.v6]
)
