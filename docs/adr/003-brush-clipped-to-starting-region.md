# ADR 003: Brush strokes clipped to the starting region

- Status: Accepted
- Date: 2026-12-16
- Deciders: Ahmed Nasr

## Context

Young children cannot keep a finger inside a shape. The product owner wants paint to stay where the child started: drawing on the dinosaur's body must not color its head or the background.

## Decision

- Every stroke belongs to exactly one region: the one under the finger at touch-down (with the nearest-edge fallback). It is clipped to that region's path, live and afterwards.
- Tap-to-fill colors one region.
- Eraser drag is a stroke painted in the region's current fill color; eraser tap clears the fill. Both are undoable commands.
- Nothing ever modifies the SVG. Details: [artwork-format-v1.md](../../spec/artwork-format-v1.md#3-strokes).

## Consequences

- Everything stays vector, so PDF export needs no raster tricks.
- A stroke cannot deliberately paint across two regions; children start a new stroke in each region.
- Strokes are drawn per region in paint order, so a later region (an eye) covers strokes on an earlier one (the head).
