# Colorino book pages v1 ("Build My Book")

Status: **normative**. Version 1, December 2026. Decision record: [ADR 018](../docs/adr/018-build-my-book.md).

In **Build My Book** (اصنع كتابي), in the Draw tab, a child makes their own coloring book. They drag pictures (a car, a balloon, a star, a traffic light…) onto a page, make them bigger or smaller, turn and flip them, and tap **Color it!**. The app turns the page into an ordinary [Colorino SVG Profile v1](svg-profile-v1.md) page, using the steps of [drawn pages](drawn-pages-v1.md), and opens it in the normal coloring screen. Pages are collected in books that can be printed whole. Books are built and stored on the device and never leave it.

The key words MUST, MUST NOT, SHOULD and MAY are used as in RFC 2119.

## 1. Page

A book page is `0 0 1200 1600` like a drawn page (drawn pages §1), white, shown aspect-fitted, never zoomed.

## 2. The picture library

The pictures ship with the app in `content/book-pieces/pieces.json`:

```json
{
  "pieces_version": 1,
  "categories": [{ "id": "go", "title": { "en": "Go", "ar": "مركبات" }, "pieces": ["car", "bus"] }],
  "pieces": [{ "id": "car", "title": { "en": "Car", "ar": "سيارة" }, "paths": ["M8 62 L8 48 C8 44 11 42 15 42 Z"] }]
}
```

- Each picture is drawn in a 100 × 100 box. `paths` holds one **subpath** per entry: an absolute `M x y`, then any number of `L x y` and `C x1 y1 x2 y2 x y`, then optionally `Z`. Numbers are unsigned decimals between 0 and 100. Separators are spaces (commas are allowed and mean the same). Nothing else is allowed.
- A subpath ending in `Z` is **closed**: it is an outline and also a **silhouette** that hides what is behind it (section 4.4). A subpath without `Z` is an open line (a balloon string, a sun's ray) and hides nothing.
- Every picture is in exactly one category; every picture has English and Arabic names. Every picture MUST give at least one region alone on a page at sizes 300 and 450 (checked by the pipeline tests).
- The pictures are original drawings made for Colorino (`tools/content-pipeline/scripts/generate-book-pieces.ts`).

## 3. Placements

A page holds up to **40** placements, in paint order (the last one is in front):

```json
{ "piece": "car", "x": 600, "y": 1250, "size": 450, "turn": 0, "flip": false }
```

| Field | Meaning |
|---|---|
| `piece` | A picture id from the library. A placement whose picture is unknown is skipped. |
| `x`, `y` | The centre of the picture's box on the page, whole units. |
| `size` | The side of the picture's box on the page, whole units, 300 to 1100. A new picture is 450. |
| `turn` | Turns of 45° clockwise, 0 to 7. |
| `flip` | Mirrored left to right (before turning). |

The app keeps every centre on the page so that the whole box is on it: `x` in `[size/2, 1200 − size/2]`, `y` in `[size/2, 1600 − size/2]` (rounded inwards to whole units). Bigger and Smaller change `size` by 20% (rounded, then clamped) around the same centre; Turn adds 1 to `turn` (mod 8); Copy adds a copy 60 units right and down, in front.

## 4. From pictures to pen lines

The page's pen lines (drawn pages §1) are made from the placements as follows. Every operation is on IEEE doubles, in exactly the order written here, without fused multiply-adds, so both apps produce identical numbers. Fixtures: [`fixtures/book/lines.json`](fixtures/book/lines.json) give placements and the exact lines expected. Reference: `tools/content-pipeline/src/book/pieces.ts`.

**Rounding** `r1(v) = floor(v · 10 + 0.5) / 10`.

### 4.1 Flattening

Each subpath becomes a list of points in the box: the `M` point; each `L` point; for each `C` from the current point `p0` with `p1 p2 p3`, the 16 points for `k = 1…16`, `t = k / 16`, `u = 1 − t`:

`x = u·u·u·x0 + 3·u·u·t·x1 + 3·u·t·t·x2 + t·t·t·x3` (multiplications left to right, then the four terms added left to right), and the same for `y`.

`Z` appends the first point again unless the last point equals it.

### 4.2 Placing

Each point `(px, py)` goes onto the page with `(c, s)` from this table, indexed by `turn` (`h = 0.7071067811865476`): `(1,0) (h,h) (0,1) (−h,h) (−1,0) (−h,−h) (0,−1) (h,−h)`.

```
dx = flip ? 50 − px : px − 50
dy = py − 50
rx = dx·c − dy·s
ry = dx·s + dy·c
k  = size / 100
X  = r1(x + rx·k),  Y = r1(y + ry·k)
```

Then consecutive equal points are merged. These placed closed subpaths are the picture's **silhouettes**.

### 4.3 Resampling

Between each pair of consecutive points `a`, `b`: `dx = bx − ax`, `dy = by − ay`, `n = ceil(sqrt(dx·dx + dy·dy) / 8)`; for `m = 1…n−1` insert `(r1(ax + dx·m / n), r1(ay + dy·m / n))` (that is `(dx·m) / n`). Then consecutive equal points are merged.

### 4.4 Hiding what is behind

A point of placement `i` is **hidden** when it is inside any silhouette of any placement after `i`. Inside is the even-odd crossing test, per silhouette: with the silhouette's points `q0…q(n−1)` and `j` running from 0 with `m` the previous index (starting at `n − 1`), the point `(px, py)` toggles inside when `(qj.y > py) ≠ (qm.y > py)` and `px < (qm.x − qj.x)·(py − qj.y) / (qm.y − qj.y) + qj.x`. A point outside the silhouette's bounding box is outside.

Walking a subpath's resampled points:

- Visible points are kept in the current line.
- Going from a visible point `a` to a hidden point `b`, the **edge point** is found by 12 halvings: `lo = a`, `hi = b`; `mid = ((lo.x + hi.x) / 2, (lo.y + hi.y) / 2)`; `hi = mid` if `mid` is hidden, else `lo = mid`. `(r1(lo.x), r1(lo.y))` ends the current line.
- Going from a hidden point `a` to a visible point `b`, the same search with `lo = b`, `hi = a` gives the point that starts a new line, before `b`.
- Hidden points are dropped. A line with fewer than 2 points after merging equal neighbours is dropped.

### 4.5 Lines

Every line is 12 units wide (a thin pen). Lines come in placement order, then subpath order, then the order they were found. A line longer than 2,000 points is cut into lines of 2,000 points, each next one starting with the previous one's last point. At most 500 lines are kept.

## 5. Building the page

The pen lines are built exactly as a drawn page (drawn pages §4–§5) with one change: the extra closing radius (`gap`, drawn pages §4.1) is **4** instead of 16, because the outlines are closed already. Regions are `shape_01`… labelled `"Shape N"` / `"شكل N"`; the manifest title is `{ "en": "My book page", "ar": "صفحة من كتابي" }` with terms `"Made by a child on this device."`. A page with no region is not built; the app asks the child to make a picture bigger.

**Moving pictures after coloring** follows drawn pages §6, with the lines of `built_pieces` as the old drawing and gap 4. If `pieces` equal `built_pieces`, Color it! opens the existing page.

## 6. Files on the device

Everything lives under `MyBooks/` in the app's private storage, next to saved artwork:

| Path | What it is |
|---|---|
| `MyBooks/books/<book_id>.json` | A book (6.1). |
| `MyBooks/pages/<page_id>/page.json` | A page's placements (6.2). The source of truth. |
| `MyBooks/pages/<page_id>/<page_id>.svg`, `manifest.json` | The built page, once Color it! was tapped. |

`book_id` is `book_` and `page_id` is `bookpage_`, each followed by 12 random lower-case hex digits. Each file or page folder is written atomically (temporary file or folder, then rename). Unknown fields are kept when the app rewrites a file.

### 6.1 Book

```json
{ "book_version": 1, "book_id": "book_3f9a0c1d2e4b", "title": "Cars", "color": "peach",
  "pages": ["bookpage_0a1b2c3d4e5f"], "created_at": "2026-12-19T12:00:00Z", "updated_at": "2026-12-19T12:05:00Z" }
```

`title` is optional; without it the app shows "My book N" / "كتابي N" by the book's place on the shelf. `color` is a brand pastel (`lavender`, `mint`, `peach`, `butter`, `sky`). `pages` is the order of pages in the book, at most 30. A page id listed without a page folder is skipped.

### 6.2 Page

```json
{ "book_page_version": 1, "page_id": "bookpage_0a1b2c3d4e5f", "book_id": "book_3f9a0c1d2e4b", "page_version": 1,
  "pieces": [{ "piece": "car", "x": 600, "y": 1250, "size": 450, "turn": 0, "flip": false }],
  "built_pieces": [{ "piece": "car", "x": 600, "y": 1250, "size": 450, "turn": 0, "flip": false }],
  "created_at": "2026-12-19T12:00:00Z", "updated_at": "2026-12-19T12:05:00Z" }
```

`page_version` is the built page's `version`, 0 before the first build. `built_pieces` are the placements the built page was made from, absent before the first build.

## 7. Printing a book

**Print my book** makes one vector PDF (artwork format §7): one A4 page per book page, in book order, each blank or as colored (the grown-up chooses), with the book's title as the PDF title. Pages not yet built are left out. Printing and sharing are grown-up actions behind the parental gate, like every page.

## 8. Removing

Removing a book or a page is a grown-up action behind the parental gate, with a confirmation. It deletes the files and every saved coloring of the pages.

## 9. Versioning

`pieces_version`, `book_version` and `book_page_version` are 1. A change an existing reader would misread needs a new version and a new spec file. New pictures can be added to the library at any time; a picture MUST NOT be removed or redrawn once shipped, because saved pages refer to it and are rebuilt from it.
