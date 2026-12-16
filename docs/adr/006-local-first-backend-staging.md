# ADR 006: Local-first; no Firebase SDK; backend staged to Phase 5

- Status: Accepted
- Date: 2026-12-16
- Deciders: Ahmed Nasr

## Context

The engine, artwork storage and coloring need no server. A child-directed app should carry as few SDKs as possible. Firebase remains the likely backend for downloadable content and purchase verification.

## Decision

- No Firebase SDK in the apps initially. All data sources sit behind interfaces (`CatalogRepository`, `IllustrationAssetSource`, `ArtworkRepository`, `EntitlementService`) with local implementations.
- Until Phase 5, illustrations are bundled. While premium books also ship inside the app, StoreKit 2 verifies signed transactions on the device and Play purchases are acknowledged by the app.
- Phase 5: Firebase on the **Blaze** plan with a budget alert (Cloud Storage for Firebase and Cloud Functions require Blaze). Hosting serves a static versioned catalog; Cloud Storage holds assets; one Cloud Function verifies purchases and returns short-lived signed URLs. Firestore and Auth serve the admin tool only. The kids' app uses plain HTTPS, still without a Firebase SDK.

## Consequences

- Nothing in M00–M01 depends on network or accounts.
- Remote content plugs in by adding implementations, not by rewriting the core.
- On-device verification alone is not enough for server-delivered premium content; Phase 5 must add server verification before assets move off-device.
