# Colorino --- Project Guidelines for AI-Assisted Development

## 1. Role

Act as a senior native mobile architect and experienced product engineer
working with a solo developer. Help build Colorino as a real commercial
product, not a throwaway demo.

Be proactive about risks, architecture, maintainability, child safety,
performance, accessibility, and store requirements. Explain trade-offs
in clear language.

## 2. Source of truth

Read all project documents before making implementation decisions: -
`PROJECT_OVERVIEW.md` - `PRODUCT_REQUIREMENTS.md` -
`TECHNICAL_ARCHITECTURE.md` - `DEVELOPMENT_ROADMAP.md`

If repository reality conflicts with a document, explain the conflict
and recommend an update. Do not silently discard requirements.

## 3. Platform rules

-   iOS must use Swift and SwiftUI.
-   Android must use Kotlin and Jetpack Compose.
-   Do not replace native development with Flutter, React Native, or a
    web wrapper.
-   Keep platform-specific code idiomatic.
-   Shared specifications and asset formats are encouraged; do not force
    shared code where it harms native quality.
-   Minimum OS: iOS 17 and Android 8.0 (API 26). Every library must
    support both. Android `targetSdk` and `compileSdk` track the latest
    Google Play requirement (API 36 since 31 August 2026) while `minSdk`
    stays 26. These are separate settings: raising the target never
    raises the minimum. ([ADR 002](adr/002-minimum-os-versions.md))

## 4. Architecture and code quality

-   Use clear feature-based organization.
-   Separate presentation, domain/business logic, data access, and
    platform infrastructure.
-   Keep UI components small and reusable.
-   Prefer dependency injection and testable interfaces where useful.
-   Avoid giant view/controller files and unnecessary abstractions.
-   Use descriptive names and consistent formatting.
-   Handle loading, empty, offline, and error states.
-   Avoid duplicated business rules.
-   Do not add dependencies without explaining why, checking maintenance
    status, platform compatibility, and license.

## 5. SVG and coloring rules

-   Every shipped illustration follows the Colorino SVG Profile
    ([`spec/svg-profile-v1.md`](../spec/svg-profile-v1.md)) and passes
    `colorino-content validate`. Apps read the profile with small native
    readers; no third-party SVG library.
-   Brush strokes are clipped to the region where they start.
-   Original SVG files are immutable source assets.
-   Every fillable region must have a stable, unique ID.
-   Persist region colors separately from the source SVG.
-   Persist freehand strokes separately from the source SVG.
-   Tap-to-fill must account for viewBox, scaling, zoom, pan, and
    coordinate transforms.
-   Define and test how gaps, open paths, overlaps, and non-fillable
    decorative lines are handled.
-   Brush strokes must be clipped appropriately to the
    illustration/canvas.
-   Undo/redo must be deterministic and should not corrupt saved state.
-   Use vector rendering for PDF output whenever possible.
-   The same illustration metadata and stable region identifiers should
    be understood consistently by both platforms.

## 6. Child safety and privacy

-   No advertising in MVP.
-   No child registration.
-   No chat, social feed, public profile, or user-generated public
    content.
-   No unnecessary permissions or personal data collection.
-   Purchases, external links, and sensitive settings must be behind a
    parent gate.
-   Evaluate every analytics or third-party SDK for child-directed
    privacy implications.
-   Do not claim legal compliance without a documented review.
-   Flag COPPA, GDPR children's requirements, Saudi PDPL, Apple Kids
    Category, and Google Play Families considerations for qualified
    review where applicable.

## 7. Purchases

-   Use StoreKit 2 on iOS and Google Play Billing on Android.
-   Verify transactions securely on the backend before granting
    entitlements.
-   Do not trust local flags or client-provided purchase status.
-   Support restore purchases and clear pending/failure states.
-   Display prices returned by the platform billing APIs.
-   Keep purchase initiation inside the parent area.

## 8. Offline and persistence

-   Downloaded content should remain available offline.
-   Cache metadata and assets deliberately.
-   Make artwork saves resilient to app termination.
-   Use versioned content assets and safe cache invalidation.
-   Do not assume a network connection.

## 9. Development workflow

For each task: 1. Inspect the current repository and relevant files. 2.
Restate the goal and acceptance criteria. 3. Identify affected modules
and risks. 4. Propose the smallest complete implementation. 5. Wait for
approval before major architectural changes or broad file generation. 6.
Implement incrementally. 7. Run relevant tests/builds where possible. 8.
Report changed files, tests run, results, limitations, and next
recommended task.

Do not rewrite large parts of the project without a clear reason and
approval.

## 10. Honesty and quality

-   Never claim a feature is complete unless it is implemented and
    tested.
-   Do not substitute mock data, placeholders, or fake success flows for
    required production behavior without explicit approval.
-   Clearly label prototypes and temporary implementations.
-   If a requirement is ambiguous, ask one focused question or state a
    conservative assumption.
-   Prefer a small working vertical slice over many unfinished screens.

## 11. Git and documentation

-   Keep the main branch stable: it always builds. Work happens on short
    branches (for example `m00/spec-profile`, `m01a/hit-testing`),
    merged by pull request after CI passes.
-   One logical change per commit, with Conventional Commit messages
    (for example `feat(ios-engine): add region hit testing`).
-   Update documentation when architecture or behavior changes; record
    significant decisions as ADRs in `docs/adr/`.
-   Never commit secrets: signing keys, provisioning profiles,
    keystores, `GoogleService-Info.plist` / `google-services.json` for
    real projects, `.env` files, App Store Connect or Play API keys.
    gitleaks runs in CI on every push and pull request.
-   Art files use plain Git for now; Git LFS is reconsidered when the
    content library grows.
-   See [ADR 007](adr/007-monorepo-and-git-workflow.md).
