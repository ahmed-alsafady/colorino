# Colorino --- Milestone 01: SVG Coloring Engine

Do not build the complete app in this milestone. The goal is to prove
that the most technically important feature works reliably on both
native platforms.

## Objective

Build a small, testable SVG coloring prototype using one original
dinosaur illustration. Implement and validate the approach on iOS first,
then create equivalent behavior on Android using the same SVG asset
contract and saved-artwork format.

## Contract

This milestone implements, on both platforms, the rules in:

-   [`spec/svg-profile-v1.md`](../spec/svg-profile-v1.md): SVG reading,
    coordinates, hit-testing, gestures, rendering order.
-   [`spec/artwork-format-v1.md`](../spec/artwork-format-v1.md): fills,
    strokes, eraser, undo/redo, persistence, reconciling, PDF export.

Both apps run the shared fixtures in [`spec/fixtures/`](../spec/fixtures)
from their own test suites. The test illustration is
[`content/illustrations/dinosaur_001`](../content/illustrations/dinosaur_001);
[`stress_001`](../content/illustrations/stress_001) covers edge cases.

## Before coding (completed in Milestone 00)

1.  Inspect the repository and current project setup.
2.  Confirm the SVG rendering and hit-testing approach.
3.  Compare maintained libraries and check licenses.
4.  Explain how touch coordinates will map to SVG coordinates under
    scaling, zoom, and pan.
5.  Explain how vector-quality PDF export will work.
6.  Present the implementation plan and wait for approval.

## Test illustration

Use one original, simple dinosaur SVG with stable fillable region IDs
such as: - `body` - `head` - `tail` - `feet` - `eyes`

The SVG must have a clear viewBox and valid, closed fillable paths. Do
not use copyrighted characters or artwork.

## Required behavior

-   Render the SVG sharply at different sizes.
-   Preserve the SVG aspect ratio.
-   Tap a fillable region and change its color.
-   Provide a simple pastel palette.
-   Allow custom color selection.
-   Support brush/freehand coloring.
-   Support eraser behavior.
-   Support undo and redo.
-   Support zoom and pan.
-   Provide reset with confirmation.
-   Save artwork locally.
-   Restore artwork after closing and reopening the app.
-   Export the blank illustration as a vector-quality A4 PDF.
-   Export the colored illustration as a vector-quality A4 PDF.
-   Support English and Arabic UI labels and validate RTL behavior.

## Data rules

-   Never modify the original SVG file.
-   Save region colors separately, keyed by stable region IDs.
-   Save brush strokes separately using a documented, versioned data
    format.
-   Save illustration ID/version and last-modified timestamp.
-   Handle missing region IDs or changed illustration versions safely.

## Testing

Test at minimum: 1. Tap each fillable region. 2. Tap near boundaries and
small regions. 3. Fill regions after zooming and panning. 4. Undo and
redo multiple actions. 5. Reset artwork. 6. Save, terminate, reopen, and
restore. 7. Export blank PDF. 8. Export colored PDF including brush
strokes. 9. Verify PDF proportions and print quality. 10. Test multiple
screen sizes and Arabic/English layouts.

## Steps

M01a (iOS) and M01b (Android) each follow these steps. Each step ends with
its tests passing and a short report before the next begins.

| \# | Step | Tests that must pass |
|----|------|----------------------|
| 1 | Project setup (iOS 17 / API 26 with current targetSdk) and modules | builds in CI |
| 2 | Core model: artwork state, commands, history, schemas, reconcile | unit tests incl. random undo/redo replay; artwork fixtures |
| 3 | SVG Profile reader to native paths | parses `dinosaur_001` and `stress_001`; rejects every invalid fixture with its code |
| 4 | Renderer and fit transform | snapshot tests at small phone, large phone and tablet sizes |
| 5 | View transform, zoom/pan, hit-testing | transform fixture; exact and screen-space hit-test fixtures |
| 6 | Coloring screen: tap-to-fill, palette (12 pastels), custom colors | UI test taps each region |
| 7 | Brush and eraser with clipping; live stroke | clipping unit tests; stroke snapshots; 60 fps check |
| 8 | Undo, redo, reset with confirmation | UI test for multiple undo/redo and reset |
| 9 | Atomic save, autosave, restore, fallback, reconcile | unit tests; terminate-and-relaunch UI test |
| 10 | PDF export (blank and colored), print and share | page size, zero raster images, proportions; manual printer test |
| 11 | Language service, English/Arabic labels, RTL | snapshot tests in both languages; native-speaker review |

M01b adds: load artwork written by iOS and render it identically; confirm
`PdfDocument` keeps clipped strokes as vectors (or use the geometric
fallback); profile brush drawing on a low-end device; recreate the
activity on a language switch without losing artwork.

## Device test matrix

| Platform | Devices |
|---|---|
| iOS | iPhone SE (small), a recent Pro Max (large), one iPad; simulators plus at least one real device |
| Android | Pixel emulators at API 26 and the latest API, one small phone, one tablet emulator, at least one real low-end phone (to agree, for example 3 GB RAM on Android 8 or 9) |

## Completion report

When the milestone is complete, report: - Files created or modified. -
Libraries used and their licenses. - Implemented functionality. - Tests
executed and results. - Known limitations and edge cases. - Any
differences between iOS and Android. - Recommended next milestone.

Do not claim completion for behavior that has not been tested.
