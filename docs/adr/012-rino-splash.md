# ADR 012: Splash, Rino draws the logo

- Status: Accepted (amends the splash part of ADR 010)
- Date: 2026-12-17
- Deciders: Ahmed Nasr

## Context

The first splash (ADR 010, shipped in PR 5) filled the logo's regions with a pop in about 1.1 s. Ahmed found it unimpressive. Three livelier concepts were prototyped and played side by side (Rino draws the logo, Paint drops, Rainbow stamp). On 2026-12-17 Ahmed chose **Rino draws the logo**.

## Decision

- The launch frame shows the **faint outline** of the mark (22% plum) on cream, so it reads as a guide that Rino traces.
- In the app, Rino runs in, traces the circle and the two curves in bold, scribbles each region in crayon, the scribbles settle into solid color, the sparkle twinkles, Rino hops aside and waves, and the name pops in. It lasts about 2.1 s.
- The full show plays on the **first launch of each local calendar day**. Later launches play a **0.6 s short version** without Rino, so a child who opens the app often never waits.
- Unchanged from ADR 010: a tap skips to Home, Reduce Motion / Remove animations shows the finished frame, there is no sound at launch, and no spinner.
- The timeline lives in the `splash` tokens. Both apps copy the numbers.

## Consequences

- The `splash` tokens change shape (`full`, `short`, `guideOpacity`, `fullOncePerDay`), and the token test checks both versions against their exit times.
- `brand/app-icon/splash-icon.svg` and the iOS `LaunchMark` images are the faint outline. Android uses the same icon when its UI is built.
- iOS stores the day of the last full show in `UserDefaults` (`colorino.splash.lastFullDay`). It is not personal data and never leaves the device.
- The longer full show is acceptable because it is skippable and plays at most once a day.
