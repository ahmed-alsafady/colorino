# Colorino drawn pages v1

Status: **normative**. Version 1, December 2026. Decision record: [ADR 017](../docs/adr/017-draw-and-trace.md).

A **drawn page** is a coloring page the child draws themselves on a blank page in the Draw tab. When they tap **Color it!**, the app turns their pen lines into an ordinary [Colorino SVG Profile v1](svg-profile-v1.md) page: every closed shape becomes a region, and the lines become the line art. From then on the coloring engine, saving, My Art, thumbnails and printing treat it like any other page. Like name pages ([name-pages-v1.md](name-pages-v1.md)), drawn pages are built and stored on the device and never leave it.

The key words MUST, MUST NOT, SHOULD and MAY are used as in RFC 2119.

## 1. Drawing

- The page is always `0 0 1200 1600` (portrait, like the bundled pages), white, shown aspect-fitted like any page (profile §7). Drawing never zooms in v1.
- The child draws **pen lines** with one finger or a stylus (the touch routing of profile §9.1 applies; two fingers do nothing). A line is the list of touch points in SVG units, each rounded to 1 decimal. A tap leaves a line of one point (a dot).
- Two pen sizes: **thin** 12 and **thick** 24 SVG units wide. Lines are always drawn in `#3E3654`, so the page looks like a real coloring page.
- The **eraser** removes every whole line that the eraser touch passes within `width / 2 + 12` units of. Undo and redo cover adding and erasing lines.
- Limits: at most 500 lines and 2,000 points per line. A line that reaches 2,000 points ends there and the next point starts a new line. When 500 lines are reached, drawing stops and the pencil is shown as full.
- Points closer than 2 units to the line's previous kept point are dropped while drawing.

## 2. Files on the device

Each drawn page is a folder `DrawnPages/<page_id>/` in the app's private storage, next to saved artwork:

| File | What it is |
|---|---|
| `drawing.json` | The pen lines (section 3). The source of truth. |
| `<page_id>.svg`, `manifest.json` | The built page (section 5), present once the child has tapped Color it! at least once. |

`page_id` is `drawn_` followed by 12 random lower-case hex digits. The folder is written atomically (temporary folder, then rename), so a page is either complete or absent.

## 3. drawing.json

Schema: [`schemas/drawing-v1.schema.json`](schemas/drawing-v1.schema.json).

```json
{
  "drawing_version": 1,
  "page_id": "drawn_3f9a0c1d2e4b",
  "page_version": 2,
  "lines": [{ "width": 12, "points": [[300, 300], [900, 300], [900, 900]] }],
  "built_lines": [{ "width": 12, "points": [[300, 300], [900, 300]] }],
  "created_at": "2026-12-18T18:00:00Z",
  "updated_at": "2026-12-18T18:05:00Z"
}
```

`page_version` is the `version` of the built page, `0` before the first build. `built_lines` (optional, same shape as `lines`) are the lines the built page was made from; it is absent before the first build and is what section 6 calls the old drawing. Unknown fields are kept when the app rewrites the file.

## 4. Finding the shapes

Everything after 4.1 is integer arithmetic, so both apps produce exactly the same regions. Fixtures: [`fixtures/drawn/regions.json`](fixtures/drawn/regions.json) give pen lines and the expected region ids and path data, which MUST match exactly. Reference: `tools/content-pipeline/src/drawn/regions.ts`.

### 4.1 Grid

The page is divided into square **cells** of size `c` (4 units first, section 4.5): `cols = 1200 / c`, `rows = 1600 / c`, cell `(i, j)` covering `[i·c, (i+1)·c) × [j·c, (j+1)·c)` with its centre at `((i + 0.5)·c, (j + 0.5)·c)`.

A cell is **blocked** when its centre is within `width / 2 + 16` units of any segment of any line (a one-point line is a segment from the point to itself). The extra 16 units close small gaps a child leaves between lines.

Distance is computed exactly so, in double precision and in this order: with segment `a → b`, `dx = bx − ax`, `dy = by − ay`, `len2 = dx·dx + dy·dy`; `t = 0` when `len2 = 0`, else `t = ((px − ax)·dx + (py − ay)·dy) / len2` clamped to `[0, 1]`; `ex = px − (ax + t·dx)`, `ey = py − (ay + t·dy)`; blocked when `ex·ex + ey·ey ≤ r·r` with `r = width / 2 + 16`. Implementations MUST NOT fuse multiply-adds here.

### 4.2 Enclosed areas

The free (not blocked) cells form areas, joined through their 4 neighbours (left, right, up, down). Areas are numbered in the row-major order of their first cell (row by row from the top, each row from the left):

- An area that touches the edge of the grid is **outside**: it belongs to the page background.
- An area with fewer than `ceil(2400 / c²)` cells (150 at `c = 4`) is too small to color.
- Every other area becomes a region, `shape_01`, `shape_02`, … in that order, up to 300 regions; later areas are left out.

### 4.3 Growing into the lines

Every cell not yet in a region or the outside (blocked cells, and areas left out) joins one by a breadth-first search: start with every region and outside cell, in row-major order, in one first-in-first-out queue; take cells from the front and give each unlabelled neighbour, in the order left, right, up, down, the taken cell's label, adding it to the back. So each region reaches to about the middle of its outline, under the line art (profile §4.3), and neighbouring regions never overlap.

### 4.4 Region outlines

A region's path is the outline of its cells. Each cell side whose neighbour across it is not in the region (or off the grid) is a directed edge with the region on its right: top `(i, j) → (i+1, j)`, right `(i+1, j) → (i+1, j+1)`, bottom `(i+1, j+1) → (i, j+1)`, left `(i, j+1) → (i, j)`, in grid corners.

Edges are sorted by start corner `y`, then `x`, then direction (east, south, west, north). Each unused edge in that order starts a loop: from the end of the current edge, take the unused edge leaving that corner that turns right, else goes straight, else turns left; the loop closes when the preferred choice is its first edge. Outer outlines run clockwise on screen and holes counter-clockwise.

Each loop is written from its first corner as `M x y`, then `L x y` at every corner where the direction changes, then `Z`, coordinates being grid corners times `c` (whole numbers). Loops follow each other in the order they were started, separated by single spaces. Regions use `fill-rule="nonzero"`.

### 4.5 Busy drawings

If the region paths together have more than 30,000 coordinate pairs, sections 4.1 to 4.4 run again with `c = 8`, and then `c = 16`; the last result is used. This keeps the page inside the profile's limits (profile §6).

## 5. Building the page

- **Regions**: section 4, in order, each labelled `"Shape N"` / `"شكل N"` (N from 1) with default color `#FFFFFF`.
- **Line art**: one path per pen line, `fill="#3E3654"`, `fill-rule="nonzero"`: the line stroked `width` wide with round caps and joins by the platform's stroker (`CGPath.copy(strokingWithWidth:)` on iOS, `Paint.getFillPath` on Android). A one-point line is a circle of diameter `width`, written as four cubic Béziers. Because strokers differ slightly between platforms, line art is not part of the fixtures; the page is stored once built (section 6), so this never moves anything under a child's coloring.
- **Output** follows name pages §5.3: absolute `M L Q C Z` only, at most 3 decimals, every subpath closed, slivers under 1 square unit dropped, geometry clamped to the viewBox. The SVG MUST pass the profile reader.
- **Manifest**: `illustration_id` = page id, `version` = `page_version`, title `{ "en": "My drawing", "ar": "رسمتي" }`, license owner `Colorino` with terms `"Drawn by a child on this device."`, the SHA-256 of the SVG bytes. A drawing with no regions is not built (the profile needs at least one region): the app keeps the child on the drawing and asks them to close a shape.

## 6. Drawing more

After coloring, the child may go back to the pencil (**Draw more**). Tapping Color it! again builds the page again with `page_version` one higher, and moves the saved coloring across:

1. Label the grid of the old drawing (`built_lines`) and of the new one (section 4, same `c` for both: the new drawing's).
2. Each new region takes the fill of the old region that shares the most cells with it (ties: the lower old region number). Old region cells under the page background count as the background.
3. Each brush or eraser stroke moves to the new region that shares the most cells with its old region; a stroke whose old region shares no cell with any new region is moved to `orphaned` (artwork format §5).
4. The page background keeps its fill and strokes.
5. The artwork is saved with the new `illustration_version` before the new page is opened.

If `lines` equal `built_lines` (nothing was drawn or erased since the last build), Color it! opens the existing page without building it again.

## 7. Privacy and sharing

A drawing is the child's own work. It stays on the device, like artwork. Printing or sharing it is a grown-up action behind the parental gate, like every page.

## 8. Versioning

`drawing_version` is 1. A change that an existing reader would misread needs a new version and a new spec file.
