# content/

Source illustrations, one folder per illustration under `illustrations/<illustration_id>/` with a Colorino SVG Profile v1 file and its `manifest.json` ([spec](../spec/svg-profile-v1.md)).

| Illustration | Purpose |
|---|---|
| `dinosaur_001` | The Milestone 01 test page: tail, body (with neck and a belly hole), belly, spots, feet, head, eyes. Original work, drawn from geometric primitives by [`generate-samples.ts`](../tools/content-pipeline/scripts/generate-samples.ts). |
| `cat_001`, `fish_001`, `owl_001`, `balloons_001`, `star_001`, `icecream_001`, `flower_001`, `sun_001`, `butterfly_001`, `tree_001`, `car_001`, `rocket_001`, `boat_001`, `house_001` | Starter pages. Original work, drawn from simple shapes by [`generate-starter-pages.ts`](../tools/content-pipeline/scripts/generate-starter-pages.ts). |
| `stress_001` | Engine edge cases (tiny and thin regions, evenodd and nonzero holes, nesting, shared edges, quadratic curves). Not child content. |

## Books

[`catalog.json`](catalog.json) lists the sections, paid packs and books that ship in the apps and the pages in each ([spec](../spec/catalog-v1.md), [schema](../spec/schemas/catalog-v1.schema.json)). Every child page belongs to exactly one book; `stress_001` is never listed. `npm test` in the pipeline checks this and the catalog rules.

Every child page has **color ideas**: a suggested crayon for each region and for the page background ([spec §13.1](../spec/svg-profile-v1.md#131-color-ideas)). They live in [`scripts/lib/color-ideas.ts`](../tools/content-pipeline/scripts/lib/color-ideas.ts) and the generators write them into each manifest; changing them never changes the SVG.

Pages come in two styles: **classic** (`npm run generate:starter`) and **modern** (`npm run generate:modern`), both drawn by scripts in `tools/content-pipeline/scripts/`. The pages of the paid packs (Under the Sea, Space Explorers) are **sample art** (`"sample": true` in the catalog, "SAMPLE art" in each manifest's license notes): real paid artwork must never be committed to this public repository (ADR 013).

## Name pages

Name pages are built on the device from a template and the child's name ([spec](../spec/name-pages-v1.md), [ADR 014](../docs/adr/014-name-pages.md)).

- [`name-templates/`](name-templates/): decoration pages (Rino, stars, hearts, balloons, the sea, a castle, space) with empty name boxes, drawn by [`generate-name-templates.ts`](../tools/content-pipeline/scripts/generate-name-templates.ts) (`npm run generate:name-templates`). Each folder is an ordinary illustration plus `name-template.json`, whose `style` picks how the name is drawn: plain, bent along an arch (Space Adventure), a balloon per letter (Balloon Letters) or patterns inside the letters (Pattern Letters).
- [`names/free-names.json`](names/free-names.json): Dima, Eyad and Layan, free for everyone.
- [`names/blocklist.json`](names/blocklist.json): whole words a name page refuses.

`npm run validate:content` checks them too.

## Adding an illustration

1. Draw in any editor with two layers or groups: `regions` (one closed shape per fillable area, each with a lowercase id such as `left_wing`) and `lineart` (outlines, converted with "Stroke to Path" / "Outline Stroke").
2. Export SVG, then run:
   ```sh
   cd tools/content-pipeline
   npx colorino-content normalize path/to/export.svg --id cat_001 --version 1 --out ../../content/illustrations/cat_001
   ```
3. Fill in the Arabic title and region labels in `manifest.json`, add the license, then:
   ```sh
   npm run validate:content
   ```
4. Changing a published illustration: bump `--version`, pass `--manifest` with the old manifest to keep labels, list removed ids in `retired_regions`, and validate with `--previous <old manifest.json>`.

Every illustration must be original or properly licensed for commercial use.
