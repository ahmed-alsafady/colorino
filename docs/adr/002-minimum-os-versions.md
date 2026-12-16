# ADR 002: Minimum OS versions and SDK targeting

- Status: Accepted
- Date: 2026-12-16
- Deciders: Ahmed Nasr

## Context

Families keep older devices for children. Modern APIs (SwiftUI `@Observable`, Swift concurrency, Compose, per-app languages through AppCompat) set practical floors.

## Decision

- iOS minimum: **iOS 17**.
- Android minimum: **API 26 (Android 8.0)**.
- Android `targetSdk` and `compileSdk` follow the latest Google Play requirement (API 36 for new apps and updates since 31 August 2026) and are raised every year. `minSdk` stays 26: the minimum and the target are independent.
- Every library must support both minimums.

## Consequences

- `@Observable` and modern SwiftUI are available on iOS.
- Android behaviour changes in each new target API must be reviewed yearly.
- API 26–32 rely on AppCompat to persist the app language; API 33+ use the system per-app language (see ADR 005).
- The test matrix includes an API 26 emulator and a real low-end Android device.
