# Colorino --- Technical Architecture

> Status: approved December 2026. This document replaces the earlier
> proposal. Decisions are recorded as ADRs in [`adr/`](adr/README.md);
> the binding technical contract for illustrations and artwork is in
> [`spec/`](../spec/README.md).

Colorino is two native apps that share one written specification, not
shared code. Until Phase 5 there is no server: the apps are fully local,
and the specification, fixtures and content tools in this monorepo keep
the two platforms consistent.

## 1. Repository

```
colorino/
  spec/                     the contract both apps obey (profile, artwork format, schemas, fixtures)
  content/illustrations/    source SVG + manifest per illustration
  tools/content-pipeline/   TypeScript CLI: validate, normalize, reference geometry
  ios/                      Xcode app + local Swift package ColorinoKit (from M01a)
  android/                  Gradle multi-module project (from M01b)
  backend/                  empty until Phase 5
  admin/                    empty until Phase 5
  docs/                     product docs and ADRs
  .github/workflows/        CI: tools, iOS, Android, secret scan
```

Each app stays independently buildable. See [ADR 007](adr/007-monorepo-and-git-workflow.md).

## 2. Platforms and minimum versions

| | Minimum | Target |
|---|---|---|
| iOS | iOS 17 | latest Xcode / iOS SDK |
| Android | API 26 (Android 8.0) | `targetSdk` and `compileSdk` follow the current Google Play requirement (API 36 since 31 August 2026) |

Every library must support these minimums. See [ADR 002](adr/002-minimum-os-versions.md).

## 3. Layers on both apps

Dependencies only point downward:

1. **UI**: SwiftUI views / Compose screens. Display state, send user
   intents. No business rules.
2. **ViewModels**: one per screen. iOS `@Observable` on the main actor;
   Android `ViewModel` + `StateFlow`.
3. **Domain and engine**: pure models and logic: artwork state, commands,
   undo history, transforms, hit-testing rules, reconciling. No UI
   framework imports, so it is unit-testable.
4. **Platform services**: SVG profile reader, renderer, PDF exporter,
   print/share, artwork store, language service.
5. **Data sources behind interfaces**: `CatalogRepository`,
   `IllustrationAssetSource`, `ArtworkRepository`, `EntitlementService`.
   Milestone 01 ships local implementations only; a CDN or Firebase plugs
   in later without touching layers 1--3.

### 3.1 iOS modules (one local Swift package, `ColorinoKit`)

| Target | Contains | Depends on |
|---|---|---|
| ColoringCore | Artwork state, commands, history, schemas, reconcile, geometry types | Foundation |
| SVGProfile | Reads profile SVG + manifest into `CGPath` regions and line art | ColoringCore, CoreGraphics |
| ColoringRender | Renderer for any `CGContext`; view transform; hit tester | SVGProfile |
| ArtworkStore | File persistence actor, autosave | ColoringCore |
| ContentCatalog | Catalog of books, sections and packs; consistency rules; page access ([catalog-v1.md](../spec/catalog-v1.md)) | Foundation |
| PDFExport | A4 PDF writer, print and share helpers | ColoringRender |
| ColoringUI | Canvas view, gestures, toolbar, palette | all above |
| DesignSystem, Localization | Tokens, fonts, language service | --- |

The Xcode app target is thin: composition root, dependency wiring and the
M01 demo screen.

### 3.2 Android modules

| Module | Type | Contains |
|---|---|---|
| `:core:coloring-model` | Pure Kotlin/JVM | Artwork state, commands, history, kotlinx.serialization schemas, reconcile, path model and geometry (flattening, point-in-region, distance) |
| `:core:svg-profile` | Android library | Reads profile SVG + manifest into `android.graphics.Path` regions |
| `:core:coloring-render` | Android library | Renderer for any `Canvas`; `Matrix` view transform |
| `:core:artwork-store` | Android library | Atomic file persistence, autosave |
| `:core:pdf-export` | Android library | `PdfDocument` A4 writer, `PrintManager`, share via `FileProvider` |
| `:core:designsystem`, `:core:l10n` | Android library | Theme, fonts, language service |
| `:feature:coloring` | Android library | Compose canvas screen + ViewModel |
| `:app` | Application | Hilt wiring, M01 demo |

Gradle uses a version catalog and convention plugins so every module
shares `minSdk 26` and the current Play-required `targetSdk`.

## 4. Coloring engine

The full rules are normative in the spec; this is the summary.

| Concern | Approach | Spec |
|---|---|---|
| SVG format | Colorino SVG Profile v1: `g#regions` + `g#lineart`, absolute M/L/Q/C/Z paths only, explicit fill rules, filled line art, strict validation | [svg-profile-v1.md](../spec/svg-profile-v1.md) |
| Rendering | Small in-house reader into native paths, drawn with CoreGraphics / `android.graphics.Canvas`. One draw function for screen, thumbnails and PDF | §10 |
| Coordinates | `screen = T(pan) · S(zoom) · F(fit) · svg`; touches inverted to SVG units; zoom 1--6×; pan keeps 25% of the artwork visible | §7 |
| Hit-testing | Top-most region containing the point (with its fill rule), else nearest edge within 12 pt | §8 |
| Brush | Clipped to the region where the stroke started; RDP-simplified, midpoint-smoothed, stored in SVG units | [artwork-format-v1.md](../spec/artwork-format-v1.md) §3 |
| Eraser | Drag: stroke painted in the region's current fill; tap: clears the fill. Pure vector | §3.5 |
| Undo/redo | Command pattern over an immutable state; 100 steps per session | §4 |
| Persistence | One JSON file per artwork, atomic writes, last good copy, reconcile on open | §5--6 |
| PDF | Same renderer into a PDF page; A4, 36 pt margins, aspect fit; zero raster images | §7 |

### 4.1 Performance plan

- Parsed paths are built once per illustration and cached in memory.
- If plain vector redraw misses 60 fps while drawing, the committed
  picture (fills and finished strokes) is rendered into a bitmap at the
  current zoom; the live stroke and line art are drawn as vectors on top.
  During a pinch the bitmap is scaled; on release it is re-rendered.
  Bitmap capped at 4096 px per side.
- Measured with Instruments and Android Studio's profiler (Perfetto) on
  the agreed minimum devices.

## 5. Content

- Every illustration lives in `content/illustrations/<id>/` as a profile
  SVG plus `manifest.json` (bilingual title and region labels, default
  colors, SHA-256, license). See [svg-profile-v1.md §13](../spec/svg-profile-v1.md#13-manifest).
- Artists draw in any editor with two layers, `regions` and `lineart`.
  `colorino-content normalize` converts the export;
  `colorino-content validate` must pass before anything ships. CI
  validates all content on every change.
- Stable region ids; removed ids are listed in `retired_regions`; a
  changed SVG gets a higher `version`.
- Milestone 01 bundles illustrations inside the apps.

### 5.1 Later catalog data model (Phase 5)

Catalog metadata is published as a static, versioned JSON catalog. Its
records follow the earlier proposal: categories, books, illustrations,
products and app config, with fields such as `bookId`, `title.en`,
`title.ar`, `description.en`, `description.ar`, `categoryId`,
`ageRange`, `isFree`, `storeProductId`, `coverUrl`, `illustrationIds`,
`pageCount`, `published`, `contentVersion`. Stable ids and versioned
asset paths; never rely on array order as identity. Large binaries live
in object storage.

## 6. Local persistence

- Artwork: JSON files are the source of truth (`Application Support` on
  iOS, `filesDir` on Android). See [artwork-format-v1.md §6](../spec/artwork-format-v1.md#6-storage-and-autosave).
- Settings: `UserDefaults` (iOS), DataStore Preferences (Android).
- Phase 2 adds an index database (SwiftData, Room) that can always be
  rebuilt from the files.

## 7. Backend staging

See [ADR 006](adr/006-local-first-backend-staging.md).

| Stage | Backend | Why |
|---|---|---|
| M00 to Phase 4 | None | Sample and free books are bundled. Artwork, PDFs and settings are local. |
| First paid books, bundled | None | StoreKit 2 verifies signed transactions on the device; Play Billing purchases are acknowledged by the app. Acceptable while premium files ship inside the app. |
| Phase 5: downloadable catalog and premium assets | Firebase on the Blaze plan, with a budget alert | Hosting serves the static catalog; Cloud Storage holds assets; one Cloud Function verifies purchases (App Store Server Library, Play Developer API) and returns short-lived signed download URLs. Firestore and Auth serve the admin tool only. |

The kids' app keeps no Firebase SDK even in Phase 5: it talks to the
catalog and the function over plain HTTPS. Cloud Storage for Firebase and
Cloud Functions require the Blaze plan.

## 8. Purchases and entitlements

- iOS: StoreKit 2. Android: Google Play Billing.
- While premium books ship inside the app, on-device verification is
  used (StoreKit 2 signed transactions; Play purchase acknowledgement).
- From Phase 5, entitlements for downloadable content are granted only
  after server-side verification.
- The entitlement model supports individual books now and subscriptions
  later. Platform purchases are independent at first; cross-platform
  ownership can come later with optional parent accounts.
- Never treat a client-side `isPremium` value as authoritative for
  server-delivered content.

## 9. Localization and RTL

See [ADR 005](adr/005-in-app-language-switch.md).

- Android: `AppCompatDelegate.setApplicationLocales` with
  `autoStoreLocales`; on Android 13+ this is the system per-app language.
- iOS: an in-app `LanguageService` stores the choice, sets
  `\.locale` and `\.layoutDirection` at the SwiftUI root, and looks up
  strings from the chosen language's bundle so every label updates
  without restart. It also writes `AppleLanguages` so system-owned
  screens follow after the next launch (known limitation).
- Leading/trailing everywhere; mirror directional icons; never mirror the
  canvas, illustration, palette order or logo.
- Fonts: Nunito (English) and Tajawal (Arabic), SIL Open Font License,
  bundled.
- Western digits (0--9) by default in both languages.

## 10. PDF and printing

- Generated from the vector source and saved artwork by the same
  renderer as the screen. Blank: default colors plus line art. Colored:
  fills, clipped strokes, line art.
- A4 portrait, 36 pt margins, aspect fit.
- Native print/share: `UIPrintInteractionController`, `ShareLink`;
  `PrintManager`, `FileProvider` + `ACTION_SEND`.
- Export buttons sit on the M01 demo screen; from Phase 4 they move behind
  the parent gate.

## 11. Libraries

The engine uses only platform frameworks. Third-party code is limited to
well-known, permissively licensed tooling compatible with iOS 17 and API
26. Versions are pinned when each project is created, and licenses are
rechecked then.

| Platform | Library | Use | License |
|---|---|---|---|
| iOS | SwiftUI, CoreGraphics, UIKit, PDFKit, Foundation | UI, rendering, PDF, XML | Apple SDK |
| iOS | Swift Testing, XCTest / XCUITest | tests | Apple SDK |
| iOS | swift-snapshot-testing | snapshot tests (test target only) | MIT |
| iOS | SwiftLint | style (build tool only) | MIT |
| Android | Jetpack Compose (BOM), Material 3, Activity, Lifecycle ViewModel | UI | Apache 2.0 |
| Android | AndroidX Core (`PathParser`, `AtomicFile`), AppCompat (per-app locales) | paths, safe files, language | Apache 2.0 |
| Android | DataStore Preferences, Hilt, kotlinx.serialization, kotlinx.coroutines | settings, DI, JSON, async | Apache 2.0 |
| Android | JUnit 5, Turbine, Robolectric, Roborazzi | tests | EPL 2.0 / Apache 2.0 / MIT / Apache 2.0 |
| Android | Spotless + ktlint, detekt | style | Apache 2.0 / MIT / Apache 2.0 |
| Tools | Node.js LTS, TypeScript | content pipeline | MIT / Apache 2.0 |
| Tools | saxes, svgpath, ajv, ajv-formats, commander | XML, path conversion, JSON Schema, CLI | ISC / MIT |
| Tools | vitest, tsx | tests, running TypeScript | MIT |
| CI | GitHub Actions, gitleaks | build, test, secret scanning | MIT |

Not used: any SVG rendering library (AndroidSVG, SVGKit, Macaw,
SVGView), Firebase SDKs, analytics or crash SDKs. Room and SwiftData
arrive in Phase 2; Coil, WorkManager and billing libraries arrive with the
features that need them. The earlier plan listed `svgo` for the pipeline;
it was not needed, because `svgpath` plus the in-house normalizer covers
the conversions.

## 12. Admin dashboard (Phase 5)

A minimal authorized dashboard should eventually support: admin
authentication and role checks; create/edit categories and books; upload
SVG and cover assets; preview illustrations; run the same validator as
the CLI; set free/premium status and store product ids; edit English and
Arabic metadata; publish/unpublish; manage content versions. Admin
functions are never exposed to public clients.

## 13. Security and operations

- No secrets embedded in apps or committed to the repository; gitleaks in
  CI.
- XML readers never resolve entities or load DTDs; illustration hashes
  are checked before use.
- From Phase 5: strict backend security rules, least-privilege admin
  access, secure purchase verification, controlled asset publishing,
  backups and a documented content recovery process, separate
  development, staging and production environments.
- Crash/error monitoring only after a child-privacy review.

## 14. Decision status

| # | Decision | Status |
|---|---|---|
| 1 | SVG renderer and hit-testing on iOS | Decided: native CoreGraphics, in-house profile reader ([ADR 001](adr/001-svg-profile-and-native-rendering.md)) |
| 2 | SVG renderer and hit-testing on Android | Decided: native `Canvas`/`Path`, in-house geometry ([ADR 001](adr/001-svg-profile-and-native-rendering.md)) |
| 3 | Shared SVG feature subset | Decided: Colorino SVG Profile v1 ([spec](../spec/svg-profile-v1.md)) |
| 4 | Brush stroke format and clipping | Decided: clipped to starting region, stroke v1 ([ADR 003](adr/003-brush-clipped-to-starting-region.md)) |
| 5 | Local persistence and migration | Decided: JSON files + reconcile ([ADR 008](adr/008-artwork-persistence.md)) |
| 6 | Backend data model and security rules | Deferred to Phase 5 ([ADR 006](adr/006-local-first-backend-staging.md)) |
| 7 | Purchase verification | Staged: on-device first, server in Phase 5 ([ADR 006](adr/006-local-first-backend-staging.md)) |
| 8 | PDF generation | Decided: shared renderer into native PDF context ([ADR 009](adr/009-vector-pdf-export.md)) |
| 9 | Admin dashboard framework and hosting | Open (Phase 5) |
