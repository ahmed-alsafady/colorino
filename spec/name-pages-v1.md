# Colorino name pages v1

Status: **normative**. Version 1, December 2026. Decision record: [ADR 014](../docs/adr/014-name-pages.md).

A **name page** is a coloring page that shows a child's name in big bubble letters. The app builds it on the device from a **page template** (decorations drawn by our content scripts), the bundled font and the name a parent typed. The result is an ordinary [Colorino SVG Profile v1](svg-profile-v1.md) file plus manifest, saved on the device. From then on the coloring engine, saving, My Art, thumbnails and printing treat it like any other page: nothing in them knows it was generated.

The name never leaves the device (section 7).

The key words MUST, MUST NOT, SHOULD and MAY are used as in RFC 2119.

## 1. Files

| Path | What it is |
|---|---|
| `content/name-templates/<template_id>/` | One page template: a profile SVG and `manifest.json` (an ordinary illustration holding only the decorations) plus `name-template.json` (section 3). Schema: [`name-template-v1.schema.json`](schemas/name-template-v1.schema.json). |
| `content/names/free-names.json` | The names everyone may color for free (section 6). Schema: [`free-names-v1.schema.json`](schemas/free-names-v1.schema.json). |
| `content/names/blocklist.json` | Words a name page refuses (section 2.3). |
| Font | Baloo Bhaijaan 2 ExtraBold (SIL Open Font License 1.1), bundled in each app. The file is never modified (section 5.5). |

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

Checks (in the content pipeline; the apps trust bundled templates):

| Code | Rule |
|---|---|
| `template.schema` | `name-template.json` matches its schema. |
| `template.id_mismatch` | `template_id` and `version` equal the illustration's. |
| `template.box_count` | There are exactly `names` boxes. |
| `template.box_outside` | Every box lies inside the viewBox. |
| `template.box_overlap` | No part (subpath) of any decoration region or line-art path has a bounding box that meets a name box, and boxes do not meet each other. Letters and decorations therefore never overlap. |
| `template.reserved_id` | No decoration region id starts with `name1_` or `name2_`. |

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

## 5. Building the page

### 5.1 Regions

The page's regions are, in paint order:

1. The template's decoration regions, in their order.
2. The letters of name 1, then of name 2, in the order the text system lays out the glyphs (left to right for Latin; for Arabic, the platform's visual order).

Each **glyph with ink** becomes one region: its outline from the font, placed by the layout, with `fill-rule="nonzero"`. A glyph that stands for several letters (such as the Arabic lam-alef ligature) is one region. Spaces have no ink and no region. Hyphens and apostrophes are drawn and colored like letters. The dots of `i`, `j` and Arabic letters belong to their letter's region.

Letter region ids are `name<k>_letter_<nn>`: `k` is 1 or 2, `nn` counts from `01` in paint order. Manifest labels are `"Letter X"` and `"حرف X"`, where `X` is the text of the glyph's characters. Default color `#FFFFFF`.

### 5.2 Line art

1. The template's line art, in its order.
2. One path for the letter outlines of the whole page: every letter outline stroked with a band `line_width` wide centred on it (round joins and caps), the bands merged into one shape, drawn in `#3E3654` with `fill-rule="evenodd"` (merged contours never overlap, so even-odd fills exactly the bands). Merging hides seams where joined Arabic letters meet and where Latin outlines touch.

Letter fills reach the middle of their outline, so no unpainted seam shows (profile section 4.3).

### 5.3 Output rules

The generated SVG MUST pass the profile reader. In particular, the generator:

- writes only `M`, `L`, `Q`, `C` and `Z`, absolute, with at most 3 decimals, closing every subpath;
- drops any subpath it writes whose area is under 1 square unit (stroking and merging can leave slivers), and any subpath without segments;
- keeps the template's viewBox, sets `data-colorino-id` to the page id and `data-colorino-version` to 1;
- writes a manifest with the template's decoration regions and labels, then the letters; title `{ "en": <names joined with " & ">, "ar": <names joined with " و "> }`; license owner `Colorino` with notes naming the template; and the SHA-256 of the SVG bytes.

Page ids: free names use the id in `free-names.json`; custom pages use `name_u_` followed by 12 random lower-case hex digits. Ids never contain the name.

### 5.4 Stability

A page is generated once and then stored. It is read back from its stored file, never generated again, so a font update, a template change or a different phone cannot move letters under a child's coloring. Fixing the spelling of a paid page (ADR 014) makes a new page id; the old page and its coloring are removed only after the parent confirms.

### 5.5 Font

Letter outlines come from the bundled font through the platform text system: CoreText on iOS (`CTLine` / `CTRun` shaping, `CTFontCreatePathForGlyph`), `Paint.getTextPath` on Android. The font file is read, never edited or re-saved, which keeps it under its original name as the OFL requires. Its license ships in the app's licenses screen.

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
  "source": "free",
  "created_at": "2026-12-17T20:00:00Z"
}
```

`source` is `free` or `purchase`. A purchased page also records the store's `transaction_id`. The page is written atomically (temporary folder, then rename) before a purchase is finished, so a crash can never lose a paid page.
