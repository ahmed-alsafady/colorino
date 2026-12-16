# backend/

Intentionally empty until Phase 5. Colorino is local-first: no server and no Firebase SDK in the apps ([ADR 006](../docs/adr/006-local-first-backend-staging.md)).

Phase 5 plan: Firebase on the Blaze plan with a budget alert. Hosting for a static versioned catalog, Cloud Storage for assets, one Cloud Function for purchase verification that returns short-lived signed download URLs. Never commit service-account keys or real Firebase config files.
