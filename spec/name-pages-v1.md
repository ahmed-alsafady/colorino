# Colorino name pages v1

Status: **normative**. Version 1, December 2026. Decision record: [ADR 014](../docs/adr/014-name-pages.md).

A **name page** is a coloring page that shows a child's name in big bubble letters. The app builds it on the device from a **page template** (decorations drawn by our content scripts), a bundled font a grown-up picks and the name they typed. The result is an ordinary [Colorino SVG Profile v1](svg-profile-v1.md) file plus manifest, saved on the device. From then on the coloring engine, saving, My Art, thumbnails and printing treat it like any other page: nothing in them knows it was generated.

The name never leaves the device (section 7).

The key words MUST, MUST NOT, SHOULD and MAY are used as in RFC 2119.

## 1. Files

| Path | What it is |
|---|---|
| `content/name-templates/<template_id>/` | One page template: a profile SVG and `manifest.json` (an ordinary illustration holding only the decorations) plus `name-template.json` (section 3). Schema: [`name-template-v1.schema.json`](schemas/name-template-v1.schema.json). |
| `content/names/free-names.json` | The names everyone may color for free (section 6). Schema: [`free-names-v1.schema.json`](schemas/free-names-v1.schema.json). |
| `content/names/blocklist.json` | Words a name page refuses (section 2.3). |
| Fonts | The name fonts of section 5.5, bundled in each app. The files are never modified. |

## 2. Names

A parent types each name. Before anything is drawn, each name is normalized and checked. The result is the name drawn on the page, its script and its letter count.

### 2.1 Normalizing

In this order:

1. Apply Unicode NFC.
2. Replace the apostrophe look-alikes `’ ‘ ʼ ʹ` with `'`, and the dashes `‐ ‑ ‒ – —` with `-`.
3. Remove Arabic tatweel (U+0640), Arabic marks U+064B–U+065F and the superscript alef U+0670. Harakat are too small to color.
4. Replace every run of white space with one space, then trim spaces from both ends.
5. Latin names only: make the first letter of each word upper case (a word starts at the beginning or after a space or hyphen). Other letters keep what the parent typed, so `McKenzie` and `DeShawn` survive.

### 2.2 Checking

The first rule a name breaks gives its error code.

| Code | Rule |
|---|---|
| `name.empty` | Nothing is left after normalizing. |
| `name.invalid_character` | Every character is a letter of the Latin or Arabic set below, a space, a hyphen or an apostrophe. Digits, emoji, other punctuation and other scripts are refused. |
| `name.mixed_script` | All letters are Latin, or all letters are Arabic. |
| `name.bad_separator` | A space, hyphen or apostrophe sits between two letters: not first, not last, never two in a row. |
| `name.too_long` | At most 20 letters on a one-name page, 12 per name on a two-name page. Separators are not counted. Layout may also refuse a name (section 4). |
| `name.blocked` | The name is not on the blocklist (section 2.3). |

- **Latin letters:** `A–Z`, `a–z`, and the letters U+00C0–U+024F except `×` (U+00D7) and `÷` (U+00F7).
- **Arabic letters:** U+0621–U+063A, U+0641–U+064A, and `ٱ پ چ ژ ڤ ک گ ی` (U+0671, U+067E, U+0686, U+0698, U+06A4, U+06A9, U+06AF, U+06CC).

The app shows a friendly message for each code. It never tells the child why a word was refused.

### 2.3 Blocklist

`content/names/blocklist.json` lists words in **match form**: lower case, with Latin accents removed (NFD, marks dropped), and in Arabic with `أ إ آ ٱ` written `ا`, `ة` written `ه`, and `ى` written `ي`.

A name is blocked when, in match form, the whole name with its separators removed, or any single word of it (split at spaces, hyphens and apostrophes), equals a listed word. Only whole words match, so ordinary names that contain a listed word inside them are never refused. The list is a safety net: a grown-up types every custom name behind the parental gate.

Fixtures: [`fixtures/names/rules.json`](fixtures/names/rules.json).

## 3. Page templates

A template is an illustration folder (profile SVG and manifest, holding only the decorations such as Rino, stars and hearts) plus `name-template.json`:

```json
{
  "template_id": "name_stars",
  "version": 1,
  "names": 1,
  "title": { "en": "Stars and Rino", "ar": "نجوم ورينو" },
  "boxes": [[80, 470, 1040, 560]],
  "line_width": 14,
  "max_em": 440,
  "min_em": 150,
  "line_pitch": 1.05,
  "tracking_em": 0.06
}
```

| Field | Meaning |
|---|---|
| `template_id`, `version` | Equal to the illustration's `illustration_id` and `version`. |
| `names` | 1 or 2: how many names the page holds. |
| `title` | Shown in the template picker. |
| `boxes` | One `[x, y, w, h]` box per name, in SVG units, top to bottom. Each name is drawn inside its box, outline included. |
| `line_width` | Width of the letter outlines in SVG units. |
| `max_em`, `min_em` | Largest and smallest allowed font size (em) in SVG units. Short names stop growing at `max_em`; a name that only fits below `min_em` is refused. |
| `line_pitch` | Distance between the baselines of a name's two lines, in em. |
| `tracking_em` | Extra space added after every Latin letter when shaping, in em, so neighbouring outlines do not merge. Arabic uses no tracking: its letters join. |
| `style` | Optional, default `plain`. How the name is drawn: `plain` (section 4), `arc` (bent along an arch, section 4.1), `letter_balloons` (every letter in its own balloon, section 4.2) or `patterns` (stripes, dots and zigzags inside the letters, section 4.3). |
| `arc_radius` | Required with `arc`, not allowed otherwise: the radius of the arch through the middle of the box, in SVG units. |

Checks (in the content pipeline; the apps trust bundled templates):

| Code | Rule |
|---|---|
| `template.schema` | `name-template.json` matches its schema. |
| `template.id_mismatch` | `template_id` and `version` equal the illustration's. |
| `template.box_count` | There are exactly `names` boxes. |
| `template.box_outside` | Every box lies inside the viewBox. |
| `template.box_overlap` | No part (subpath) of any decoration region or line-art path has a bounding box that meets a name box, and boxes do not meet each other. Letters and decorations therefore never overlap. |
| `template.reserved_id` | No decoration region id starts with `name1_` or `name2_`. |
| `template.arc` | With `arc`: `arc_radius > h/2` and `w / (2·arc_radius) < π/2` for every box, so the arch never folds. |
| `template.style` | `letter_balloons` and `patterns` templates hold one name. |

For an `arc` template the **bent box** replaces the box in `template.box_outside` and `template.box_overlap`: the bounding box of the box after bending (section 4.1), grown by `line_width` on every side. With `R = arc_radius`, `cx = x + w/2`, `oy = y + h/2 + R`, `Ro = R + h/2`, `Ri = R − h/2` and `θm = w / (2R)`, it is `[cx − Ro·sin θm, oy − Ro, cx + Ro·sin θm, oy − Ri·cos θm]` before growing.

The decoration illustration itself must pass every profile and manifest rule.

## 4. Layout

Layout places each name in its box. It is pure arithmetic on numbers the platform's text system reports, so both apps place letters identically. Each name is laid out in its own box with the template's values.

**Shaping.** The platform shapes a line of text with the font at an em size of 1000 units, adding `tracking_em × 1000` after every Latin letter. It reports the line's **ink box** `[minX, minY, maxX, maxY]`: the bounds of all its glyph outlines, in units, with the baseline at `y = 0` and `y` pointing down. Arabic is shaped right to left by the platform; layout only sees the ink box.

**Candidates.** The one-line candidate is the whole name. Each break point gives a two-line candidate: a space (dropped) or a hyphen (kept at the end of the first line). Candidates are listed with the one-line candidate first, then the two-line candidates in reading order of their break point.

**Scale.** For a candidate with lines `i = 0 … n−1`, ink boxes `b_i`, and `P = line_pitch × 1000`:

- Each line is centred horizontally on its own ink box. The block width is `Bw = max_i (b_i.maxX − b_i.minX)`.
- The block's top is `top = min_i (b_i.minY + i·P)` and its bottom `bottom = max_i (b_i.maxY + i·P)`; `Bh = bottom − top`.
- `s = min((w − line_width) / Bw, (h − line_width) / Bh, max_em / 1000)`, where `[x, y, w, h]` is the box.

**Choice.** The candidate with the largest `s` wins; on a tie (difference under 1e-9) the earlier one wins. If the winner's `s × 1000 < min_em`, the name is refused with `name.too_long`.

**Placement.** A point `(px, py)` of line `i` (in its shaped coordinates) is drawn at `(tx_i + s·px, ty_i + s·py)` with

```
tx_i = x + w/2 − s·(b_i.minX + b_i.maxX)/2
ty_i = y + h/2 − s·(top + bottom)/2 + s·i·P
```

Fixtures: [`fixtures/names/layout.json`](fixtures/names/layout.json) give synthetic ink boxes, the template values and the expected lines, scale and origins (compare with a tolerance of 1e-6).

### 4.1 Arc

An `arc` page is laid out as above, then every point of the placed letters is bent onto an arch. With `R = arc_radius`, `cx = x + w/2` and `oy = y + h/2 + R` (the arch's centre, below the box):

```
θ = (px − cx) / R
ρ = oy − py
bent = (cx + ρ·sin θ, oy − ρ·cos θ)
```

The middle line of the box keeps its length and the name curves up in the middle, each letter leaning out from the centre. Joined Arabic letters stay joined, because the bend is one smooth map of the whole page.

Before bending, every segment of a letter outline is split into `k = min(8, max(1, ceil(c / 40)))` pieces of equal parameter length (de Casteljau), where `c` is the distance from the segment's start to its end. Then every end point and control point is bent. This keeps straight strokes curved along the arch.

Fixture: [`fixtures/names/bend.json`](fixtures/names/bend.json) gives points and their bent positions (tolerance 1e-6).

### 4.2 Letter balloons

A `letter_balloons` page puts every letter of the name in its own balloon. The **letters** are the name's characters (grapheme clusters) in reading order, without spaces, hyphens and apostrophes. Each letter is shaped on its own, so an Arabic letter shows its isolated form. `n` is the number of letters; `[x, y, w, h]` is the template's only box.

**Rows.** For `r = 1 … min(4, n)`: `c = ceil(n / r)`, `cw = w / c`, `ch = h / r` and `rx = min(0.42·cw, 0.30·ch)`. The `r` with the largest `rx` wins; on a tie (difference under 1e-9) the smaller `r`. Then `ry = 1.2·rx`.

**Slots.** Letter `j` (from 0) goes in row `i = floor(j / c)` at position `q = j − i·c`. The row holds `m = c` letters, except the last, which holds `m = n − i·c`, and is centred: its first slot starts at `x + (w − m·cw)/2`. Latin rows run left to right (slot `q`), Arabic rows right to left (slot `m − 1 − q`). The balloon's centre is

```
bx = rowStart + (slot + 0.5)·cw
by = y + i·ch + line_width/2 + ry + (q odd ? 0.05·ch : 0)
```

**Letters.** Every letter is drawn at one shared scale so that all of them look the same size: with each letter's ink box `b_j` and `L = 1.24·rx`, `Lh = 1.24·ry`,

```
s = min over j of min((L − line_width) / (b_j.maxX − b_j.minX), (Lh − line_width) / (b_j.maxY − b_j.minY), max_em / 1000)
```

If `s × 1000 < min_em` the name is refused with `name.too_long`. Letter `j` is drawn with its ink box centred on its balloon: origin `(bx − s·(b_j.minX + b_j.maxX)/2, by − s·(b_j.minY + b_j.maxY)/2)`.

**Balloon shape.** Body: an ellipse of radii `rx`, `ry` round `(bx, by)` as four cubic Béziers from the top, clockwise on screen, with control distance `0.5522847498` times the radius. Knot: the triangle `(bx, by + 0.96·ry)`, `(bx + 0.14·rx, by + ry + 0.18·rx)`, `(bx − 0.14·rx, by + ry + 0.18·rx)`, also clockwise. String (line art only): the cubic from `S = (bx, by + ry + 0.18·rx)` to `E = (bx, y + (i + 1)·ch − line_width/2)` with controls `(bx + 0.18·cw, S.y + (E.y − S.y)/3)` and `(bx − 0.18·cw, S.y + 2(E.y − S.y)/3)`.

Fixture: [`fixtures/names/balloons.json`](fixtures/names/balloons.json) gives synthetic ink boxes and the expected rows, balloon centres, radii, scale and origins (tolerance 1e-6).

### 4.3 Patterns

A `patterns` page is laid out as in section 4. Then letter `j` (from 1, in paint order) is filled with a pattern, by `(j − 1) mod 3`: diagonal **stripes**, **dots** or a **zigzag**. With `u = 0.11 × s × 1000` (`s` the layout scale) and the box's top-left corner `(x, y)` as anchor:

- Stripes: for every whole number `m`, the band of points where `((px − x) + (py − y)) / √2` lies in `[2m·u, 2m·u + u)`.
- Dots: circles of radius `0.42·u` centred at `(x + a·1.8u + (b odd ? 0.9u : 0), y + b·1.56u)` for whole numbers `a`, `b`.
- Zigzag: for every whole number `b`, the band between the zigzag line through `(x + a·u, y + 2b·u + (a even ? −0.4u : 0.4u))` (all whole `a`) and the same line moved down by `u`.

A letter's **pattern pieces** are the connected parts of the letter's outline intersected with its pattern (the platform's path boolean operations: `CGPath.intersection` and `componentsSeparated` on iOS, `Path.op` on Android). Pieces with an area under `0.35·u²` are dropped, being too small to tap. The rest follow their letter, in the order the platform returns them (section 5.1).

Because boolean operations differ a little between platforms, pattern pieces are not part of the fixtures; the generated page is stored (section 5.4), so this never changes a saved page.

## 5. Building the page

### 5.1 Regions

The page's regions are, in paint order:

1. The template's decoration regions, in their order.
2. The letters of name 1, then of name 2, in the order the text system lays out the glyphs (left to right for Latin; for Arabic, the platform's visual order).

Each **glyph with ink** becomes one region: its outline from the font, placed by the layout, with `fill-rule="nonzero"`. A glyph that stands for several letters (such as the Arabic lam-alef ligature) is one region. Spaces have no ink and no region. Hyphens and apostrophes are drawn and colored like letters. The dots of `i`, `j` and Arabic letters belong to their letter's region.

Letter region ids are `name<k>_letter_<nn>`: `k` is 1 or 2, `nn` counts from `01` in paint order. Manifest labels are `"Letter X"` and `"حرف X"`, where `X` is the text of the glyph's characters. Default color `#FFFFFF`.

Styles add regions:

- `letter_balloons`: each letter is shaped alone (section 4.2), so each letter is one region. Before the letters come the balloons, `name1_balloon_<nn>` in letter order, each its body and knot (`nonzero`), labelled `"Balloon X"` and `"بالون X"`.
- `patterns`: right after each letter region come its pattern pieces, `name1_letter_<nn>_part_<pp>` with `pp` from `01`, labelled `"Pattern on X"` and `"نقش على X"`. Paint order puts them on top of their letter, so a tap on a piece fills the piece and a tap elsewhere on the letter fills the letter. When adding a piece would pass the profile's limit of 300 regions, no more pieces are added.

### 5.2 Line art

1. The template's line art, in its order.
2. One path for the letter outlines of the whole page: every letter outline stroked with a band `line_width` wide centred on it (round joins and caps), the bands merged into one shape, drawn in `#3E3654` with `fill-rule="evenodd"` (merged contours never overlap, so even-odd fills exactly the bands). Merging hides seams where joined Arabic letters meet and where Latin outlines touch.

Letter fills reach the middle of their outline, so no unpainted seam shows (profile section 4.3).

The merged shape also takes in, when the style has them: the balloon outlines (stroked like letters) and their strings (stroked `0.6 × line_width` wide), and the outlines of pattern pieces (stroked `0.5 × line_width` wide). On an `arc` page the letters are bent before stroking, so the outline keeps an even width.

### 5.3 Output rules

The generated SVG MUST pass the profile reader. In particular, the generator:

- writes only `M`, `L`, `Q`, `C` and `Z`, absolute, with at most 3 decimals, closing every subpath;
- drops any subpath it writes whose area is under 1 square unit (stroking and merging can leave slivers), and any subpath without segments;
- keeps the template's viewBox, sets `data-colorino-id` to the page id and `data-colorino-version` to 1;
- writes a manifest with the template's decoration regions and labels, then the letters; title `{ "en": <names joined with " & ">, "ar": <names joined with " و "> }`; license owner `Colorino` with notes naming the template; and the SHA-256 of the SVG bytes.

Page ids: free names use the id in `free-names.json`; custom pages use `name_u_` followed by 12 random lower-case hex digits. Ids never contain the name.

### 5.4 Stability

A page is generated once and then stored. It is read back from its stored file, never generated again, so a font update, a template change or a different phone cannot move letters under a child's coloring. Fixing the spelling of a paid page (ADR 014) makes a new page id; the old page and its coloring are removed only after the parent confirms.

### 5.5 Fonts

The grown-up picks the font for a page. The fonts, by id:

| Id | Font file | Scripts | License |
|---|---|---|---|
| `baloo` (default) | Baloo Bhaijaan 2 ExtraBold | Latin, Arabic | SIL OFL 1.1 |
| `lemonada` | Lemonada Bold | Latin, Arabic | SIL OFL 1.1 |
| `marhey` | Marhey Bold | Latin, Arabic | SIL OFL 1.1 |
| `sniglet` | Sniglet ExtraBold | Latin | SIL OFL 1.1 |
| `luckiest` | Luckiest Guy Regular | Latin | Apache License 2.0 |

Ids never change once shipped, since stored pages record them (section 8). The free pages use `baloo`. A font offers only the scripts it covers: the apps hide Latin-only fonts while an Arabic name is typed. Layout (section 4) is the same for every font: only the ink boxes it is given differ.

Letter outlines come from the chosen font through the platform text system: CoreText on iOS (`CTLine` / `CTRun` shaping, `CTFontCreatePathForGlyph`), `Paint.getTextPath` on Android. Font files are read, never edited or re-saved, which keeps them under their original names as the OFL requires. Their licenses ship in the app's licenses screen.

Before laying out, the generator checks that the font has a glyph for every character of the name; if not, the name is refused with `name.invalid_character`.

## 6. Free names

`content/names/free-names.json` lists the pages every child may color without paying:

```json
{
  "free_names_version": 1,
  "pages": [
    { "page_id": "name_free_dima", "template": "name_stars", "names": ["Dima"] }
  ]
}
```

Page ids match `^name_free_[a-z0-9_]{1,40}$`. Checks:

| Code | Rule |
|---|---|
| `free.schema` | The file matches its schema. |
| `free.duplicate_id` | Page ids are unique. |
| `free.unknown_template` | The template exists. |
| `free.name_count` | The template's `names` equals the number of names. |
| `free.name_invalid` | Every name passes section 2 and normalizing leaves it unchanged. |
 The app generates a free page the first time it is opened and stores it like any other name page. Arabic spellings are separate entries; the app shows the free pages whose script matches its language (Arabic names in Arabic, Latin names otherwise).

## 7. Privacy

- The name is typed, stored and drawn only on the device. It is never sent to any server, analytics, crash report or log, and never used in a file or folder name.
- Generated pages live in the app's private storage next to saved artwork, so they are covered by the same backup rules.
- Printing or sharing a name page is a grown-up action behind the parental gate, like every other page.

## 8. Storage on the device

Each generated page is a folder `NamePages/<page_id>/` in the app's private storage holding `<page_id>.svg`, `manifest.json`, and `name-page.json`:

```json
{
  "name_page_version": 1,
  "page_id": "name_u_3f9a0c1d2e4b",
  "template": "name_stars",
  "template_version": 1,
  "names": ["Layan"],
  "script": "latin",
  "font": "baloo",
  "source": "free",
  "created_at": "2026-12-17T20:00:00Z"
}
```

`font` is the font id (section 5.5); a record without it was drawn with `baloo`. `source` is `free` or `purchase`. A purchased page also records the store's `transaction_id`. The page is written atomically (temporary folder, then rename) before a purchase is finished, so a crash can never lose a paid page.
