# Colorino trace pages v1

Status: **normative**. Version 1, December 2026. Decision record: [ADR 017](../docs/adr/017-draw-and-trace.md).

A **trace page** shows a picture as a faint dotted outline. The child starts at the green dot and follows the dots with their finger. When every line is traced, the clean outlines appear and the page opens for coloring like any other. Two levels:

- **Dotted lines** (`dots`), for little ones: the outline is drawn as dots close together.
- **1-2-3 dots** (`numbers`), for older children: only numbered stops are shown, joined by straight lines in number order.

The key words MUST, MUST NOT, SHOULD and MAY are used as in RFC 2119.

## 1. Files

| Path | What it is |
|---|---|
| `content/trace/trace-pages.json` | The pages in shelf order (section 2). Schema: [`trace-pages-v1.schema.json`](schemas/trace-pages-v1.schema.json). |
| `content/trace/<page_id>/` | An ordinary illustration folder (profile SVG and `manifest.json`) plus `trace.json` (section 3). |

Page ids match `^trace_[a-z0-9_]{1,40}$`. The pages are drawn by `tools/content-pipeline/scripts/generate-trace-pages.ts` (`npm run generate:trace`), which builds the line art from the same points as the guide lines. Trace pages are free and are not part of the catalog.

## 2. trace-pages.json

```json
{ "trace_pages_version": 1, "pages": [{ "page_id": "trace_ball", "level": "dots" }, { "page_id": "trace_letter_a", "level": "dots", "shelf": "abc" }] }
```

`shelf` (optional, default `pictures`) is the Draw-tab shelf: `pictures`, `abc` (English capitals A–Z, ids `trace_letter_<a-z>`) or `arabic` (the 28 Arabic letters in their isolated forms, ids `trace_arabic_<name>`). A letter's lines are its strokes in writing order (Arabic right to left, dots after the body; a dot is a small ring of radius 22 that a tap covers). Its one region, `letter`, is a bubble letter around the strokes.

## 3. trace.json

Schema: [`trace-page-v1.schema.json`](schemas/trace-page-v1.schema.json).

```json
{
  "trace_version": 1,
  "page_id": "trace_boat",
  "version": 1,
  "level": "numbers",
  "lines": [
    { "closed": true, "points": [[280, 900], [920, 900], [800, 1080], [400, 1080]] },
    { "closed": true, "points": [[620, 860], [620, 400], [900, 840]] }
  ]
}
```

- `page_id` and `version` equal the illustration's.
- `lines` are traced in order, 1 to 12 of them. Each is a polyline in SVG units through `points`; a `closed` line also runs from its last point back to its first. Its **length** `L` is the sum of its pieces.
- On a `dots` page the points are close together and follow the outline. On a `numbers` page they are the numbered stops.

## 4. Showing the guide

### 4.1 Dots

A point at arc length `s` is found by walking the pieces from the first point. **Spaced points** with spacing `D` sit at `s = k·D` for `k = 0 … floor(L / D)`, except that a closed line stops before a point with `L − k·D < D/2` (`k > 0`), and an open line adds its last point when `L − floor(L/D)·D ≥ D/2`.

On a `dots` page every line shows its spaced points with `D = 40`, as dots of radius 10 in `#6B6480`. The current line's dots are full strength and the later lines' at 35%. The current line's first point has a green (`#1F9D8A`) start dot of radius 20 and an arrow pointing along the line.

### 4.2 Numbers

On a `numbers` page each stop is a dot of radius 14, and the stops are numbered from 1 across all lines in order. Each number is centred 44 units from its stop, away from the middle (mean) of all stops; a stop on the middle has its number straight above. Numbers are Nunito ExtraBold 52 units high in `#3E3654`, in Western digits in both languages. The current line's first stop is green.

Fixtures: [`fixtures/trace/guides.json`](fixtures/trace/guides.json) give dot positions and number positions (tolerance 1e-6). Reference: `tools/content-pipeline/src/trace/trace.ts`.

## 5. Checking a line

The child's touches leave **ink** (24 units wide, `#6A4FE0`), kept as polylines in SVG units. Each line has hidden **checkpoints**: its spaced points with `D = 12`. A checkpoint is **covered** when some ink segment (or a one-point ink dot) lies within 40 units of it, measured as in drawn pages §4.1. A line is **traced** when `covered · 100 ≥ 85 · checkpoints`.

Only ink drawn while a line is current counts for that line. The app checks after each ink stroke ends. A traced line turns solid, and the next line becomes current. When the last line is traced the page is **finished**: Rino celebrates and the page opens for coloring, showing its own clean line art in place of the ink.

**Show me how.** When a trace page opens, and again each time the next line becomes current, a finger travels the current line from its start at a steady pace (`min(3, max(1.2, length / 600))` seconds), leaving a soft trail, then everything fades out over 0.6 s. It never counts as ink, and it clears at once when the child touches the page. The automatic plays are skipped under Reduce Motion; a **Show me how** button replays it at any time.

**Print and share.** Behind the parental gate, the trace page's print sheet offers the usual colored and blank pages plus **Dots to trace on paper**: an A4 PDF of the page's dots (or numbered stops) with green starts, to print or save and share.

A **Skip** button opens the page for coloring at any time. Undo removes the last ink stroke of the current line. Trace progress is not saved; the coloring is saved like any page's.

Fixtures: `fixtures/trace/guides.json` `coverage` gives strokes against one line and the expected covered count, total and result (exact).

## 6. Checks

In the content pipeline (`colorino-content validate-trace`, part of `npm run validate:content`):

| Code | Rule |
|---|---|
| `trace.list_schema` / `trace.schema` | The files match their schemas. |
| `trace.duplicate_id` | Page ids in the list are unique. |
| `trace.unknown_page` | Every listed page has a folder. |
| `trace.missing` | Every page folder has `trace.json`. |
| `trace.level_mismatch` | The list's level equals `trace.json`'s. |
| `trace.id_mismatch` | `page_id` equals the folder name and the illustration id; `version` equals the illustration's. |
| `trace.outside` | Every point lies inside the viewBox. |
| `trace.closed_too_short` | A closed line has at least 3 points. |
| `trace.line_too_short` | On a `dots` page every line is at least 80 units long. |
| `trace.off_line` | Every checkpoint lies on the page's line art, so the finished page draws exactly what was traced. |
| `trace.too_many_stops` | A `numbers` page has at most 30 stops. |

The illustration itself must pass every profile and manifest rule.

## 7. Versioning

`trace_version` and `trace_pages_version` are 1. A change that an existing reader would misread needs a new version and a new spec file.
