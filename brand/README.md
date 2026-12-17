# Brand assets

Source of truth for the Colorino logo, app icons, mascot and design tokens. The rules for using them are in [docs/BRAND.md](../docs/BRAND.md); the decision is [ADR 010](../docs/adr/010-brand-identity.md).

| Folder | Contents |
|---|---|
| `logo/` | The Color-in O mark (color, on dark, outline, mono) and the English and Arabic lockups |
| `app-icon/` | iOS 1024 icon source, Android adaptive icon layers, launch-frame splash icons |
| `mascot/` | Rino the crayon |
| `tokens/` | `colorino.tokens.json`: colors, contrast pairs, type, shape, touch, motion, splash timeline, preference defaults |

Notes:

- All files are hand-written, self-contained SVG: no text elements, no embedded images, no styles or scripts. The wordmarks are outlines of Baloo Bhaijaan 2 ExtraBold (SIL OFL 1.1), shaped with HarfBuzz, so they render the same everywhere.
- Platform assets (asset catalogs, vector drawables, PNGs) are generated from these files inside each app; change the source here first.
- `tools/content-pipeline/test/brand-tokens.test.ts` checks the tokens (references, contrast, fonts, splash limits) and that every SVG here stays plain and self-contained. Run `npm test` in `tools/content-pipeline`.
- The marks are concept-quality vectors. Optical tuning at 16–29 px and a device review are still due before store submission.
