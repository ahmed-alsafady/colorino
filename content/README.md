# content/

Source illustrations, one folder per illustration under `illustrations/<illustration_id>/` with a Colorino SVG Profile v1 file and its `manifest.json` ([spec](../spec/svg-profile-v1.md)).

| Illustration | Purpose |
|---|---|
| `dinosaur_001` | The Milestone 01 test page: tail, body (with neck and a belly hole), belly, spots, feet, head, eyes. Original work, drawn from geometric primitives by [`generate-samples.ts`](../tools/content-pipeline/scripts/generate-samples.ts). |
| `stress_001` | Engine edge cases (tiny and thin regions, evenodd and nonzero holes, nesting, shared edges, quadratic curves). Not child content. |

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
