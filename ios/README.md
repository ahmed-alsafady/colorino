# ios/

Native iOS app: Swift + SwiftUI, iOS 17 minimum. Created in Milestone 01a.

Planned layout ([architecture](../docs/TECHNICAL_ARCHITECTURE.md#31-ios-modules-one-local-swift-package-colorinokit)):

```
ios/
  Colorino.xcodeproj        thin app target: composition root, M01 demo screen
  ColorinoKit/              local Swift package
    Package.swift
    Sources/ColoringCore, SVGProfile, ColoringRender, ArtworkStore, PDFExport, ColoringUI, DesignSystem, Localization
    Tests/                  run spec/fixtures through the engine
```

CI (`.github/workflows/ios.yml`) starts building once `ios/ColorinoKit/Package.swift` exists.
