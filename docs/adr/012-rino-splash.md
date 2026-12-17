# ADR 012: Splash, Rino draws the logo, then it bounces

- Status: Accepted (amends the splash part of ADR 010)
- Date: 2026-12-17
- Deciders: Ahmed Nasr

## Context

The first splash (ADR 010, shipped in PR 5) filled the logo's regions with a pop in about 1.1 s. Ahmed found it unimpressive. Three livelier concepts were prototyped and played side by side (Rino draws the logo, Paint drops, Rainbow stamp). On 2026-12-17 Ahmed chose **Rino draws the logo**. After seeing it he asked for no rainbow and for the logo to act like a bouncing ball. Two bounce concepts were played side by side (Rino draws it then it bounces, and a Bouncy ball that paints a region on each landing), and he chose **Rino draws it, then it bounces**.

## Decision

- The launch frame shows the **faint outline** of the mark (22% plum) on cream, so it reads as a guide that Rino traces.
- In the app, Rino runs in, traces the circle and the two curves in bold, scribbles each region in crayon, the scribbles settle into solid color, the sparkle twinkles, Rino hops aside and waves, and the name pops in. Then the finished logo jumps like a ball: it stretches, takes off, lands with a squash and four small dust puffs, makes a second small hop and settles with the sparkle. A soft shadow under it shrinks as it rises. It lasts about 2.45 s.
- The full show plays on the **first launch of each local calendar day**. Later launches play a **0.6 s short version** without Rino, so a child who opens the app often never waits.
- Unchanged from ADR 010: a tap skips to Home, Reduce Motion / Remove animations shows the finished frame, and there is no spinner.
- **Sound (amended 2026-12-17):** after seeing the bounce Ahmed asked for sound effects on the splash. This replaces ADR 010's "no sound at launch". While sound effects are on, the full show plays four soft cues (crayon scribble, two boings on landing, the second softer, and a twinkle); the short version plays one quiet twinkle; Reduce Motion plays none. They use the same sound switch, the `.ambient` session (so the silent switch mutes them) and original synthesized files (`tools/sounds/synthesize.py`). A tap stops them. Cue times are in the `splash.sound` tokens.
- The timeline lives in the `splash` tokens. Both apps copy the numbers.

## Consequences

- The `splash` tokens change shape (`full`, `short`, `guideOpacity`, `fullOncePerDay`), and the token test checks both versions against their exit times.
- `brand/app-icon/splash-icon.svg` and the iOS `LaunchMark` images are the faint outline. Android uses the same icon when its UI is built.
- iOS stores the day of the last full show in `UserDefaults` (`colorino.splash.lastFullDay`). It is not personal data and never leaves the device.
- The bounce is plain 2D transforms of the logo (lift, scale about the bottom of the circle), so it needs no new dependency and Android can copy it with `graphicsLayer`.
- The short version and Reduce Motion do not bounce.
- The longer full show is acceptable because it is skippable and plays at most once a day.
