# ADR 016: Apple Pencil colors, and a resting palm never paints

- Status: Accepted (iPad plan approved 2026-12-18)
- Date: 2026-12-18
- Deciders: Ahmed Nasr

## Context

On iPad the Pencil worked only as a finger. A palm resting on the screen while coloring counted as a second finger: it cancelled the stroke and started a pinch, or, landing first, painted or filled a region itself. Children rest their hand on the screen much more than adults.

## Decision

- The rules for which touch does what live in a small pure router (`TouchRouter` in ColoringCore, the reference in `tools/content-pipeline/src/gestures/touch-router.ts`), checked on every platform against `spec/fixtures/gestures/touch-routing.json`. Normative text: [svg-profile-v1.md §9.1](../../spec/svg-profile-v1.md#91-touch-routing-and-the-stylus).
- The Pencil wins: it cancels a finger stroke that began just before it (the palm usually lands first) and ends a pinch; fingers down with it are ignored until they lift.
- For 3 seconds after the Pencil lifts, one finger does not paint, so a palm landing between strokes does nothing; two fingers still zoom. After that a finger paints again, so a sibling without the Pencil can join in. With the system setting "Only Draw with Apple Pencil" on, fingers never paint once the Pencil has been used.
- Double-tap or squeeze switches brush and eraser when the system setting asks for a tool switch.
- No pressure or tilt in v1. Width would vary along a stroke, which changes the artwork format, hit-testing of strokes and the vector PDF, for little gain at ages 2–10. Hover is not used either.
- Strokes already use coalesced touches, so the Pencil's higher sample rate is kept.

## Consequences

- Touch rules are now a contract with fixtures, like hit-testing; a change needs the spec, the fixture and both apps in one pull request.
- Android implements the same router for styluses (`MotionEvent.TOOL_TYPE_STYLUS`) when the engine is ported.
- XCUITest cannot produce Pencil touches, so the Pencil path is covered by the router fixture tests and needs a hand check on a real iPad.
