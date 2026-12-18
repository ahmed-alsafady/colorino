# Colorino SVG Profile v1

Status: **normative** for Milestone 01. Version 1, December 2026.

The Colorino SVG Profile is the strict subset of SVG 1.1 that every shipped Colorino illustration must follow. Artists may draw in any editor. The content pipeline (`tools/content-pipeline`) converts their export into this profile and rejects anything it cannot convert safely. Because every shipped file is this simple, each app needs only a small, fully tested reader that turns the file into native path objects (CoreGraphics `CGPath` on iOS, `android.graphics.Path` on Android). No general SVG engine is used or needed. See [ADR 001](../docs/adr/001-svg-profile-and-native-rendering.md).

The key words MUST, MUST NOT, SHOULD and MAY are used as in RFC 2119.

Related documents:

- [artwork-format-v1.md](artwork-format-v1.md): saved artwork, strokes, undo history and persistence.
- [schemas/](schemas/): JSON Schemas for the manifest, artwork and stroke.
- [fixtures/](fixtures/): shared test data that both apps and the pipeline must pass.

## 1. Files

Each illustration is a folder under `content/illustrations/<illustration_id>/` holding:

| File | Purpose |
|---|---|
| `<illustration_id>.svg` | The profile SVG. Immutable once published: a change means a new `version`. |
| `manifest.json` | Identity, version, region list with bilingual labels and default colors, SHA-256 of the SVG, license. Schema: [`illustration-manifest-v1.schema.json`](schemas/illustration-manifest-v1.schema.json). |

Apps ship both files and MUST verify that the SHA-256 of the SVG bytes equals `svg_sha256` before opening it.

## 2. Document structure

```xml
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 1600"
     data-colorino-id="dinosaur_001" data-colorino-version="1">
  <title>Friendly Dinosaur</title>          <!-- optional, ignored -->
  <g id="regions">                          <!-- fillable, in paint order -->
    <path id="body" fill-rule="nonzero" d="M … Z M … Z"/>
    <path id="eyes" fill-rule="evenodd" d="M … Z M … Z"/>
  </g>
  <g id="lineart">                          <!-- drawn on top, never fillable -->
    <path fill="#3E3654" d="M … Z"/>
  </g>
</svg>
```

### 2.1 XML

- The file MUST be well-formed UTF-8 XML.
- It MUST NOT contain a DOCTYPE (and therefore no entity declarations) or processing instructions. An XML declaration (`<?xml version="1.0"?>`) is allowed.
- Readers MUST disable external entity resolution and DTD loading (iOS `XMLParser.shouldResolveExternalEntities = false`; Android `XmlPullParser` with `FEATURE_PROCESS_DOCDECL` off).
- Comments are allowed and ignored. Character data is allowed only inside `title` and `desc`.

### 2.2 Root element

| Attribute | Rule |
|---|---|
| `xmlns` | MUST be `http://www.w3.org/2000/svg`. |
| `viewBox` | REQUIRED. Exactly `0 0 W H` with `W > 0`, `H > 0`. The origin is always 0,0. |
| `data-colorino-id` | REQUIRED. Matches `^[a-z][a-z0-9_]{0,63}$` and equals the manifest `illustration_id`. |
| `data-colorino-version` | REQUIRED. Positive integer equal to the manifest `version`. |
| `width`, `height`, `version` | Allowed and ignored. Rendering always uses the viewBox. |

### 2.3 Groups

The root MUST contain exactly two elements besides optional `title`/`desc`, in this order:

1. `<g id="regions">`: the fillable regions, in paint order (first is bottom-most).
2. `<g id="lineart">`: the outlines, painted on top of everything, never fillable. It MAY be empty.

Groups MUST NOT be nested. Each group contains only `path` elements (and optional `title`/`desc`).

### 2.4 Allowed elements and attributes

| Element | Allowed attributes |
|---|---|
| `svg` | `xmlns`, `viewBox`, `width`, `height`, `version`, `data-colorino-id`, `data-colorino-version` |
| `g` | `id` |
| `path` in `regions` | `id` (required), `fill-rule` (required), `d` (required) |
| `path` in `lineart` | `fill` (required), `fill-rule` (optional, default `nonzero`), `d` (required), `id` (optional) |
| `title`, `desc` | none |

Everything else is forbidden, including: `transform`, `style`, `class`, any `stroke*` attribute, `opacity`, `fill-opacity`, `href`/`xlink:href`, and the elements `rect`, `circle`, `ellipse`, `line`, `polyline`, `polygon`, `text`, `image`, `use`, `defs`, `symbol`, `clipPath`, `mask`, `pattern`, gradients, `filter`, `style`, `script`, `foreignObject`. The pipeline converts basic shapes to paths and applies transforms; everything else must be redrawn.

### 2.5 Identifiers

- Region ids match `^[a-z][a-z0-9_]{0,47}$`.
- Every `id` in the file is unique, and `regions` / `lineart` are reserved.
- `background` is reserved for the page background (section 8.1) and MUST NOT be used as a region id (`region.id_reserved`).
- A region id is **stable**: it keeps its meaning across versions. Renaming or removing a region requires listing the old id in the manifest's `retired_regions` (see [artwork-format-v1.md](artwork-format-v1.md#5-reading-and-reconciling)).

## 3. Path data

`d` uses a strict subset of SVG path syntax so that native readers stay small:

- Commands: absolute `M`, `L`, `Q`, `C`, `Z` only. Relative commands, `H`, `V`, `S`, `T` and `A` are forbidden; the pipeline converts them (arcs become cubics).
- Every segment carries its own command letter. Implicit repetition (`L 1 2 3 4`) is forbidden.
- Numbers are plain decimals with at most 3 decimal places: no exponents. Separators are whitespace and/or commas; a sign may start a new number (`10-5`).
- Data starts with `M`. Every subpath ends with `Z`, and the command after `Z` is `M` (or the end).
- Each subpath has at least one segment and encloses at least 1 square SVG unit.
- All geometry lies inside the viewBox (0.5 unit allowance for rounding).

The pipeline writes `M x y L x y C x1 y1 x2 y2 x y Z` with single spaces. Readers MUST accept any valid separator form above.

## 4. Regions

### 4.1 Fill rule and holes

`fill-rule` is always explicit:

- `nonzero`: subpaths with the same winding add up (a union); a subpath wound the opposite way cuts a hole.
- `evenodd`: any subpath inside another cuts a hole, regardless of winding.

Example: `dinosaur_001` `body` has three subpaths under `nonzero`: the body ellipse (clockwise), the neck (clockwise, a union) and the belly hole (counter-clockwise).

### 4.2 Nesting by paint order

A region later in the file is drawn on top. A small region on a larger one (an eye on the head) does not need a hole in the larger region: paint order decides both rendering and hit-testing. A hole MAY be cut anyway; both render and hit-test the same.

### 4.3 Overlap under line art

Region fills SHOULD extend about half a line width under the adjacent line art, so no unpainted seam shows between a fill and its outline at any zoom.

### 4.4 Multi-part regions

One region MAY have several separate subpaths (both eyes, all spots). They fill together because they share one id.

## 5. Line art

- Line art is made of **filled shapes only**: outlines are expanded to fill geometry in the editor. This keeps line thickness identical on iOS, Android and in PDFs, with no stroke-join or miter differences between renderers.
- `fill` is a solid `#RRGGBB` color. No opacity.
- Line art never receives taps, and nothing ever paints over it.

## 6. Limits and warnings

| Check | Limit | Severity |
|---|---|---|
| File size | 1 MB (1,048,576 bytes) | error |
| Regions | 300 | error |
| Path points (coordinate pairs in all `d`) | 50,000 | error |
| Size of any part (subpath) of a region | smaller side under 24 pt at the reference phone canvas | warning `region.tiny` |
| Average width of any part, 2·area / perimeter | under 6 pt at the reference phone canvas | warning `region.thin` |

The **reference phone canvas** is 360 × 520 pt with the illustration aspect-fitted. Warnings do not block publishing; they ask the content team to check that small parts are still comfortable to color (the nearest-edge fallback in section 8 helps).

## 7. Coordinates

One affine matrix maps SVG units to canvas points; its inverse maps every touch back to SVG units. Hit-testing always happens in SVG units, so zoom, pan and screen size cannot change which region is picked.

```
screen = T(pan) · S(zoom) · F(fit) · svg
```

| Step | Definition |
|---|---|
| Fit `F` | `s = min(canvasW / W, canvasH / H)`; `offsetX = (canvasW − W·s) / 2`, `offsetY = (canvasH − H·s) / 2`. Aspect ratio is preserved; the artwork is centred. |
| Zoom `S` | Uniform scale `zoom ∈ [1, 6]` about the canvas origin. |
| Pan `T` | Translation `(panX, panY)` in canvas points. |
| Matrix | `[k, 0, 0, k, zoom·offsetX + panX, zoom·offsetY + panY]` with `k = zoom·s`. |

**Pinch.** A pinch by factor `f` anchored at canvas point `c` sets `zoom' = clamp(zoom·f, 1, 6)`, `r = zoom'/zoom`, `pan' = c − r·(c − pan)`, then clamps the pan. The SVG point under the anchor stays under it (unless clamping moves it).

**Pan clamping.** On each axis, at least 25% of the artwork's on-screen size stays visible. With `shown = zoom·W·s` and `base = zoom·offsetX`: `panX ∈ [0.25·shown − shown − base, canvasW − 0.25·shown − base]`. Same for y.

**Reset view** sets `zoom = 1`, `pan = (0, 0)`.

**Direction.** The canvas is always laid out left-to-right, even in Arabic. The illustration is never mirrored.

Fixtures: [`fixtures/transform/view_transform.json`](fixtures/transform/view_transform.json).

## 8. Region hit-testing

To pick the region under a touch:

1. Convert the touch to SVG units with the inverse matrix.
2. **Exact pass.** Walk regions from the top-most (last in file) to the bottom-most. Skip a region if its bounding box does not contain the point. Otherwise test the point against the region with its fill rule. The first hit wins.
3. **Nearest-edge fallback.** If nothing contains the point (the finger landed on line art or in a gap), pick the region whose boundary is nearest, if that distance is at most `12 pt / (s·zoom)` SVG units. Ties go to the top-most region. If no region is that close, nothing happens.
4. Line art is never a result.
5. **Page background.** If steps 2 and 3 pick nothing and the point lies inside the viewBox, the target is the page background (section 8.1). Outside the viewBox, nothing happens.

### 8.1 Page background

Every page has one extra fillable target, the **page background**, with the reserved id `background`. It is not in the SVG or the manifest: it is the whole viewBox, behind every region. Children color it like any region (tap to fill, brush and eraser strokes, eraser tap to clear), and the artwork stores it under `background` like any region id ([artwork-format-v1.md](artwork-format-v1.md#2-fills)). Its default color is white.

Because the background is only picked when no region is picked, it never takes a tap away from a region, including the nearest-edge fallback near line art. Its strokes are clipped to the viewBox and drawn before every region, so regions cover them.

Fixture: [`fixtures/hittest/background.json`](fixtures/hittest/background.json) gives touches on `dinosaur_001` in canvas points and the expected target, `background` included.

**Geometry for the test.** Curves are flattened to polygons with Wang's formula, `n = ceil(sqrt(d(d−1)/8 · M / tol))` uniform steps, where `d` is the curve degree, `M` the largest second difference of the control points and `tol = 0.25` SVG units. The point-in-polygon test uses the winding number summed over all subpaths: `nonzero` hits when it is not 0, `evenodd` when it is odd. iOS MAY use `CGPath.contains(_:using:)` instead, since the fixtures keep every exact point at least 1.5 SVG units from any edge, where flattening differences cannot change the answer.

Fixtures (both apps MUST pass all of them):

- [`fixtures/hittest/dinosaur_001.json`](fixtures/hittest/dinosaur_001.json), [`fixtures/hittest/stress_001.json`](fixtures/hittest/stress_001.json): exact cases in SVG units, checked against the reference implementation and independently against Chromium's `isPointInFill`.
- [`fixtures/hittest/dinosaur_001_screen.json`](fixtures/hittest/dinosaur_001_screen.json): touches in canvas points under several canvas sizes and zoom/pan states, including nearest-edge cases that hit at fit size and miss when zoomed in.

## 9. Gestures

| Gesture | Effect |
|---|---|
| One finger, tap (shorter than 300 ms and moving less than 10 pt) | Active tool's tap action: fill, or eraser-tap (clear the region's fill). |
| One finger, drag | Brush or eraser stroke (see [artwork-format-v1.md](artwork-format-v1.md#3-strokes)). |
| Two fingers | Pinch-zoom and pan. A second finger landing cancels a stroke that has just begun. |
| Stylus (Apple Pencil, Android stylus) | The tool, like one finger, and it wins over fingers (§9.1). |

### 9.1 Touch routing and the stylus

So that a hand resting on the screen never paints, each app routes touches with these rules. Fixture: `spec/fixtures/gestures/touch-routing.json`; reference: `tools/content-pipeline/src/gestures/touch-router.ts`.

1. While no stylus is down, the first finger is the tool. A second finger cancels the tool's touch and starts a pinch with the first two fingers down; while pinching, a finger landing or lifting restarts the pinch with the first two fingers still down, and the pinch ends when the last finger lifts.
2. A stylus landing ends a pinch or cancels a finger's tool touch (no tap, no stroke), and becomes the tool. Every finger already down, and every finger that lands while the stylus is down, is ignored until it lifts.
3. After a stylus has touched the canvas, one finger does not start the tool while the stylus is down or for **3 seconds** after it lifts; two fingers still pinch. If the system's "only draw with the stylus" setting is on (iOS `UIPencilInteraction.prefersPencilOnlyDrawing`), that lasts for the rest of the screen's life.
4. Before any stylus has touched the canvas, fingers behave as in rule 1, whatever the system setting.
5. A system cancel of the tool's touch cancels it (no tap, no stroke).

A stylus double-tap or squeeze switches between brush and eraser when the system setting for that gesture is "switch tool" or "switch to previous"; other settings are ignored. Pressure and tilt are not used: strokes keep one width (ADR 016).

## 10. Rendering

Each app parses the profile once into native paths, caches them, and draws with its own 2D renderer. One draw function serves the screen, thumbnails and PDF export.

Paint order:

1. Page background over the viewBox: its fill (white when unfilled), then its strokes clipped to the viewBox.
2. For each region in file order: fill it with its current color (its manifest `default_color` when unfilled), then draw that region's strokes clipped to the region path.
3. Line art on top, in file order.

Doing step 2 per region means a later region (the eye) correctly covers strokes painted on an earlier one (the head).

| | iOS | Android |
|---|---|---|
| Read XML | `XMLParser`, external entities off | `XmlPullParser` |
| Path data | In-house reader into `CGMutablePath` | `androidx.core.graphics.PathParser` into `Path`, plus an in-house reader into the shared geometry model for hit-testing |
| Fill rule | `CGContext.fillPath(using: .winding / .evenOdd)` | `Path.FillType.WINDING / EVEN_ODD` |
| Clip | `CGContext.clip(to:using:)` | `Canvas.clipPath(path)` |
| PDF | `UIGraphicsPDFRenderer` | `android.graphics.pdf.PdfDocument` |

## 11. When a file breaks the rules

- The pipeline refuses to publish it.
- If an invalid file still reaches an app (or its hash does not match), the app refuses to open it and shows a friendly error state. It never guesses.
- A manifest region missing from the SVG is skipped and logged. Saved colors for unknown region ids are kept aside, never deleted (see [artwork-format-v1.md](artwork-format-v1.md)).

## 12. Error codes

Every finding has a stable code. Tests on every platform assert on codes, never on message text. The invalid fixtures in [`fixtures/svg/cases.json`](fixtures/svg/cases.json) map each file to its expected code.

| Code | Meaning |
|---|---|
| `file.too_large` | Over 1 MB. |
| `xml.malformed` | Not well-formed XML. |
| `xml.doctype` | DOCTYPE or entity declaration present. |
| `xml.processing_instruction` | Processing instruction other than the XML declaration. |
| `svg.root` | Root element is not `svg`. |
| `svg.namespace` | Missing or wrong `xmlns`. |
| `svg.viewbox_missing` / `svg.viewbox_invalid` | No viewBox, or not `0 0 W H` with positive size. |
| `svg.metadata_missing` / `svg.metadata_invalid` | `data-colorino-id` / `data-colorino-version` absent or malformed. |
| `svg.structure` | Not exactly `g#regions` then `g#lineart`; nested groups; stray text. |
| `svg.element_not_allowed` | Any element outside section 2.4. |
| `svg.attribute_not_allowed` | Any attribute outside section 2.4 (other than the specific codes below). |
| `svg.transform_not_allowed` | `transform` attribute. |
| `svg.style_not_allowed` | `style` or `class`. |
| `svg.stroke_not_allowed` | Any `stroke*` attribute. |
| `svg.external_reference` | `href` / `xlink:href`. |
| `svg.duplicate_id` | An id used twice (including the reserved group ids). |
| `svg.fill_rule_invalid` | `fill-rule` other than `nonzero` / `evenodd`. |
| `svg.no_regions` / `svg.too_many_regions` / `svg.too_many_points` | Region count or point count out of bounds. |
| `region.id_missing` / `region.id_invalid` | Region without id, or id not matching the pattern. |
| `region.id_reserved` | Region id `background`, which is reserved for the page background. |
| `region.fill_rule_missing` | Region without explicit `fill-rule`. |
| `lineart.fill_missing` / `lineart.fill_invalid` | Line art without a `#RRGGBB` fill. |
| `path.empty` | Empty `d`. |
| `path.syntax` | Unreadable path data. |
| `path.command_not_allowed` | Relative, `H`, `V`, `S`, `T` or `A` command. |
| `path.implicit_command` | Coordinates without their own command letter. |
| `path.precision` | More than 3 decimals. |
| `path.exponent` | Exponent notation. |
| `path.must_start_with_move` | Data not starting with `M`, or a command other than `M` after `Z`. |
| `path.unclosed_subpath` / `path.empty_subpath` | Subpath not closed, or with no segments. |
| `geometry.outside_viewbox` | Geometry outside the viewBox. |
| `geometry.zero_area` | A subpath encloses (almost) no area. |
| `region.tiny` / `region.thin` | Warnings, section 6. |
| `manifest.*` | Manifest problems: `schema`, `duplicate_region`, `id_mismatch`, `version_mismatch`, `view_box_mismatch`, `sha256_mismatch`, `svg_file_mismatch`, `region_missing_in_manifest`, `region_missing_in_svg`, `retired_region_present`, `region_removed`, `version_not_incremented`, `missing`, `json_invalid`, `svg_missing`, `previous_invalid`; warnings `region_order`, `suggestions_incomplete`. |

## 13. Manifest

Schema: [`schemas/illustration-manifest-v1.schema.json`](schemas/illustration-manifest-v1.schema.json).

```json
{
  "illustration_id": "dinosaur_001",
  "version": 1,
  "profile_version": 1,
  "view_box": [0, 0, 1200, 1600],
  "svg_file": "dinosaur_001.svg",
  "svg_sha256": "<64 lower-case hex digits>",
  "title": { "en": "Friendly Dinosaur", "ar": "الديناصور اللطيف" },
  "regions": [
    { "id": "body", "default_color": "#FFFFFF", "label": { "en": "Body", "ar": "الجسم" } }
  ],
  "retired_regions": [],
  "geometry_compatible_with": [],
  "license": { "owner": "Colorino", "terms": "Original work created for Colorino." }
}
```

- `regions` lists every SVG region in paint order, each with an English and an Arabic label (used by VoiceOver and TalkBack) and a default color.
- `retired_regions` lists ids deliberately removed in this version.
- `geometry_compatible_with` lists earlier versions whose saved strokes still line up.
- Cross-checks: id, version and viewBox equal the SVG; the hash matches; region sets are equal; no region disappears from one version to the next unless retired; a changed SVG has a higher version.

### 13.1 Color ideas

A page MAY carry color ideas: `suggested_color` on a region and `suggested_background` at the top level, each `#RRGGBB`. They are optional and are never applied to the child's artwork by themselves.

- **Colored preview.** The apps draw the page with every region filled with its suggested color (its `default_color` when it has none) and the page background with `suggested_background` (white when absent), using the normal renderer and line art. No preview image is stored.
- **Page colors.** The distinct suggested colors, region colors in paint order and then the background color, are offered as a short row of crayons for this page.
- A page with no color ideas shows neither.
- If any color idea is present, every region SHOULD have one; otherwise the validator warns `manifest.suggestions_incomplete`.
- Adding, changing or removing color ideas changes only the manifest: the SVG, its hash, its version and saved artwork are unaffected.

```json
{ "id": "body", "default_color": "#FFFFFF", "suggested_color": "#9BD770", "label": { "en": "Body", "ar": "الجسم" } }
```

## 14. Versioning of this profile

`profile_version` is 1. Any change that an existing v1 reader would reject or misread requires profile v2, a new spec file, and reader support in both apps before content uses it.
