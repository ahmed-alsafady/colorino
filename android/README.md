# android/

Native Android app: Kotlin + Jetpack Compose, `minSdk 26`, `targetSdk`/`compileSdk` at the current Google Play requirement. Created in Milestone 01b.

Planned modules ([architecture](../docs/TECHNICAL_ARCHITECTURE.md#32-android-modules)): `:core:coloring-model`, `:core:svg-profile`, `:core:coloring-render`, `:core:artwork-store`, `:core:pdf-export`, `:core:designsystem`, `:core:l10n`, `:feature:coloring`, `:app`.

CI (`.github/workflows/android.yml`) starts building once `android/settings.gradle.kts` exists.
