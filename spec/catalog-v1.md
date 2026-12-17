# Colorino catalog v1: books, sections and packs

Status: **normative**. Version 1, December 2026.

The catalog lists the coloring books the app shows, groups them into sections, and says which books belong to a paid pack. Milestone 01 bundles it as `content/catalog.json`; Phase 5 downloads a signed file of the same shape. Schema: [`schemas/catalog-v1.schema.json`](schemas/catalog-v1.schema.json). Decision record: [ADR 013](../docs/adr/013-sections-styles-and-packs.md).

## 1. Document

```json
{
  "catalog_version": 1,
  "sections": [
    { "section_id": "animals", "title": { "en": "Animals", "ar": "الحيوانات" }, "icon": "paw" }
  ],
  "packs": [
    {
      "pack_id": "ocean_pack",
      "product_ids": { "ios": "app.colorino.ios.pack.ocean", "android": "pack_ocean" },
      "title": { "en": "Under the Sea", "ar": "تحت البحر" },
      "description": { "en": "…", "ar": "…" },
      "color": "sky",
      "sample": true
    }
  ],
  "books": [
    {
      "book_id": "under_the_sea",
      "title": { "en": "Under the Sea", "ar": "تحت البحر" },
      "color": "sky",
      "section": "adventures",
      "style": "modern",
      "ages": [4, 10],
      "pack": "ocean_pack",
      "free_pages": 1,
      "pages": ["octopus_001", "turtle_001"]
    }
  ]
}
```

| Field | Meaning |
|---|---|
| `sections` | Shelves in the Books tab, in display order. `icon` is a token each app maps to its own symbol: `paw`, `leaf`, `wheel`, `shapes`, `compass`. |
| `packs` | Things a parent can buy. `product_ids` are the store product ids per platform. `sample: true` marks a pack whose pages are placeholder art (the public repository never holds paid artwork). |
| `books[].section` | The section the book is shown in. |
| `books[].style` | `classic` (thick, simple outlines, few large regions, for the youngest) or `modern` (flat geometric shapes, thinner lines, more regions). |
| `books[].ages` | `[min, max]` years, both 2–10, `min ≤ max`. A hint for filtering, never a gate. |
| `books[].pack` | Optional. The pack that unlocks this book. A book without `pack` is free. |
| `books[].free_pages` | Optional, only with `pack`. How many of the book's first pages anyone may color (a preview). Default 1. Must be less than the number of pages. |

Apps show sections, books and pages in file order.

## 2. Consistency rules

A catalog that breaks any rule is invalid; the apps refuse it and keep the last good one (bundled or downloaded). Codes:

| Code | Rule |
|---|---|
| `catalog.duplicate_id` | `section_id`, `pack_id` and `book_id` are each unique, and no page id appears twice in the whole catalog. |
| `catalog.unknown_section` | Every book's `section` names a section. |
| `catalog.unknown_pack` | Every book's `pack` names a pack. |
| `catalog.empty_section` | Every section has at least one book. |
| `catalog.empty_pack` | Every pack unlocks at least one book. |
| `catalog.duplicate_product` | No two packs share a product id on the same platform. |
| `catalog.bad_ages` | `ages[0] ≤ ages[1]`. |
| `catalog.bad_free_pages` | `free_pages` appears only with `pack`, and is less than the book's page count. |

The content checker additionally requires every page to be an installed illustration.

## 3. Page access

Given the set of packs the device owns, every page has one access value:

1. The page's book has no `pack`: **`free`**.
2. The book's pack is owned: **`owned`**.
3. The page's index in its book is below `free_pages` (default 1): **`preview`**.
4. Otherwise: **`locked`**.

`free`, `owned` and `preview` pages open for coloring, printing and sharing. A `locked` page shows its blank thumbnail with a lock and opens the pack's details instead (the purchase itself is behind the parental gate). A pack is owned when the platform store reports a verified, unrevoked entitlement for any of its product ids on that platform (StoreKit 2 `Transaction.currentEntitlements`; Play Billing acknowledged purchases). Losing an entitlement (refund) locks the pages again; the child's saved coloring is kept.

Fixtures: [`fixtures/catalog/`](fixtures/catalog/) (`access.json` for this section, `invalid.json` for section 2).
