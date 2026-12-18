# Colorino

*Little colors. Big imagination.*

Colorino is a native iOS and Android coloring app for children aged about 2–10, with printable PDF pages for parents. English and Arabic, with full right-to-left support.

| Area | Path | Status |
|---|---|---|
| Specification (SVG Profile, artwork, catalog, name pages, schemas, fixtures) | [`spec/`](spec/README.md) | v1, shared by both apps |
| Illustrations and books | [`content/`](content/README.md) | 27 child pages in 7 books, name page templates |
| Content pipeline CLI (validate, normalize, finger-size report) | [`tools/content-pipeline/`](tools/content-pipeline/README.md) | In use |
| iOS app (Swift, SwiftUI, iOS 17+) | [`ios/`](ios/README.md) | Coloring engine, books, My Art, shop, name pages, print, iPad and Apple Pencil |
| Android app (Kotlin, Compose, API 26+) | [`android/`](android/README.md) | Not started: Milestone 01b, after iOS is finished |
| Backend, admin | [`backend/`](backend/README.md), [`admin/`](admin/README.md) | Phase 5 |
| Documentation and ADRs | [`docs/`](docs/README.md) | ADRs 001–016 |

Start with [docs/TECHNICAL_ARCHITECTURE.md](docs/TECHNICAL_ARCHITECTURE.md) and [spec/svg-profile-v1.md](spec/svg-profile-v1.md).

## Quick start

```sh
cd tools/content-pipeline
npm ci
npm test
npm run validate:content
npx colorino-content measure ../../content/illustrations --catalog ../../content/catalog.json
```

The iOS app opens in Xcode 16 or later (`ios/Colorino.xcodeproj`); see [ios/README.md](ios/README.md).

## Rules of the road

- `main` always builds; work on short branches and merge by pull request after CI passes.
- The spec is the contract: change it by pull request, together with both platforms' tests.
- Never commit secrets, signing material or real Firebase config files. gitleaks runs on every push.
- Proprietary; see [LICENSE](LICENSE).
