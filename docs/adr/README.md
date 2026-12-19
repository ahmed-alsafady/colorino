# Architecture decision records

Short records of significant decisions: context, decision, consequences. A decision changes only through a new ADR that supersedes the old one.

| ADR | Decision | Status |
|---|---|---|
| [001](001-svg-profile-and-native-rendering.md) | Colorino SVG Profile with native rendering, no SVG library | Accepted |
| [002](002-minimum-os-versions.md) | iOS 17 and Android API 26 minimum; targetSdk tracks Google Play | Accepted |
| [003](003-brush-clipped-to-starting-region.md) | Brush strokes clipped to the starting region; eraser semantics | Accepted |
| [004](004-kids-category-age-band.md) | Apple Kids Category, 6–8 band, provisionally | Provisional |
| [005](005-in-app-language-switch.md) | In-app English/Arabic switch with full RTL | Accepted |
| [006](006-local-first-backend-staging.md) | Local-first, no Firebase SDK; backend staged to Phase 5 | Accepted |
| [007](007-monorepo-and-git-workflow.md) | Private monorepo, pull-request workflow, secret scanning | Accepted |
| [008](008-artwork-persistence.md) | Artwork as atomic JSON files, reconciled on open | Accepted |
| [009](009-vector-pdf-export.md) | Vector PDF export through the shared renderer | Accepted |
| [010](010-brand-identity.md) | Brand identity: logo, Arabic name, mascot, fonts, palette, splash, sound defaults | Accepted |
| [011](011-page-background-target.md) | The page background is a colorable target with the reserved id `background` | Accepted |
| [012](012-rino-splash.md) | Splash: Rino draws the logo, then it bounces; every launch, parent switch to turn off (amends ADR 010) | Accepted |
| [013](013-sections-styles-and-packs.md) | Tabs, book sections, classic and modern styles, paid packs with StoreKit 2 behind the parental gate | Accepted |
| [015](015-ipad-layout.md) | iPad layout follows the window's size classes, not the device; larger regular-width sizes; iPad UI tests in CI | Accepted |
| [016](016-apple-pencil.md) | Apple Pencil colors and wins over fingers; a resting palm never paints; no pressure in v1 | Accepted |
| [017](017-draw-and-trace.md) | Draw tab: the child's own drawing becomes a page on the device; trace-the-dots pages | Accepted |
| [018](018-build-my-book.md) | Build My Book: pictures placed on pages become coloring pages; books print whole | Accepted |

Template: [000-template.md](000-template.md).
