# ADR 005: In-app English/Arabic switch with full RTL

- Status: Accepted
- Date: 2026-12-16
- Deciders: Ahmed Nasr

## Context

Parents in the GCC often use devices set to English but want Arabic for their children, or the reverse. The choice must persist and look the same on both platforms, with real RTL.

## Decision

- A persisted language setting, changed by parents inside the app, applied immediately. First launch follows the device language when it is English or Arabic, otherwise English.
- Android: `AppCompatDelegate.setApplicationLocales` with `autoStoreLocales`; Android 13+ shows it as the system per-app language. The activity recreates; ViewModels keep coloring state.
- iOS: a `LanguageService` stores the choice, sets `\.locale` and `\.layoutDirection` at the SwiftUI root, and resolves strings from the chosen language's bundle so labels update without restart. It also writes `AppleLanguages` for system-owned screens.
- RTL: leading/trailing only; mirror directional icons; never mirror the canvas, illustration, palette order or logo. Western digits by default.
- Fonts: Nunito and Tajawal (SIL Open Font License), bundled.

## Consequences

- Known iOS limitation: system screens (share sheet, print dialog, StoreKit sheet) may show the previous language until the next launch.
- Every screen needs snapshot tests in both languages and a native Arabic review.
