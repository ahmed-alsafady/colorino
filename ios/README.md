# ios/

Native iOS app: Swift + SwiftUI, iOS 17 minimum. Built in Milestone 01a.

```
ios/
  Colorino.xcodeproj        app target: composition root and the M01 coloring screen
  Colorino/                 SwiftUI screen, model, touch input, language service, strings
  ColorinoUITests/          UI tests on the simulator
  ColorinoKit/              local Swift package (engine, no UI)
    Sources/
      ColoringCore          artwork model, commands, undo, reconcile, geometry, hit-testing, stroke capture
      SVGProfile            strict Colorino SVG Profile v1 reader and the illustration manifest
      ColoringRender        CoreGraphics renderer, live-stroke drawing, vector PDF export
      ArtworkStorage        atomic save with last-good backup
    Tests/                  run spec/fixtures through the engine
```

Compared with the planned layout in the [architecture](../docs/TECHNICAL_ARCHITECTURE.md#31-ios-modules-one-local-swift-package-colorinokit), PDF export lives in `ColoringRender` (it is the same draw function), and the screen, design system and localization stay in the app target until Phase 2 gives them more than one screen.

## Run

- Open `Colorino.xcodeproj` in Xcode 16 or later and run the `Colorino` scheme.
- Engine tests on a Mac: `swift test --package-path ios/ColorinoKit`.
- UI tests: run the scheme's tests on an iPhone simulator. DEBUG builds accept `--reset-artworks` (start with no saved artwork) and `--language en|ar`.

CI (`.github/workflows/ios.yml`) runs both on macOS for every pull request that touches `ios/`, `spec/` or `content/`.
