# ios/

Native iOS app: Swift + SwiftUI, iOS 17 minimum. Built in Milestone 01a.

```
ios/
  Colorino.xcodeproj        app target
  Colorino-Info.plist       launch frame keys, merged with the generated Info.plist
  Colorino.storekit         StoreKit test products for the packs (the Run scheme uses it; no App Store Connect needed)
  Colorino/
    ColorinoApp.swift       composition root, launch options, navigation
    Design/                 brand tokens in Swift, sticker buttons, fonts, the logo mark and splash
    Catalog/                bundled books, sections and packs (content/catalog.json), page loading, thumbnails
    Screens/                tabs: Color (home), Books (sections, filters), My Art; Book and Coloring screens
    Shop/                   StoreKit 2 packs behind the parental gate, locked-page screen
    Parent/                 parental gate, settings (language, sound, vibration), print and share
    Services/               sound effects, saved preferences
    Resources/              fonts (OFL), Assets.xcassets (logo, icon, launch), sounds
    ColoringModel.swift     one page's state, gestures, autosave, missed spots
    PrivacyInfo.xcprivacy   privacy manifest: no tracking, no data collected, required-reason APIs
  ColorinoUITests/          UI tests on the simulator
  ColorinoKit/              local Swift package (engine, no UI)
    Sources/
      ColoringCore          artwork model, commands, undo, reconcile, geometry, hit-testing, stroke capture
      SVGProfile            strict Colorino SVG Profile v1 reader and the illustration manifest
      ColoringRender        CoreGraphics renderer, live-stroke drawing, vector PDF export
      ArtworkStorage        atomic save with last-good backup
      ContentCatalog        catalog rules and page access (spec/catalog-v1.md)
    Tests/                  run spec/fixtures through the engine
```

Compared with the planned layout in the [architecture](../docs/TECHNICAL_ARCHITECTURE.md#31-ios-modules-one-local-swift-package-colorinokit), PDF export lives in `ColoringRender` (it is the same draw function), and the screen, design system and localization stay in the app target until Phase 2 gives them more than one screen.

## Run

- Open `Colorino.xcodeproj` in Xcode 16 or later and run the `Colorino` scheme.
- Engine tests on a Mac: `swift test --package-path ios/ColorinoKit`.
- UI tests: run the scheme's tests on an iPhone simulator. DEBUG builds accept `--reset-artworks` (start with no saved artwork, no recent colors and color ideas on), `--color-ideas on|off`, `--language en|ar`, `--no-splash`, `--skip-parental-gate`, `--open-page <illustration_id>`, `--tab color|books|art|shop`, and `--fake-store` with optional `--owned <product ids, comma separated>` (an in-memory store instead of StoreKit).
- Purchases: run the app from Xcode and the scheme's `Colorino.storekit` answers instead of the App Store, so packs can be bought, refunded and restored in the simulator (Debug > StoreKit > Manage Transactions). Before release, create the same product ids as non-consumables in App Store Connect.

## App structure

Splash, then Home (books and recent pages), a Book (its pages), and the Coloring screen. The parent area (language, sound, vibration, credits) and printing or sharing sit behind a parental gate that stays open for five minutes once passed. Bundled pages and books come from `content/`; regenerate the starter pages with `npm run generate:starter` in `tools/content-pipeline` and the sounds with `python3 tools/sounds/synthesize.py`.

CI (`.github/workflows/ios.yml`) runs both on macOS for every pull request that touches `ios/`, `spec/` or `content/`.
