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
        .library(name: "ColoringRender", targets: ["ColoringRender"]),
        .library(name: "ArtworkStorage", targets: ["ArtworkStorage"]),
        .library(name: "ContentCatalog", targets: ["ContentCatalog"]),
        .library(name: "NamePages", targets: ["NamePages"]),
        .library(name: "DrawTrace", targets: ["DrawTrace"]),
        .library(name: "BookMaker", targets: ["BookMaker"]),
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
        // CoreGraphics renderer: one draw function for screen, thumbnails and PDF.
        .target(name: "ColoringRender", dependencies: ["ColoringCore", "SVGProfile"]),
        .testTarget(name: "ColoringRenderTests", dependencies: ["ColoringRender", "SVGProfile", "ColoringCore"]),
        // Saved artwork on disk: atomic writes, last-good backup, fallback on read.
        .target(name: "ArtworkStorage", dependencies: ["ColoringCore"]),
        .testTarget(name: "ArtworkStorageTests", dependencies: ["ArtworkStorage", "ColoringCore"]),
        // The catalog of books, sections and paid packs, its consistency rules
        // and page access (spec/catalog-v1.md). Foundation only.
        .target(name: "ContentCatalog"),
        .testTarget(name: "ContentCatalogTests", dependencies: ["ContentCatalog"]),
        // Name pages (spec/name-pages-v1.md): name rules, layout, and the
        // CoreText generator that writes a profile page from a template.
        .target(name: "NamePages", dependencies: ["ColoringCore", "SVGProfile"]),
        .testTarget(name: "NamePagesTests", dependencies: ["NamePages", "SVGProfile", "ColoringCore"]),
        // Drawn pages (spec/drawn-pages-v1.md) and trace pages
        // (spec/trace-pages-v1.md): shapes from pen lines, building and
        // storing the page, and checking a traced line.
        .target(name: "DrawTrace", dependencies: ["ColoringCore", "SVGProfile", "NamePages"]),
        .testTarget(name: "DrawTraceTests", dependencies: ["DrawTrace", "SVGProfile", "ColoringCore"]),
        // Build My Book (spec/book-pages-v1.md): the picture library, placed
        // pictures turned into pen lines, and books on disk.
        .target(name: "BookMaker", dependencies: ["ColoringCore", "SVGProfile", "DrawTrace"]),
        .testTarget(name: "BookMakerTests", dependencies: ["BookMaker", "DrawTrace", "SVGProfile", "ColoringCore"]),
    ],
    swiftLanguageModes: [.v6]
)
