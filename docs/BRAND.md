# Colorino brand and design system

How Colorino looks, sounds and feels on iOS and Android. The decision record is [ADR 010](adr/010-brand-identity.md). Exact values live in [`brand/tokens/colorino.tokens.json`](../brand/tokens/colorino.tokens.json); when this guide and the tokens differ, the tokens win and this guide is fixed.

Personality: playful, friendly, calm, safe, creative and premium.

## 1. Name and tagline

| | English | Arabic |
|---|---|---|
| Name | Colorino | كولورينو |
| Tagline | Little colors. Big imagination. | ألوان صغيرة. خيال كبير. |

Use exactly these spellings everywhere: apps, stores, PDFs, the website and support messages.

## 2. Logo

The logo is the **Color-in O**: a circle cut into four regions like a coloring page. Three are filled in grape, tangerine and sunny; one is left empty, waiting for the child; a berry sparkle marks the moment of filling.

| File (`brand/logo/`) | Use |
|---|---|
| `colorino-mark.svg` | Default mark, light backgrounds |
| `colorino-mark-on-dark.svg` | Mark on night or other dark backgrounds |
| `colorino-mark-outline.svg`, `-outline-on-dark.svg` | Launch frames only (the splash starts from the outline) |
| `colorino-mark-mono.svg` | One-color uses: Android themed icon, embossing, single-color print |
| `colorino-lockup-en.svg`, `-on-dark.svg` | Mark + “Colorino”, mark on the left |
| `colorino-lockup-ar.svg`, `-on-dark.svg` | Mark + “كولورينو”, mark on the right |

Rules:

- Never mirror, rotate, stretch, recolor, outline or add effects to the mark. In Arabic only the lockup order changes.
- Clear space around the mark: at least a quarter of its width on every side.
- Minimum size: mark 24 pt/dp; lockup 32 pt/dp tall.
- Use the lockup that matches the app language. Use the mark alone where space is tight or the language is unknown (the launch frame).
- The wordmark is outlined artwork in Baloo Bhaijaan 2 ExtraBold. Never retype it in a font.

## 3. Mascot: Rino

Rino is a smiling purple crayon (`brand/mascot/rino.svg`). Rino guides onboarding, fills empty states and cheers finished pages. Rino is never the app icon and never appears in ads or anything that pushes a purchase to children. New poses are drawn in the same style: plum 5 px outlines, flat crayon colors, round friendly shapes.

## 4. App icon and splash

| File (`brand/app-icon/`) | Use |
|---|---|
| `ios-app-icon-1024.svg` | iOS app icon source: full square, the system applies the mask |
| `android-adaptive-foreground.svg`, `-background.svg` | Android adaptive icon, 108 dp canvas, mark inside the 66 dp safe zone |
| `android-adaptive-monochrome.svg` | Android 13+ themed icon layer |
| `splash-icon.svg`, `-on-dark.svg` | Launch frame icon: 240 dp canvas, contents inside the 160 dp circle |

Splash behaviour (timings in the `splash` tokens):

1. The OS shows the launch frame: background cream (night in dark mode) and the outline mark, 120 pt/dp, centred, with no text so it is never in the wrong language.
2. The app's first frame draws the same outline in the same place, then fills grape, tangerine and sunny one after another with a small pop, twinkles the sparkle and raises the wordmark in the app language.
3. About 1.1 s after the first frame it crossfades to Home. If local data is still loading, the last frame holds with the sparkle twinkling. No spinner.
4. A tap anywhere skips to Home. Reduce Motion (iOS) or Remove animations (Android) shows the finished frame at once and only crossfades. The splash never plays sound.

Platform notes:

- **iOS:** `UILaunchScreen` in Info.plist with a background color asset and the outline mark as a vector image asset. The animation is a SwiftUI view drawn with the app's own SVG reader.
- **Android:** `androidx.core:core-splashscreen` gives the same splash from API 26 to the latest release. The system splash icon is static on every version; Compose continues from `setOnExitAnimationListener`. No separate splash Activity.

## 5. Color

| Role | Token | Value | Notes |
|---|---|---|---|
| Background | `color.base.cream` | `#FFF9F2` | |
| Panels, parent area | `color.base.lavenderMist` | `#F1ECFA` | |
| Cards, coloring page | `color.base.white` | `#FFFFFF` | |
| Text, icons, outlines | `color.base.plum` | `#3E3654` | 10.8:1 on cream |
| Secondary text | `color.base.plumSoft` | `#6B6480` | 5.3:1 on cream |
| Dark background | `color.base.night` | `#2E2840` | cream text 13.4:1 |
| Primary action | `color.crayon.grape` | `#6A4FE0` | white label 5.5:1 |

- **Pastel surfaces** (lavender `#B9A7F5`, mint `#A8E6CF`, peach `#FFBFA8`, butter `#FFE49A`, sky `#A9DDF5`): tool chips, tiles and panels with plum icons on top. Never used for text.
- **Crayon accents** (tangerine `#FF8A3D`, sunny `#F2B705`, berry `#E0457B`, teal `#1F9D8A`, ocean `#2C7FD6`): the logo, celebrations and illustrations. Never used for text.
- The child's **coloring palette** is content, not brand: about 24 crayons including a full range of skin tones, brown, black, white and grey, each with a spoken name in both languages.
- Every pair the apps rely on is listed under `contrast` in the tokens and checked in CI.

## 6. Typography

| Role | English | Arabic |
|---|---|---|
| Display, title, headline | Nunito ExtraBold / Bold | Baloo Bhaijaan 2 ExtraBold / Bold |
| Body, descriptions | Nunito Regular | Tajawal Regular |
| Labels, buttons | Nunito Bold | Tajawal Bold |
| Captions (parent area) | Nunito Regular | Tajawal Medium |

- Sizes and line heights are in the `typography` tokens. Arabic body text is one step larger with more line height (1.7) for readability.
- Ship only these weights: Nunito 400/700/800, Baloo Bhaijaan 2 700/800, Tajawal 400/500/700. No italics, no letter spacing on Arabic.
- Children aged 2–6 mostly do not read: the child side is icon-first and every control has a spoken label. Text is for parents and older children, and it follows Dynamic Type and Android font scale.
- Licences: all three are SIL OFL 1.1. Bundle the font files with the app (no runtime download) and show the OFL text in the parent area's credits.

## 7. Shape, depth and touch

- Rounded everything: radius 12 (small), 20 (tiles), 28 (cards), full (buttons). iOS uses continuous corners.
- “Sticker” depth: a solid 4–6 pt bottom edge in the darker pastel edge color, no blur. Pressed buttons move down 3 pt.
- Icons use 2.5–3 pt plum strokes with round ends, matching the line art of the coloring pages.
- Touch targets: child tools and swatches at least 56 pt/dp with 12 pt gaps; main child actions 64–72 pt/dp; parent area 44 pt (iOS) / 48 dp (Android).
- No long press, double tap or precise drag required of children; zoom has buttons as well as pinch; no typing on the child side; nothing a child needs sits near screen corners.
- Selection is shown by a grape ring and a check, never by color alone.

## 8. Motion

- Short and springy: 150–350 ms, a small overshoot on taps and fills.
- Celebrations last under 1.5 s and never block the next tap.
- Reduce Motion / Remove animations: no scaling or bouncing, crossfades only.
- Nothing flashes more than three times a second.

## 9. Sound

- Gentle sound effects are **on by default**.
- Sounds are short, soft and pleasant: a soft “blop” on fill, a light tick on tool change, a small chime on save. No continuous brush sound, no repeated or attention-grabbing sounds, loudness matched across all effects.
- A mute/unmute button is always reachable by the child on the coloring screen. The parent area has the same switch. The choice is saved on the device and restored on every launch.
- No background music by default and no sound at launch. Sound never plays without a tap from the child.
- iOS: `AVAudioSession` category `.ambient`, so the silent switch mutes the app and other audio keeps playing. Android: `SoundPool` with sonification audio attributes on the media volume.
- Every sound file is original or commercially licensed, with its licence recorded next to it.

## 10. Haptics

- Fill: light impact. Choosing a color: selection tick. Saving: success.
- iOS 17: SwiftUI `.sensoryFeedback`. Android: `performHapticFeedback`, `CONFIRM` and `CLOCK_TICK` on API 30+, `VIRTUAL_KEY` before that.
- Never during brushing, never faster than about ten per second. Respect the system setting; the parent area has a switch (on by default).

## 11. Right-to-left

- In Arabic, mirror layout order, back arrows, undo/redo, progress and the tool row.
- Never mirror the logo, artwork, brush strokes, the color wheel or media controls.
- Numbers follow the app language.

## 12. Child safety and accessibility

- Text contrast 4.5:1 or better; selection rings and focus 3:1 or better.
- Every icon button has a spoken label in both languages; coloring regions are labelled as the spec describes.
- No dark patterns: no countdowns, no purchase prompts on the child side, links and purchases only behind the parental gate.
