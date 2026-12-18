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
| `splash-icon.svg`, `-on-dark.svg` | Launch frame icon: the faint (22%) outline of the mark on a 240 dp canvas, circle 150 dp wide, inside the 160 dp circle |

Splash behaviour: **Rino draws the logo, then it bounces** ([ADR 012](adr/012-rino-splash.md); timings in the `splash` tokens):

1. The OS shows the launch frame: cream and the faint outline of the mark, centred in the safe area, with no text so it is never in the wrong language.
2. The app's first frame draws the same faint outline in the same place. Rino runs in from the bottom corner and traces the circle and the two curves in bold, then scribbles grape, tangerine and sunny into their regions in crayon. The scribbles settle into solid color, the sparkle twinkles, Rino hops aside and waves, and the name pops in, in the app language. Then the logo jumps like a ball: a stretch, a jump, a squashed landing with small dust puffs, a second small hop, and it settles as the sparkle twinkles. A soft shadow underneath shrinks as it rises. There is no rainbow.
3. The full show (about 3.25 s: the animation runs at a gentle pace, then the finished logo holds still for 0.2 s) plays on every launch. It starts only once the app has finished loading (the launch frame stays up until then), and it runs on its own clock, so a busy moment pauses Rino instead of skipping the drawing. A parent can turn it off with **Opening animation** in the parent area; then the app goes from the launch frame straight to Home.
4. Then it crossfades to Home. A tap anywhere skips straight to Home. Reduce Motion (iOS) or Remove animations (Android) shows the finished frame with Rino, holds it briefly and crossfades. When sound effects are on, the splash plays a few soft cues (below and §9); a tap stops them.

Platform notes:

- **iOS:** `UILaunchScreen` in Info.plist with a background color asset and the faint outline as an image asset (`LaunchMark`, rendered from `splash-icon.svg`). The animation is a SwiftUI `Canvas` in a `TimelineView`; the timeline is a pure function of time in `RinoSplash.swift`.
- **Android:** `androidx.core:core-splashscreen` gives the same launch frame from API 26 to the latest release, with `splash-icon.svg` as the static icon. Compose continues from `setOnExitAnimationListener` with the same timeline. No separate splash Activity.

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
- Name pages may also draw the child's name in Lemonada, Marhey, Sniglet or Luckiest Guy ([ADR 014](adr/014-name-pages.md)); these are never used for interface text, except to preview themselves in the name maker.
- Licences: all three are SIL OFL 1.1. Bundle the font files with the app (no runtime download) and show the OFL text in the parent area's credits.

## 7. Shape, depth and touch

- Rounded everything: radius 12 (small), 20 (tiles), 28 (cards), full (buttons). iOS uses continuous corners.
- “Sticker” depth: a solid 4–6 pt bottom edge in the darker pastel edge color, no blur. Pressed buttons move down 3 pt.
- Icons use 2.5–3 pt plum strokes with round ends, matching the line art of the coloring pages.
- Touch targets: child tools and swatches at least 56 pt/dp with 12 pt gaps; main child actions 64–72 pt/dp; parent area 44 pt (iOS) / 48 dp (Android).
- Large windows (ADR 015): when the window is regular in both directions (an iPad full screen, a wide Split View), sizes grow: child tools 68, swatches 60, shelf thumbnails 168 wide, book cards 380, screen padding 32, gate keys 84 (`layout.regular` in the tokens). Sizes follow the window, never the device model, so Slide Over and a narrow Split View keep phone sizes. In a landscape-shaped window the coloring tools and palette sit beside the page (on the left in Arabic).
- No long press, double tap or precise drag required of children; zoom has buttons as well as pinch; no typing on the child side; nothing a child needs sits near screen corners.
- Selection is shown by a grape ring and a check, never by color alone.

## 8. Motion

- Short and springy: 150–350 ms, a small overshoot on taps and fills.
- Celebrations last under 1.5 s and never block the next tap.
- Reduce Motion / Remove animations: no scaling or bouncing, crossfades only.
- Nothing flashes more than three times a second.
- The moments (iOS `Design/Motion.swift`, Ahmed's picks 2026-12-18):
  - **Page finished:** when every region of a page is colored, confetti falls and Rino pops up with "You did it!" and a soft chime. It lets touches through and is gone within 1.5 s; a tap dismisses it.
  - **Cards hop in:** book cards on the Color and Books tabs spring up one after another when they first appear.
  - **Rino idles on Home:** every few seconds, and on a tap, Rino gives a little hop and a wave. No sound.
  - **Unlock moment:** when a pack is bought, its lock pops up and springs open while the pages fan out and settle, with a chime.
  - Under Reduce Motion: no confetti, hops or fans; the celebration and unlock keep only their fade and chime.

## 9. Sound

- Gentle sound effects are **on by default**.
- Sounds are short, soft and pleasant: a soft “blop” on fill, a light tick on tool change, a small chime on save. No continuous brush sound, no repeated or attention-grabbing sounds, loudness matched across all effects.
- Sound effects are switched on and off in the parent area only (**Sound and feel → Sound effects**); the child screens have no mute button (Ahmed's decision, 2026-12-18). The choice is saved on the device and restored on every launch.
- No background music by default. Apart from the splash, sound never plays without a tap from the child.
- **Splash cues** (Ahmed, 2026-12-17; ADR 012): the full show plays a quiet crayon scribble while Rino colors, a soft rubber-ball boing on each landing (the second at half volume) and a twinkle with the sparkle. Reduce Motion plays nothing. Timings in the `splash.sound` tokens. They obey the same sound switch and silent switch as every other sound.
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
