# Working on Colorino

Native coloring app for children (2–10): iOS in Swift/SwiftUI (iOS 17+), Android in Kotlin/Compose (API 26+, targetSdk at the current Play requirement). English and Arabic with full RTL. Local-first: no backend and no Firebase SDK until Phase 5.

## Read first

- `docs/TECHNICAL_ARCHITECTURE.md`: layers, modules, backend staging, libraries.
- `spec/svg-profile-v1.md` and `spec/artwork-format-v1.md`: the binding contract for illustrations, hit-testing, strokes, undo, persistence and PDF.
- `docs/adr/`: decisions and why. Do not reverse one without a new ADR.
- `docs/PROJECT_GUIDELINES.md`: platform, child-safety, privacy and Git rules.
- `docs/BRAND.md` and `brand/`: logo, fonts, colors, splash, sound and touch rules, and the design tokens both apps use.

## Rules

- Do not use Flutter, React Native or web wrappers. No third-party SVG library: the apps read the profile with small native readers.
- Brush strokes are clipped to the region where they start. Never modify source SVGs.
- Both apps must pass every fixture in `spec/fixtures/`. When behaviour changes, change the spec and fixtures in the same pull request.
- Ask before major architectural changes or adding dependencies; explain license, maintenance and platform support.
- No analytics, ads or third-party SDKs without a child-privacy review.
- Never commit secrets, keystores, provisioning profiles, `.env` files or real `GoogleService-Info.plist` / `google-services.json`.
- Branches and pull requests; Conventional Commits; `main` always builds.
- After each task, report changed files, tests run with results, known limitations and the next recommended task. Never claim something works without having tested it.

## Commands

```sh
cd tools/content-pipeline && npm ci
npm test                    # reference implementation against spec/fixtures
npm run typecheck
npm run validate:content    # all illustrations
npx colorino-content --help
```
