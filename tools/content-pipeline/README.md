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
npx colorino-content measure <dir> [--catalog ../../content/catalog.json] [--regions] [--json]
```

## Finger-size report (`measure`)

For every region, `measure` finds the largest circle a finger can land in and still pick that region with the exact hit-test: inside the region, not under a region painted later, and not on line art. The size is the circle's diameter in points on the reference phone canvas (360 × 520 pt, zoom 1; [spec §6](../../spec/svg-profile-v1.md#6-limits-and-warnings)).

Per page it prints the smallest spot, how many regions are under the 24 pt tap target and under 12 pt, the zoom that brings the smallest spot up to 24 pt, and the youngest age the page suits:

| Regions under 12 pt | Suits |
|---|---|
| 0–1 | ages 2+ (one small detail, such as an eye, is fine; a grown-up can zoom) |
| 2–3 | ages 4+ |
| 4 or more | ages 6+ |

With `--catalog`, it warns (`page.too_detailed_for_age`) when a book starts at a younger age than one of its pages suits. It also warns when a region is still under 24 pt at the 6× zoom limit (`region.small_at_max_zoom`) or has no spot left to tap at all (`region.covered`). These are guidance for the content team and never block publishing; a test checks that every bundled region has a spot to tap.

| Source | Role |
|---|---|
| `src/xml/xml-tree.ts` | Strict XML reading (no DOCTYPE/entities) |
| `src/profile/` | Profile rules, path-data parser, SVG validator |
| `src/manifest/` | Manifest schema and cross-checks |
| `src/geometry/` | Flattening (Wang's formula), winding test, hit-testing, view transform |
| `src/artwork.ts` | Artwork validation and reconcile |
| `src/normalize/` | Editor export to profile conversion |
| `src/measure.ts` | Finger-size report |
| `scripts/generate-samples.ts` | Redraws the two sample illustrations |
| `scripts/check-hittest-with-chromium.cjs` | Optional independent check of hit-test fixtures with Chromium |

Dependencies: saxes (ISC), svgpath (MIT), ajv + ajv-formats (MIT), commander (MIT); dev: typescript (Apache 2.0), vitest (MIT), tsx (MIT).
