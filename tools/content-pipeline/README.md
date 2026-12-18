# Content pipeline (`colorino-content`)

TypeScript CLI that validates and normalizes illustrations for the [Colorino SVG Profile v1](../../spec/svg-profile-v1.md). It is also the **reference implementation** of the shared rules (path parsing, curve flattening, hit-testing, view transform, artwork reconciling) and runs every fixture in `spec/fixtures/`.

Requires Node.js 22.12+ (CI uses the version in `/.nvmrc`).

```sh
npm ci
npm test                      # vitest, all fixtures
npm run typecheck
npm run validate:content      # all of content/illustrations, name templates and free names
npm run generate:name-templates  # redraw content/name-templates

npx colorino-content validate <dir> [--previous old/manifest.json] [--strict]
npx colorino-content check-svg <file.svg>
npx colorino-content check-artwork <artwork.json...>
npx colorino-content normalize <export.svg> --id <id> --version <n> --out <dir> [--manifest old.json]
npx colorino-content hittest <file.svg> <x> <y> [--tolerance <svg units>]
```

| Source | Role |
|---|---|
| `src/xml/xml-tree.ts` | Strict XML reading (no DOCTYPE/entities) |
| `src/profile/` | Profile rules, path-data parser, SVG validator |
| `src/manifest/` | Manifest schema and cross-checks |
| `src/geometry/` | Flattening (Wang's formula), winding test, hit-testing, view transform |
| `src/artwork.ts` | Artwork validation and reconcile |
| `src/normalize/` | Editor export to profile conversion |
| `scripts/generate-samples.ts` | Redraws the two sample illustrations |
| `scripts/check-hittest-with-chromium.cjs` | Optional independent check of hit-test fixtures with Chromium |

Dependencies: saxes (ISC), svgpath (MIT), ajv + ajv-formats (MIT), commander (MIT); dev: typescript (Apache 2.0), vitest (MIT), tsx (MIT).
