# Colorino

*Little colors. Big imagination.*

Colorino is a native iOS and Android coloring app for children aged about 2–10, with printable PDF pages for parents. English and Arabic, with full right-to-left support.

| Area | Path | Status |
|---|---|---|
| Specification (SVG Profile, artwork format, schemas, fixtures) | [`spec/`](spec/README.md) | Milestone 00 |
| Illustrations | [`content/`](content/README.md) | 2 samples |
| Content pipeline CLI | [`tools/content-pipeline/`](tools/content-pipeline/README.md) | Milestone 00 |
| iOS app (Swift, SwiftUI, iOS 17+) | [`ios/`](ios/README.md) | Milestone 01a |
| Android app (Kotlin, Compose, API 26+) | [`android/`](android/README.md) | Milestone 01b |
| Backend, admin | [`backend/`](backend/README.md), [`admin/`](admin/README.md) | Phase 5 |
| Documentation and ADRs | [`docs/`](docs/README.md) | |

Start with [docs/TECHNICAL_ARCHITECTURE.md](docs/TECHNICAL_ARCHITECTURE.md) and [spec/svg-profile-v1.md](spec/svg-profile-v1.md).

## Quick start

```sh
cd tools/content-pipeline
npm ci
npm test
npm run validate:content
```

## Rules of the road

- `main` always builds; work on short branches and merge by pull request after CI passes.
- The spec is the contract: change it by pull request, together with both platforms' tests.
- Never commit secrets, signing material or real Firebase config files. gitleaks runs on every push.
- Proprietary; see [LICENSE](LICENSE).
