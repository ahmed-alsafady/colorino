# ADR 011: The page background is a colorable target

- Status: Accepted (proposed in PR #5)
- Date: 2026-12-17
- Deciders: Ahmed Nasr

## Context

In testing, children could not color the empty page around a drawing: a tap there picked no region and nothing happened. Adding a "background" region to every SVG would change every illustration (they are immutable once published), would make a full-page shape the fallback for every tap near line art, and would put a background region in every manifest.

## Decision

- Every page has one extra target with the reserved id `background`: the whole viewBox, behind every region, white by default. It is not in the SVG or the manifest.
- Hit-testing picks it only when the normal region pick (exact pass, then the 12 pt nearest-edge fallback) finds nothing, and only inside the viewBox.
- It is filled, brushed and erased like a region and stored in the artwork under `background`. Its strokes are clipped to the viewBox and drawn before every region.
- `background` may not be a region id (`region.id_reserved`).

Normative text: [svg-profile-v1.md §8.1](../../spec/svg-profile-v1.md#81-page-background). Fixture: `spec/fixtures/hittest/background.json`.

## Consequences

- Works for every existing and future page with no content change.
- Saved artwork from before this change opens unchanged; older app versions keep an unknown `background` fill as orphaned data and never delete it.
- Android must implement the same rule and pass the fixture in M01b.
