# ADR 015: iPad layout follows the window, not the device

- Status: Accepted (iPad plan approved 2026-12-18)
- Date: 2026-12-18
- Deciders: Ahmed Nasr

## Context

The iOS app has always installed on iPad (device family iPhone and iPad, iPadOS 17+, all four orientations, multitasking allowed), but every size was a phone size: 56 pt tool buttons, 120 × 160 pt thumbnails and phone margins look small on a 13" screen. An iPad window is not always large either: Slide Over and a narrow Split View are phone-width, and a large iPhone in landscape is wide but very short.

## Decision

- Each screen picks its sizes from a layout class read from the window's size classes, never from the device model:
  - **regular**: horizontal and vertical size class both regular (an iPad full screen or a wide Split View);
  - **compact**: everything else (phones in either orientation, Slide Over, narrow Split View, form sheets).
- Views read sizes through `@LayoutMetrics` (`Brand.Metrics` in `ios/Colorino/Design/Theme.swift`), which updates live when the window is resized or rotated.

| Size | Compact | Regular |
|---|---|---|
| Child tool button | 56 pt | 68 pt |
| Grown-up badge on a card | 44 pt | 52 pt |
| Shelf thumbnail (3:4) | 120 × 160 pt | 168 × 224 pt |
| Single-page thumbnail (3:4) | 210 × 280 pt | 300 × 400 pt |
| Narrowest card in a page grid | 150 pt | 200 pt |
| Screen padding | 16 pt | 32 pt |
| Rino beside a message | 64 pt | 88 pt |
| Widest single column | 520 pt | 680 pt |
| Parental gate keys | 64 pt | 84 pt |

- Minimum touch sizes from ADR 004 still hold in both classes; regular sizes only grow.
- CI runs the whole UI test suite on an iPad simulator (largest iPad Pro) as well as an iPhone, including rotation tests.
- Questions to the child use alerts, not confirmation dialogs: on iPad a dialog turns into a popover with no visible cancel button.
- The tab bar stays; there is no sidebar (it is harder for small children). On iPadOS 18 the system draws it as the floating bar at the top.

## Consequences

- Split View and Slide Over get a usable phone layout for free, and nothing branches on `userInterfaceIdiom`.
- The sizes are design tokens (`layout.compact` / `layout.regular` in `brand/tokens/colorino.tokens.json`); a pipeline test checks that regular sizes only grow and that `Theme.swift` uses the token values.
- The coloring screen puts the tools (a 2 × 3 grid) and a two-column palette beside the page whenever the window is wider than 1.15 × its height: iPad landscape, wide Split View and phones in landscape. In Arabic they sit on the left. In a short window (under 520 pt tall, a phone in landscape) the tools move to the other side of the page so the palette gets the full height. Otherwise they stay in rows under the page.
- Sheets (name maker, print, settings) are form sheets on iPad, which are compact, so they keep their phone layout.
- Android applies the same rule with window size classes when tablets are done.
