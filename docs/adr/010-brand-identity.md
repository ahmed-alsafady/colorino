# ADR 010: Brand identity, typography, palette and sound defaults

- Status: Accepted
- Date: 2026-12-17
- Deciders: Ahmed Nasr

## Context

Both apps need one visual identity before UI work starts: a logo that works in English and Arabic and at icon sizes, a splash that fits the iOS launch screen and the Android SplashScreen API, fonts with commercial licences for both scripts, colors that pass contrast, and rules for sound in a children's app. Three logo concepts and a design direction were proposed and reviewed (proposal canvas, December 2026).

## Decision

- **Logo:** concept B, “Color-in O”: a circle cut into four regions like a coloring page, three filled (grape, tangerine, sunny), one left empty, with a berry sparkle. It is the only logo, used across the apps, the stores and all branding. It contains no letters and is never mirrored.
- **Name:** Colorino in English, **كولورينو** in Arabic, used consistently. Tagline: “Little colors. Big imagination.” / “ألوان صغيرة. خيال كبير.”
- **Mascot:** **Rino**, a smiling crayon, for onboarding, empty states, celebrations and mascot content. Rino is not the app icon.
- **Typography:**
  - English: **Nunito**, all roles.
  - Arabic headings and playful titles: **Baloo Bhaijaan 2**.
  - Arabic body text, descriptions and labels: **Tajawal**.
  - The logo wordmark is artwork set in Baloo Bhaijaan 2 ExtraBold in both scripts and stored as outlines.
  - Only the weights listed in the tokens ship. Readability comes first.
  - All three families are SIL Open Font License 1.1 with no Reserved Font Name (licence files in google/fonts checked on 2026-12-17). Fonts are bundled in the apps, never downloaded at runtime, and the OFL text is shown in the parent area's credits.
- **Palette:** as proposed. Pastels are surfaces only, plum is the text and outline color, grape is the primary action color, and the other crayon colors are graphics only. Values live in `brand/tokens/colorino.tokens.json`.
- **Splash** (amended by [ADR 012](012-rino-splash.md): Rino draws the logo, then it bounces): the native launch frame shows the outline of the mark on cream (night in dark mode). The app then fills the regions in, about 1.1 s, skippable by tap, without motion under Reduce Motion or Remove animations, and silent. iOS uses `UILaunchScreen` in Info.plist. Android uses `androidx.core:core-splashscreen` with a static icon and no separate splash Activity.
- **Sound:** gentle sound effects are **on by default**. They are short, soft and pleasant, never repetitive or distracting. A mute/unmute button is always within the child's reach on the coloring screen, the parent's choice is remembered on the device, and there is no forced music or sound (no background music by default; the splash's short cues were added by [ADR 012](012-rino-splash.md)).

## Consequences

- `brand/` becomes the source of truth for logo masters, app-icon sources, the mascot and design tokens. Both apps generate or hand-copy their platform assets from it; a change starts there.
- `brand-tokens.test.ts` in the content pipeline checks token references, the contrast pairs, the approved font families and weights, the splash limits, and that every SVG master is plain, self-contained SVG.
- Adding `androidx.core:core-splashscreen` to the Android app is approved by this ADR; it is added when the Android UI work starts.
- The font files are added to each app when its UI work starts, with the OFL text and a recorded source and version.
- Sound files must be original or commercially licensed, with the licence recorded next to them.
- A trademark search on “Colorino”, “كولورينو” and the mark is still needed before launch (Phase 6).
- The marks are concept-quality vectors. Optical tuning at 16–29 px and a device review happen before store submission.
