# Colorino --- Milestone 00: Foundations

Goal: set up the repository, the shared contract and the tools so that
Milestone 01 can build the coloring engine on iOS and Android against the
same specification and test data.

## Scope

| Item | Where | Status |
|---|---|---|
| Private monorepo layout, `.gitignore` for Xcode, Gradle and Node, README, proprietary license, CODEOWNERS | repository root | done |
| CI: tools (Linux), iOS (macOS, runs once the Xcode project exists), Android (Linux, runs once the Gradle project exists), gitleaks secret scanning | `.github/workflows/` | done |
| SVG Profile v1 and artwork format v1 specifications | `spec/*.md` | done |
| JSON Schemas: illustration manifest, artwork v1, stroke v1 | `spec/schemas/` | done |
| Sample illustrations: `dinosaur_001` (tail, body, belly, spots, feet, head, eyes) and `stress_001` (tiny, thin, holes, nesting, adjacency, quadratic curves) | `content/illustrations/` | done |
| Content pipeline CLI: `validate`, `check-svg`, `check-artwork`, `normalize`, `hittest` | `tools/content-pipeline/` | done |
| Shared fixtures: valid and invalid SVGs with error codes, hit-test points (SVG and screen space), transform cases, artwork files, reconcile scenarios | `spec/fixtures/` | done |
| ADRs for the December 2026 decisions | `docs/adr/` | done |
| Project documents updated with the decisions | `docs/` | done |
| Branch protection on `main` | GitHub settings | see the M00 pull request: needs a GitHub plan that supports it for private repositories, or a manual setting |

Deferred (stretch): the **coverage check** that rasterizes regions and
line art and reports enclosed white areas no region covers. It needs a
rasterizer in the pipeline (for example `@resvg/resvg-js`, MPL 2.0, tool
only) and is planned before the first real content batch.

## Exit criteria

- CI green on the M00 pull request.
- `colorino-content validate content/illustrations` passes both samples.
- Every file in `spec/fixtures/svg/invalid/` is rejected with its
  expected error code.

## How to run

```sh
cd tools/content-pipeline
npm ci
npm test                    # all pipeline tests, against spec/fixtures
npm run typecheck
npm run validate:content    # validates content/illustrations
npx colorino-content --help
```
