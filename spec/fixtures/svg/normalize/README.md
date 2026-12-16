# Normalizer fixtures

- `editor_export.svg`: a realistic editor export (Inkscape-style layers, a plain public DOCTYPE, transforms, `rect`/`circle`/`ellipse`/`polygon`, inline styles, relative commands, arcs, `H`/`V`, a hidden item). `colorino-content normalize` must turn it into a valid profile file with regions `sky`, `sun`, `hill`, `pond` (the hidden item is dropped), with geometry shifted so the viewBox starts at 0,0.
- `stroked_lineart.svg`: line art drawn with a stroke. The normalizer must refuse it with `normalize.stroke_needs_expansion`, because only the artist's editor can expand strokes faithfully.
