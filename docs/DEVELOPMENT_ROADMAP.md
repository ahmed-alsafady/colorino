# Colorino --- Development Roadmap

> Estimates are planning guides for a solo developer using AI
> assistance. Actual timing depends on SVG engine complexity, content
> production, purchase verification, testing, and store review.

## Phase 0 --- Validation and setup

Goals: - Check Colorino name, trademark, domain, social handles, and
store listing availability. - Confirm initial target age range and store
category. - Interview approximately 15--20 parents in the initial
market. - Test demand for digital coloring versus printable books. -
Produce a small sample set of original illustrations. - Review
commercial rights and child privacy requirements. - Create repository,
documentation, and design tokens.

Exit criteria: - Brand risk understood. - Product scope approved. -
Sample assets meet quality requirements. - Initial technical risks
documented.

## Milestone 00 --- Foundations

See [`MILESTONE_00_FOUNDATIONS.md`](MILESTONE_00_FOUNDATIONS.md).

-   Private monorepo, CI, secret scanning.
-   Colorino SVG Profile v1 specification, JSON schemas and shared test
    fixtures.
-   Original sample illustrations (`dinosaur_001`, `stress_001`).
-   Content pipeline CLI: validate and normalize.
-   Architecture decision records and updated project documents.

Exit criteria: - CI green. - The validator passes the sample
illustrations and rejects a set of deliberately broken SVGs.

## Phase 1 --- Technical proof of concept: SVG coloring engine

Milestone 01 ([`MILESTONE_01_SVG_COLORING_ENGINE.md`](MILESTONE_01_SVG_COLORING_ENGINE.md)):
M01a on iOS, then M01b on Android against the same shared fixtures.

Build one small, original dinosaur illustration with stable region IDs.

iOS first: - Render SVG. - Tap-to-fill. - Palette and custom color. -
Brush strokes clipped to the starting region, and eraser. - Zoom and
pan. - Undo/redo and reset. - Save/restore artwork locally. -
Export blank and colored vector PDF.

Then implement equivalent behavior on Android using the same asset
contract and saved-state specification.

Exit criteria: - Correct region selection before and after zoom/pan. -
Saved state restores accurately. - PDF output is sharp and correctly
proportioned. - Core engine behavior is covered by tests.

## Phase 2 --- Native app foundation

-   Create iOS and Android app structure.
-   Implement design system and navigation.
-   Add English and Arabic localization.
-   Implement RTL layouts.
-   Add catalog data layer and offline cache.
-   Add home, categories, book details, and artwork gallery.

Exit criteria: - Users can browse a local or backend-powered catalog on
both platforms. - Arabic/English switching works throughout the app. -
Downloaded sample content is available offline.

## Phase 3 --- Coloring experience

-   Integrate the proven coloring engine into the app.
-   Add autosave and artwork management.
-   Add brush, eraser, undo/redo, reset, zoom/pan.
-   Add recovery and error handling.
-   Test phone and tablet layouts.

Exit criteria: - Complete coloring workflow works on both platforms. -
App restart does not lose saved artwork. - Performance is acceptable on
the agreed minimum devices.

## Phase 4 --- Export, printing, and parent area

-   Blank and colored PDF export.
-   Native print/share flows.
-   Parent gate.
-   Parent dashboard and settings.
-   Privacy, terms, support links.

Exit criteria: - PDFs pass quality checks. - Parent-only actions are
protected. - Printing works on supported platform flows.

## Phase 5 --- Catalog administration and monetization

-   Set up Firebase on the Blaze plan with a budget alert (Cloud
    Storage for Firebase and Cloud Functions require Blaze). The kids'
    app talks to a static catalog and one purchase-verification function
    over HTTPS, without a Firebase SDK.
-   Build minimal admin dashboard.
-   Upload and validate books and SVGs.
-   Configure store products.
-   Implement StoreKit 2 and Google Play Billing.
-   Implement secure server-side verification.
-   Restore purchases and entitlement handling.
-   Keep subscription activation for a later decision if content volume
    is insufficient.

Exit criteria: - Admin can publish a bilingual book safely. - Test
purchases unlock only after verification. - Restore and failure states
work.

## Phase 6 --- Quality, compliance, and launch

-   Test devices and OS versions.
-   Test Arabic RTL and English layouts.
-   Test offline behavior and low-storage conditions.
-   Test SVG edge cases and PDF printing.
-   Review privacy policy, terms, store age declarations, and SDK
    behavior.
-   Review COPPA, GDPR children's requirements, Saudi PDPL, Apple Kids
    Category, and Google Play Families implications with qualified
    guidance.
-   Prepare store screenshots, descriptions, support website, and launch
    content.

Exit criteria: - No critical defects. - Purchase, privacy, and content
workflows reviewed. - Store submissions are complete and truthful.

## Suggested first release scope

-   Approximately 40 illustrations.
-   Approximately 12 free illustrations.
-   Approximately 28 premium illustrations across a few coherent
    collections.
-   Individual book purchases.
-   No ads.
-   No child accounts.
-   No social features.
-   Subscription sales deferred until there is enough premium content
    and repeat value.

## Post-launch

-   Monitor aggregate business metrics responsibly.
-   Improve onboarding and catalog discovery.
-   Publish new collections regularly.
-   Test pricing and bundles.
-   Consider subscription only when content cadence and customer value
    justify it.
-   Explore education and classroom licensing as a separate business
    line.
