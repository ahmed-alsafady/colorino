# Colorino --- Project Overview

## 1. Product summary

Colorino is a child-friendly digital coloring and printable activity
platform for children approximately ages 2--10. Parents are the paying
customers.

Colorino combines two experiences: 1. **Digital coloring:** children
color illustrations inside the mobile app. 2. **Printable activities:**
parents can export blank coloring pages or completed artwork as
high-quality PDFs and print them at home.

The long-term business asset is a growing, high-quality, properly
licensed library of coloring books and activities.

## 2. Platforms and markets

-   iOS: native Swift and SwiftUI.
-   Android: native Kotlin and Jetpack Compose.
-   Languages: English and Arabic, with complete right-to-left (RTL)
    support.
-   Global availability is the goal; initial marketing focus is Saudi
    Arabia and the GCC.
-   The app should be designed for phones and tablets.

## 3. Audience

-   Primary users: children approximately 2--10 years old.
-   Paying customers and account/settings users: parents or guardians.
-   MVP does not require child accounts or child registration.

## 4. Business model

Use a freemium model: - A starter collection of free illustrations. -
Individual paid coloring books at launch. - Subscription capability may
be prepared architecturally, but subscription activation can wait until
the content library is large enough.

Indicative pricing for market testing only (not final prices): - 15-page
book: SAR 7.99 - 30-page book: SAR 12.99 - 50-page book: SAR 19.99 -
Possible future subscription: SAR 14.99 monthly or SAR 99.99 annually.

Always display prices returned by Apple/Google billing APIs. Never
hardcode localized purchase prices.

## 5. Brand direction

-   Brand name: **Colorino**; Arabic: **كولورينو**. Trademark, domain,
    app-store name, and social-handle availability have not yet been
    verified.
-   Tagline: **Little colors. Big imagination.** / **ألوان صغيرة. خيال كبير.**
-   Personality: playful, friendly, calm, safe, creative, and premium.
-   Logo: the “Color-in O” mark. Mascot: **Rino**, a smiling crayon.
-   Fonts: Nunito (English), Baloo Bhaijaan 2 (Arabic headings),
    Tajawal (Arabic body). All SIL OFL 1.1.
-   Palette: pastel surfaces, plum text, grape primary, crayon accents.
-   Gentle sound effects on by default, with a mute the child can reach
    and the parent's choice remembered.

Decided in [ADR 010](adr/010-brand-identity.md). The full guide is
[BRAND.md](BRAND.md); exact values are in
[`brand/tokens/colorino.tokens.json`](../brand/tokens/colorino.tokens.json).

## 6. Content strategy

Initial content target: approximately 40 original illustrations: -
Around 12 free illustrations. - Around 28 premium illustrations across
initial collections.

Possible launch collections: - Animal Friends - Dinosaur Adventure -
Little Drivers - Space Explorers

Every illustration must be original or properly licensed for commercial
use. Do not use copyrighted characters, logos, or recognizable protected
designs without permission.

For each illustration, plan to maintain: - Original SVG master. - Stable
unique IDs for fillable regions. - High-resolution preview/cover asset
where needed. - Print-ready page layout. - Bilingual
title/description/category metadata as appropriate. - Documented
ownership or commercial license.

AI-assisted content is acceptable only when the resulting asset's
commercial-use rights and any applicable tool terms have been checked,
and a human has reviewed quality and suitability.

## 7. Child experience and parent experience

The product has two distinct areas:

### Kids' creative experience

-   Easy browsing and coloring.
-   No purchase prompts in the child-facing flow.
-   No advertising in the initial product.
-   No social features, public profiles, chat, or leaderboards.
-   No account required to browse and color.

### Parent area

Protected by an age-appropriate parent gate. - Purchases and restore
purchases. - Premium content management. - Downloads and printing. -
Language and app settings. - Privacy information and support. -
Subscription management if introduced later.

## 8. MVP principles

-   Build a small, polished, reliable product before adding advanced
    features.
-   Prioritize the coloring engine, artwork persistence, and
    high-quality PDF export.
-   Keep original illustration assets unchanged.
-   Make the app usable offline for content already downloaded.
-   Treat child privacy and platform compliance as core requirements,
    not late additions.

## 9. Success measures

Track only data that is necessary and appropriate for a child-directed
product. Useful business measures may include: - Active families. -
Free-to-paid conversion. - Book purchase rate. - Repeat purchase rate. -
Revenue per paying family. - Subscription retention if subscriptions
launch. - Content engagement at an aggregate level.

Any analytics SDK or event collection must be reviewed for child privacy
and applicable laws and store policies before use.

## 10. Decisions and open questions

### Decided (December 2026)

Recorded as architecture decision records in [`adr/`](adr/README.md):

-   **Rendering:** an in-house, strictly validated Colorino SVG Profile
    rendered with native platform paths. No third-party SVG library.
    ([ADR 001](adr/001-svg-profile-and-native-rendering.md))
-   **Minimum OS:** iOS 17 and Android 8.0 (API 26). Android
    `targetSdk` tracks the current Google Play requirement.
    ([ADR 002](adr/002-minimum-os-versions.md))
-   **Brush behavior:** strokes stay inside the region where they start.
    ([ADR 003](adr/003-brush-clipped-to-starting-region.md))
-   **Store category:** Apple Kids Category, 6--8 band **provisionally**.
    The product is still designed for ages 2--10.
    ([ADR 004](adr/004-kids-category-age-band.md))
-   **Language:** parents switch between Arabic and English inside the
    app; the choice is persisted. ([ADR 005](adr/005-in-app-language-switch.md))
-   **Backend:** local-first. No Firebase SDK in the apps initially.
    When a backend is needed (Phase 5), Firebase on the Blaze
    (pay-as-you-go) plan is the plan of record, because Cloud Storage for
    Firebase and Cloud Functions require Blaze; a budget alert is set on
    day one. ([ADR 006](adr/006-local-first-backend-staging.md))
-   **Repository:** private GitHub monorepo with pull-request workflow.
    ([ADR 007](adr/007-monorepo-and-git-workflow.md))

### Still open

Do not silently assume these are finalized: - Final brand/trademark
clearance. - Final pricing and product packaging. - Final age band and
store category (after the Phase 6 compliance review). - Final
privacy/legal wording and jurisdictional compliance. - Whether and when
to introduce parent accounts and cross-platform entitlements.
