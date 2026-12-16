# ADR 009: Vector PDF export through the shared renderer

- Status: Accepted
- Date: 2026-12-16
- Deciders: Ahmed Nasr

## Context

Parents print pages. Screenshots print blurry and cannot be the print master.

## Decision

- The renderer that draws the screen draws into a native PDF context (`UIGraphicsPDFRenderer`; `android.graphics.pdf.PdfDocument`). A4 portrait, 36 pt margins, aspect fit, centred.
- Blank export: default colors and line art. Colored export: fills, clipped strokes, line art.
- Tests assert page size and zero raster images; manual checks at 6400% zoom and on real printers.

## Consequences

- Screen and PDF always match.
- Android must confirm early in M01b that `Canvas.clipPath` stays vector inside `PdfDocument`; the fallback clips geometry with `Path.op(INTERSECT)`, still vector.
- Android pages are 595 × 842 pt (whole points), under 0.3 mm from exact A4.
