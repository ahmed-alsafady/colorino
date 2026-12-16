# spec/

The contract both apps and the content pipeline obey. When code and spec disagree, the spec wins until it is changed by pull request.

| Path | What it is |
|---|---|
| [svg-profile-v1.md](svg-profile-v1.md) | Colorino SVG Profile v1: file rules, coordinates, hit-testing, rendering order, error codes, manifest. |
| [artwork-format-v1.md](artwork-format-v1.md) | Saved artwork, strokes, eraser, undo/redo, reconciling, storage, PDF export. |
| [schemas/](schemas/) | JSON Schemas (draft 2020-12) for the manifest, artwork and stroke. |
| [fixtures/svg/](fixtures/svg/) | Valid and deliberately broken SVGs with expected error codes (`cases.json`), plus normalizer inputs. |
| [fixtures/hittest/](fixtures/hittest/) | Exact and screen-space hit-test cases for `dinosaur_001` and `stress_001`. |
| [fixtures/transform/](fixtures/transform/) | Fit, matrix, pinch and pan-clamp cases. |
| [fixtures/artwork/](fixtures/artwork/) | Valid, invalid, corrupt and future artwork files, and reconcile scenarios. |

The reference implementation of every rule lives in [`tools/content-pipeline`](../tools/content-pipeline) and runs against all fixtures in CI. The iOS and Android test suites load the same fixture files from this folder.
