# ADR 018: Build My Book, a coloring book the child puts together

- Status: Accepted (name and mockups approved by Ahmed on 2026-12-19)
- Date: 2026-12-19
- Deciders: Ahmed Nasr

## Context

Ahmed asked for a section in the Draw tab where a child builds their own coloring book by dragging and dropping cars, balloons, stars, shapes and traffic lights onto pages. He picked the name **Build My Book** (اصنع كتابي) from four proposals and approved the mockups. Pages must still be ordinary profile pages ([ADR 001](001-svg-profile-and-native-rendering.md)) so the coloring screen, saving, My Art and printing keep working, there is no backend ([ADR 006](006-local-first-backend-staging.md)), and both apps must produce the same regions from the same page.

## Decision

- **Pictures become pen lines, and pen lines become a page the way drawn pages do** ([ADR 017](017-draw-and-trace.md)). Each picture is a small outline drawing in a 100 × 100 box (M, L, C, Z only). A placed picture's outlines are flattened, placed, resampled and cut where a picture in front covers them; the resulting lines go through the drawn-page region finder with a closing gap of 4 units. Rules: [spec/book-pages-v1.md](../../spec/book-pages-v1.md).
- **Deterministic arithmetic with exact fixtures**: turns are multiples of 45° with an exact cosine table, rounding is `floor(v·10 + 0.5)/10`, and point-in-shape is the even-odd crossing test, so iOS and Android produce the same lines (`spec/fixtures/book/lines.json`).
- **Front pictures hide what is behind** them, so each colorable area is one place to fill.
- **Books** are an ordered list of pages with a pastel cover and an optional title; Print my book prints them as one PDF.
- **Remove**: a selected picture shows a big labelled Remove button, and pictures can be dropped on a bin. Removing books or pages is behind the parental gate.
- **Free**, iOS first; Android after iOS is finished.

## Alternatives considered

- **Exact vector boolean operations** between picture shapes (`CGPath.subtracting`, `Path.op`): smooth region edges, but results differ between platforms, so no shared fixtures.
- **Stickers already colored**: not a coloring page.
- **Letting children type a book title**: small children cannot type; the title is optional and defaults to "My book N".

## Consequences

- Region edges are stair-steps under the line art, as on drawn pages.
- Very small pictures can lose their small parts (a car's windows) to the 2,400 square unit minimum; pictures cannot be made smaller than 300 units.
- A shipped picture must never be redrawn, because saved pages are rebuilt from it.
