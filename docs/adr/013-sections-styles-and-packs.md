# ADR 013: Tabs, book sections, two picture styles and paid packs on the device

- Status: Accepted (proposed in PR #8)
- Date: 2026-12-17
- Deciders: Ahmed Nasr

## Context

After testing the first app build, Ahmed asked for a tab bar with more sections, more books, a second, more modern picture style, and packs that parents can buy now, before any backend exists. The repository is public, so paid artwork must not be committed to it. Apple's Kids Category requires a parental gate in front of any purchase.

## Decision

- **Navigation:** four tabs, Color (continue and new pages), Books (sections with style and age filters), My Art (everything the child has colored, with print and share), and Shop (packs). Settings stays behind the grown-ups button.
- **Catalog:** `content/catalog.json` gains sections, packs, a `style` (`classic` or `modern`) and an age range per book. Normative rules and page access are in [spec/catalog-v1.md](../../spec/catalog-v1.md) with fixtures in `spec/fixtures/catalog/`.
- **Packs:** a book can belong to a pack. The first `free_pages` pages (default 1) of a paid book are a free preview; the rest are locked until the pack is owned. One purchase unlocks every book in its pack.
- **Purchases on the device:** iOS uses StoreKit 2 (Apple framework, no new dependency): non-consumable products, verified transactions only, `Transaction.currentEntitlements` on launch and `Transaction.updates` while running, plus Restore Purchases (`AppStore.sync`). No server until Phase 5 ([ADR 006](006-local-first-backend-staging.md)). Android uses Play Billing in its own milestone.
- **Parental gate:** the Shop tab shows only a "for grown-ups" card until the gate is passed; each purchase and restore asks the gate again if it has closed. Locked pages tell the child to ask a grown-up and never start a purchase themselves.
- **Sample packs:** while the repository is public, packs carry `"sample": true` and ship placeholder pages drawn by our scripts. Real paid artwork will come from a private source (a private content repository or the Phase 5 download) and must never be committed here.
- **Modern style:** flat geometric shapes, thinner outlines (10 units instead of 14) and more, smaller regions, aimed at ages 4–10. Classic pages stay simple for the youngest.

## Consequences

- Pack ownership is decided on the device from signed StoreKit transactions; that is acceptable while premium files ship inside the app, and is replaced by server verification with signed download URLs in Phase 5.
- Product ids must be created in App Store Connect before release; `ios/Colorino/Colorino.storekit` lets the app be tested in Xcode and the simulator without App Store Connect.
- Android must implement the same catalog rules and pass the catalog fixtures.
