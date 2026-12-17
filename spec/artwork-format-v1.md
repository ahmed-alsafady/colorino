# Colorino artwork format v1 and coloring behaviour

Status: **normative** for Milestone 01. Version 1, December 2026.

This document defines how a child's coloring is represented, edited, saved and exported on both platforms. The source illustration is never modified: everything here lives beside it. Rendering, coordinates and hit-testing are in [svg-profile-v1.md](svg-profile-v1.md).

## 1. Artwork document

One JSON document per artwork. Schema: [`schemas/artwork-v1.schema.json`](schemas/artwork-v1.schema.json).

```json
{
  "schema_version": 1,
  "artwork_id": "3f2a7c1e-8b4d-4e6f-9a1b-2c3d4e5f6a7b",
  "illustration_id": "dinosaur_001",
  "illustration_version": 1,
  "view_box": [0, 0, 1200, 1600],
  "created_at": "2026-12-16T12:00:00Z",
  "updated_at": "2026-12-16T12:05:30Z",
  "fills": { "body": "#A8E6CF", "head": "#B9A7F5" },
  "strokes": [],
  "orphaned": { "fills": {}, "strokes": [] }
}
```

| Field | Meaning |
|---|---|
| `schema_version` | Always 1 for this format. A reader that finds a higher number MUST NOT open or overwrite the file (`artwork.newer_schema`). |
| `artwork_id` | UUID, also the folder name. |
| `illustration_id`, `illustration_version` | The illustration and version this artwork was last reconciled with. |
| `view_box` | The illustration viewBox the strokes were drawn on. |
| `created_at`, `updated_at` | UTC ISO-8601 (`Z`). `updated_at` changes on every user edit. |
| `fills` | Region id to `#RRGGBB`. A missing region uses its manifest `default_color`. The key `background` is the page background ([svg-profile-v1.md §8.1](svg-profile-v1.md#81-page-background)); missing means white. |
| `strokes` | Ordered list, oldest first (section 3). |
| `orphaned` | Fills and strokes for regions the installed illustration no longer has (section 5). Never deleted automatically. |
| `strokes_need_review` | Optional. `true` when the geometry changed incompatibly; the app hides strokes until the content team resolves it. |

Rules:

- Colors are sRGB `#RRGGBB`; writers use upper case.
- **Unknown fields MUST be preserved** on read and write, at every level, so an older app never strips data a newer app added.
- Coordinates are SVG units with 2 decimals.

## 2. Fills

- Tap-to-fill sets `fills[region] = color`.
- Tapping a region with the color it already has records nothing.
- Eraser tap removes `fills[region]`, returning the region to its default color.
- The page background is a target like any region, with the id `background` and the default color white. A tap that picks no region but lands inside the viewBox fills it.

## 3. Strokes

Schema: [`schemas/stroke-v1.schema.json`](schemas/stroke-v1.schema.json).

```json
{
  "id": "0b6e9a52-1c1d-4f0e-8d3a-5f1b2a3c4d5e",
  "tool": "brush",
  "region_id": "body",
  "color": "#A9DDF5",
  "width": 14.5,
  "points": [380.0, 880.0, 400.25, 890.5]
}
```

### 3.1 Starting region and clipping

- On touch-down with the brush or eraser, hit-test the start point (with the nearest-edge fallback). The result is the stroke's `region_id`. No region means no stroke.
- Every stroke is clipped to its region's path when drawn, live and afterwards. Paint never crosses into another region or the background, whatever the finger does next. A stroke that starts on the page background has `region_id` `background`, is clipped to the viewBox and is drawn under every region. ([ADR 003](../docs/adr/003-brush-clipped-to-starting-region.md))

### 3.2 Capture

- Points are converted to SVG units as they arrive. iOS also reads coalesced touches.
- Width is chosen on screen and stored in SVG units: `width = screenWidthPt / (s·zoom)`. Zooming in therefore gives finer strokes.
- Provisional brush sizes: small 8 pt, medium 16 pt, large 28 pt (tuned during M01 testing).
- A stroke holds at most 4,000 points. A longer drag ends that stroke at its 4,000th raw point and continues as a new stroke with the same tool, color, width and region, starting at that same point so there is no gap.

### 3.3 Finishing a stroke

On finger-up, in this order:

1. Simplify with Ramer–Douglas–Peucker at 0.5 SVG units. The first and last points are always kept. Between two kept points, the point farthest from the *segment* joining them (the distance to that point when they coincide) is kept only if it is strictly farther than 0.5; ties keep the lowest index.
2. Round coordinates to 2 decimals, halves away from zero, writing `0` instead of `-0`.
3. Store the stroke and record an `AddStroke` command.

Fixture: [`fixtures/strokes/finish.json`](fixtures/strokes/finish.json) gives raw drags and the exact stored points, plus long drags and where they split. Both apps must reproduce it exactly.

### 3.4 Drawing a stroke

Both apps draw the stored points the same way, so a stroke looks the same everywhere:

- One point: a filled circle of diameter `width`.
- Two points: a straight line.
- More: `M p0`, then for each `i` in `1 … n−2`: `Q p_i mid(p_i, p_{i+1})`, then `L p_{n−1}`.
- Round caps and round joins; stroke width `width`.

### 3.5 Eraser

- **Eraser drag** creates a stroke with `"tool": "eraser"` and `"color": null`, clipped to its region and painted in that region's *current* fill color (its default color when unfilled). It visually removes brush paint. If the region is refilled later, erased areas follow the new color automatically.
- **Eraser tap** removes the region's fill (section 2).
- The eraser cannot remove line art, and nothing ever changes the SVG.

## 4. Editing commands and undo/redo

Artwork state is an immutable value (`fills` + ordered `strokes`). Every change is a command that can apply and revert itself.

| Command | Apply | Revert |
|---|---|---|
| `Fill(region, from, to)` | `fills[region] = to` | restore `from` (absent if it was absent) |
| `ClearFill(region, from)` | remove `fills[region]` | restore `from` |
| `AddStroke(stroke)` | append | remove last |
| `Reset(previousState)` | empty `fills` and `strokes` | restore the snapshot |

- History keeps the last 100 commands. A new command clears the redo stack.
- History lives for the coloring session only. After a restart the artwork is restored but undo starts empty.
- Reset asks for confirmation and is still undoable in the session.
- Required test: replay random command sequences; undoing everything returns exactly the starting state, and redoing everything returns exactly the end state.

## 5. Reading and reconciling

On open:

1. Read `artwork.json`. If it is unreadable or invalid, fall back to `artwork.prev.json`. If both fail, show a friendly error and keep the files for diagnosis.
2. If `schema_version` is higher than supported, refuse to open or overwrite it.
3. Migrate step by step by `schema_version` (none yet for v1).
4. Reconcile with the installed illustration version:
   - Combine live and orphaned data; a live fill wins over an orphaned fill for the same region.
   - Fills and strokes whose region exists go live; the rest go to `orphaned`. The page background (`background`) always exists.
   - Orphaned strokes that come back are placed before the live strokes (they were drawn earlier).
   - If `view_box` differs: when the old version is in the manifest's `geometry_compatible_with`, adopt the new viewBox and set `strokes_need_review = false`; otherwise keep the old viewBox and set `strokes_need_review = true`.
   - Set `illustration_version` to the installed version.

Reconciling never deletes anything. Known limitation: geometry changes that keep the same viewBox are not detected automatically; the content team must not move a region's shape without retiring its id.

Fixtures: [`fixtures/artwork/`](fixtures/artwork/) with [`expectations.json`](fixtures/artwork/expectations.json) and [`reconcile/scenarios.json`](fixtures/artwork/reconcile/scenarios.json).

## 6. Storage and autosave

| | iOS | Android |
|---|---|---|
| Artwork | `Application Support/Artworks/<artwork_id>/artwork.json` | `filesDir/artworks/<artwork_id>/artwork.json` |
| Last good copy | `artwork.prev.json` beside it | same |
| Thumbnail | `thumbnail.png`, regenerated, never authoritative | same |
| Settings (language, last palette) | `UserDefaults` | DataStore Preferences |

- One writer per platform (a Swift actor; a single-threaded coroutine writer on Android). Writes never run on the main thread.
- Atomic write: write a temp file, flush, rename over the old file (`Data.write(options: .atomic)`; `AtomicFile`). Before each write, the previous file becomes `artwork.prev.json`.
- Autosave 1 second after the last change, on every undo or redo, when leaving the screen, and immediately when the app goes to the background (iOS scene phase `.background` with a background task; Android `ON_STOP`).
- Milestone 01 lists artworks by scanning the folder. Phase 2 adds an index database (SwiftData, Room) that can always be rebuilt from these files; the JSON stays the source of truth.

## 7. Vector PDF export

PDFs are drawn by the same renderer as the screen, straight into a PDF page, so fills, strokes and lines are vector paths. A screenshot or bitmap is never the print master.

- A4 portrait: 595.28 × 841.89 pt on iOS; Android `PdfDocument` takes whole points, so 595 × 842 pt (under 0.3 mm difference).
- 36 pt (12.7 mm) margins. The artwork is aspect-fitted into the content box and centred, never stretched.
- **Blank export**: every region in its default color, then line art. Equivalent to the original SVG.
- **Colored export**: the full paint order of [svg-profile-v1.md §10](svg-profile-v1.md#10-rendering), including clipped brush and eraser strokes.
- Metadata: title (illustration title in the current language), creator "Colorino".
- Automated check: page size, and zero raster images in the file. Manual check: zoom to 6400% in a desktop viewer; print on an inkjet and a laser printer and measure margins.
- Android risk checked first in M01b: whether `Canvas.clipPath` stays vector in `PdfDocument`. Fallback: clip geometry ourselves (`Paint.getFillPath` to outline the stroke, then `Path.op(INTERSECT)` with the region), still pure vector.

## 8. Cross-platform proof

Each platform's test suite performs this scripted session on `dinosaur_001` and writes the result to `fixtures/artwork/written-by-ios/` or `written-by-android/`:

1. Fill `body` `#A8E6CF`, `head` `#B9A7F5`, `tail` `#FFBFA8`.
2. Brush stroke in `body`, width 14.5, points `380,880 400.25,890.5 430.75,905 460,915.25`, color `#A9DDF5`.
3. Eraser stroke in `body`, width 24, points `410,895 440.5,905.25`.
4. Fill `feet` `#FFE49A`, then undo, then redo.

Each suite then loads the other platform's file and must render it identically to its own (snapshot comparison with a small per-pixel tolerance).
