# ADR 014: Name coloring pages built on the device

- Status: Accepted (plan approved by Ahmed on 2026-12-17)
- Date: 2026-12-17
- Deciders: Ahmed Nasr

## Context

Ahmed wants pages that show a child's own name in bubble letters to color: three names free for everyone (Dima, Eyad, Layan), and any other name made by a parent for a one-time payment, with a one-name page and a two-name page. Name pages must print blank, colored or both, like every page. There is no backend until Phase 5 ([ADR 006](006-local-first-backend-staging.md)), the app is in the Kids Category ([ADR 004](004-kids-category-age-band.md)), and the apps use no third-party SVG or font libraries ([ADR 001](001-svg-profile-and-native-rendering.md)).

## Decision

- **Generated on the device, stored as an ordinary page.** The app lays out the name with the platform text system (CoreText on iOS, `Paint.getTextPath` on Android) and writes a Colorino SVG Profile file and manifest from a page template. The coloring engine, saving, My Art and printing are unchanged. Rules: [spec/name-pages-v1.md](../../spec/name-pages-v1.md).
- **One region per letter, one merged outline.** Each glyph is a colorable region. The outline is the letter shapes stroked and merged, so joined Arabic letters show no seams.
- **Font:** Baloo Bhaijaan 2 ExtraBold, already the brand's display font ([ADR 010](010-brand-identity.md)). SIL Open Font License 1.1: bundling in a paid app is allowed; the file is never modified; the license ships in the app.
- **More fonts (December 2026):** Ahmed chose four more for the name only: Lemonada and Marhey (Latin and Arabic), Sniglet and Luckiest Guy (Latin only). All are free for commercial use (SIL OFL 1.1; Luckiest Guy Apache 2.0), bundled unmodified, licenses in the app's credits. They are name page fonts, not UI fonts, so [ADR 010](010-brand-identity.md)'s UI font rules are unchanged. The page records its font (spec §5.5, §8).
- **Templates** are decoration pages drawn by our scripts with one or two name boxes. The pipeline checks that decorations never overlap a name box.
- **Layout is pure arithmetic** on ink boxes reported by the text system, with shared fixtures, so both apps place letters the same way.
- **Free names** are listed in `content/names/free-names.json` and generated the first time they are opened.
- **Paid names (Milestone N3):** two StoreKit 2 consumable products, "one name page" (`app.colorino.ios.name.one`) and "two names page" (`app.colorino.ios.name.two`), bought behind the parental gate after the parent sees the exact page. The page is saved before the transaction is finished. Each purchase carries a random app account token; the names it is for are kept on the device under that token until the page is saved, so an Ask to Buy approval or a purchase interrupted by a crash is still delivered on the next launch. Spelling can be fixed free until the child starts coloring the page. Android uses Play Billing consumables.
- **Privacy:** the name stays on the device: never sent, logged or used in file names. The App Store privacy label stays "Data Not Collected".
- **Safety:** a small blocklist of whole words in English and Arabic refuses rude names. A grown-up types every custom name.
- **Order of work:** iOS first (English, then Arabic), Android after iOS is finished, passing the same fixtures.

## Alternatives considered

- **Pre-rendered names in the content pipeline:** only works for a fixed list; custom names need on-device generation anyway, so one generator serves both.
- **A font-parsing library (opentype.js, HarfBuzz):** a new dependency for what CoreText and Android text already do, including Arabic joining.
- **A non-consumable "unlimited names" unlock:** simpler restore, but cannot be priced per name. Can be added later without rework.

## Consequences

- Consumables are not restored by Apple: deleting the app loses purchased name pages until Phase 5 adds backup. The purchase screen says so.
- Letter shapes may differ by a fraction of a unit between iOS and Android (Android reads curves as short lines). Pages are generated and stored per device, so this never moves letters under a child's coloring.
- Each new template is reviewed like any page and must pass `npm run validate:content`.
