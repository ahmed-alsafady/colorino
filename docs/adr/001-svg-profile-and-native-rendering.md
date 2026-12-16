# ADR 001: Colorino SVG Profile with native rendering

- Status: Accepted
- Date: 2026-12-16
- Deciders: Ahmed Nasr

## Context

The coloring engine must render illustrations sharply, hit-test regions exactly after zoom and pan, clip brush strokes to regions, and export vector PDFs identically on iOS and Android. General SVG libraries (AndroidSVG, SVGKit, Macaw, SVGView) render whole documents but expose little or no per-region geometry, differ in feature support and rendering details between platforms, and add a dependency to the most critical part of the product. Writing a full SVG engine is far too large.

## Decision

Define a strict subset, the **Colorino SVG Profile v1** ([spec](../../spec/svg-profile-v1.md)): two groups (`regions`, `lineart`), absolute `M L Q C Z` path data only, explicit fill rules, filled line art, no transforms, styles, text, images or references. A content pipeline converts editor exports into the profile and validates every file. Each app reads the profile with a small, fully tested reader into native paths (`CGPath`, `android.graphics.Path`) and draws with the platform renderer. Shared fixtures define correct behaviour for both apps.

## Consequences

- Rendering, hit-testing, clipping and PDF export all use the same native path objects, so they agree by construction.
- Readers are small (about a hundred lines of path parsing) and easy to test.
- Artists must follow two-layer conventions and expand strokes in their editor; the normalizer refuses what it cannot convert safely.
- Features outside the profile (gradients, text) need a profile v2 and reader support in both apps first.
