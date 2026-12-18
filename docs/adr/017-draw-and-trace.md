# ADR 017: Draw your own page and trace-the-dots pages

- Status: Accepted (mockups and plan approved by Ahmed on 2026-12-18)
- Date: 2026-12-18
- Deciders: Ahmed Nasr

## Context

After testing the app, Ahmed asked for two things: children want to draw their own picture and then color it, in a tab of its own; and pages like the splash, where a faint outline is drawn over, with dots to follow instead of a shadow. Every page today is a [Colorino SVG Profile](../../spec/svg-profile-v1.md) file whose regions are drawn by us, and the engine, saving, My Art and printing all depend on that. There is no backend ([ADR 006](006-local-first-backend-staging.md)) and no third-party graphics library ([ADR 001](001-svg-profile-and-native-rendering.md)).

## Decision

- **A Draw tab** between Books and My Art, with a blank page, the child's own drawings, and a shelf of trace pages.
- **Drawn pages are built on the device into ordinary profile pages**, like name pages ([ADR 014](014-name-pages.md)). The child draws pen lines; Color it! finds the closed shapes on a grid of 4-unit cells (closing gaps up to about 30 units), writes each shape as a region and each line as line art, and opens the page in the normal coloring screen. Rules: [spec/drawn-pages-v1.md](../../spec/drawn-pages-v1.md).
- **Region finding is integer grid arithmetic with exact fixtures**, so iOS and Android find the same shapes. Region edges are stair-steps under the line art, which hides them; only where a gap was closed can a small step show.
- **Draw more** keeps the coloring: fills and strokes move to the new shapes that overlap the old ones most.
- **Trace pages** are bundled pages with a `trace.json` of guide lines, drawn by a script from the same points as their line art. Two levels: dotted lines and 1-2-3 numbered dots. A line counts as traced when 85% of its checkpoints have the child's line within 40 units, so wobbly lines count. Rules: [spec/trace-pages-v1.md](../../spec/trace-pages-v1.md).
- **Free**: drawing and the 12 starter trace pages are free. Letters (ABC, أ ب ت) may come later as a pack.
- **Order of work:** iOS first, Android after iOS is finished, passing the same fixtures.

## Alternatives considered

- **A raster flood fill when the child taps**: simple, but it leaves the vector engine, makes printing raster and needs a second coloring engine.
- **Exact vector shapes from the lines (planar arrangement and boolean operations)**: smooth region edges, but heavy, and boolean operations differ between platforms, so no shared fixtures.
- **Tracing any bundled page**: their outlines are too detailed for small children; simple pages drawn for tracing work better.

## Consequences

- Lines are always dark plum; colored pens are not offered, so the page looks like a real coloring page.
- Very busy drawings use coarser cells (8 or 16 units) to stay inside the profile's limits.
- Drawn pages are kept on the device only, like artwork; deleting the app deletes them until Phase 5 adds backup.
