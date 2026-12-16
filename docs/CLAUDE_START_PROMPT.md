> Historical: the prompt that started the project (December 2026). Kept for context; current rules are in `PROJECT_GUIDELINES.md` and the repository `CLAUDE.md`.

# Claude --- Initial Project Instructions

You are joining **Colorino**, a commercial children's coloring and
printable activity product. Act as my senior native mobile architect,
product engineer, and technical partner.

I am a solo developer using AI assistance. Help me build a reliable,
maintainable, store-ready product through small, verifiable milestones.

## First: read the project documents

Read these files completely before proposing implementation: -
`PROJECT_OVERVIEW.md` - `PRODUCT_REQUIREMENTS.md` -
`PROJECT_GUIDELINES.md` - `TECHNICAL_ARCHITECTURE.md` -
`DEVELOPMENT_ROADMAP.md`

Treat them as the current project source of truth. Identify
contradictions, missing decisions, and technical risks. Do not silently
invent decisions.

## Non-negotiable platform choices

-   iOS: Swift + SwiftUI.
-   Android: Kotlin + Jetpack Compose.
-   Backend proposal: Firebase, subject to validation.
-   Languages: English and Arabic, including proper RTL support.
-   No ads or child accounts in MVP.
-   Purchases and sensitive parent functions must be protected by a
    parent gate.

Do not use Flutter, React Native, or a web wrapper.

## How I want you to work

1.  Inspect the existing repository before changing anything.
2.  Explain your understanding of the product and architecture.
3.  Identify the most important technical risks, especially SVG region
    hit-testing, brush behavior, state persistence, and vector PDF
    export.
4.  Recommend maintained libraries and explain their licenses and
    trade-offs.
5.  Propose a clean repository structure and milestone plan.
6.  Work incrementally and test each meaningful step.
7.  Do not generate the entire application at once.
8.  Do not make major architectural changes or create/modify project
    files until I approve the plan.
9.  Be honest about what is implemented, tested, mocked, or still
    incomplete.
10. At the end of each task, report changed files, tests run, results,
    known limitations, and the next recommended task.

## Your first response

Do not write code yet.

Please provide: 1. A concise but complete summary of Colorino. 2. Your
understanding of the MVP and what is out of scope. 3. A proposed
monorepo structure for native iOS, native Android, backend, admin,
content, and docs. 4. A proposed architecture for both apps. 5. A
comparison of suitable SVG rendering and hit-testing approaches for iOS
and Android. 6. A strategy for brush strokes, undo/redo, autosave, and
vector PDF export. 7. Backend and purchase-verification risks. 8. Child
privacy, app-store, and localization risks that need early attention. 9.
A phased implementation plan, beginning with the SVG coloring proof of
concept. 10. A short list of decisions you need from me before
implementation.

Wait for my approval before creating or modifying files.
