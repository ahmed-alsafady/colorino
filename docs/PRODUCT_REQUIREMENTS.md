# Colorino --- Product Requirements

## 1. Product goal

Deliver a polished native iOS and Android app where children can browse
coloring books, color illustrations digitally, save their work, and
where parents can export blank or completed pages as print-ready PDFs.

## 2. User types

### Child user

-   Uses the app without registration.
-   Browses free and already-unlocked content.
-   Colors, saves, and revisits artwork.
-   Does not access purchases, external links, or sensitive settings
    directly.

### Parent/guardian

-   Enters a protected parent area.
-   Purchases books and restores purchases.
-   Manages downloads, printing, language, privacy, and support.

No child account system is required for MVP.

## 3. Main navigation

Suggested primary destinations: - Home - Books - My Artwork - Parents

Keep the child-facing navigation simple, visual, and accessible to young
users.

## 4. Required screens

### 4.1 Splash and onboarding

-   Display Colorino logo/mascot.
-   Load essential local state and show a useful offline state.
-   Explain coloring, saving, and printing in simple language.
-   Allow language selection (English or Arabic). The first launch
    follows the device language when it is Arabic or English, otherwise
    English.
-   Do not require account creation.

### 4.2 Home

-   Featured books and collections.
-   Continue coloring.
-   Free books.
-   Categories.
-   New collections.
-   Recently saved artwork where appropriate.

### 4.3 Categories and catalog

Initial category ideas: - Animals - Dinosaurs - Vehicles - Fantasy -
Nature - Space - Education

Support search/filtering only if it remains simple and age-appropriate.

### 4.4 Book details

Show: - Cover. - Localized title and description. - Page count. -
Suggested age range. - Preview pages. - Free or premium status. -
Start/download action.

Do not put purchase prompts in the child-facing experience. For locked
content, direct the child to ask a parent and route any purchase flow
through the parent gate.

### 4.5 Coloring workspace

This is the core experience. Requirements:

-   Render the original SVG illustration sharply at different screen
    sizes.
-   Tap-to-fill enclosed regions: one tap colors one region.
-   Brush/freehand coloring. Every stroke stays inside the region where
    the finger first touched; paint never crosses into a neighbouring
    region or the background (a stroke started on the dinosaur's body
    cannot color its head).
-   Color palette and custom color selection. The last four colors
    put on a page lead the palette, so a mixed custom color is easy to
    find again.
-   "Find missed spots": one button makes every region that is still
    empty glow, so a child can finish a busy page.
-   Color ideas: "Show me" opens a colored example of the page, and a
    light bulb in the palette offers the page's own colors. Both come
    from per-region suggested colors in the manifest, drawn on the
    device (no stored images), and a parent can turn them off.
-   Eraser: dragging erases brush paint inside the starting region and
    reveals the region's fill; tapping a region clears its fill. The
    eraser never removes line art.
-   Undo and redo, covering fills, brush strokes, eraser actions and
    reset.
-   Zoom and pan.
-   Reset with confirmation.
-   Autosave.
-   Preserve artwork when the app closes or is interrupted.
-   Provide a simple, child-friendly interface that works without
    reading: icon-first tools and large touch targets.
-   Keep the canvas as large as practical.
-   Support phone and tablet layouts.

Detailed behavior: [`spec/artwork-format-v1.md`](../spec/artwork-format-v1.md).

The original SVG must never be destructively edited. Save coloring as a
separate state/layer keyed to stable region IDs, plus any freehand
strokes.

### 4.6 My Artwork

-   Show saved artwork in a gallery.
-   Display the related illustration/book and last modified date.
-   Continue editing.
-   Export or print.
-   Delete with confirmation.

### 4.7 Export and print

Parents and/or permitted app flows should be able to: - Export a blank
coloring page. - Export completed colored artwork. - Export a single
page or supported book bundle. - Print through native iOS and Android
print flows.

PDF requirements: - Vector-quality output wherever possible. - A4
portrait as the initial default. - Correct physical page dimensions and
margins. - Preserve aspect ratio; do not stretch artwork. - Blank export
uses the original SVG. - Colored export combines the original SVG with
saved region colors and brush layer. - Do not use a low-resolution
screen screenshot as the print master.

### 4.8 Parent gate

-   Protect purchases, external navigation, sensitive settings, and
    parent-only functionality.
-   Use an age-appropriate adult task or equivalent mechanism.
-   Do not rely on a fixed PIN that is plainly exposed in the child UI.
-   Avoid making the gate frustrating for legitimate parents.

### 4.9 Parent dashboard

-   Browse and manage purchased books.
-   Restore purchases.
-   Manage downloads.
-   Language and print preferences.
-   Privacy policy, terms, support.
-   Subscription management if subscriptions are introduced.

### 4.10 Premium store

-   Show book previews, page count, description, and localized price
    from the store API.
-   Initiate purchase only after passing the parent gate.
-   Support purchase cancellation, pending state, errors, and restore.
-   Never unlock content based solely on a client-side boolean.

### 4.11 Settings

-   Language: an in-app English/Arabic switch for parents. The choice is
    saved, applies immediately across the whole app, and switches the
    layout direction (RTL for Arabic). Known iOS limitation: system
    screens owned by iOS (share sheet, print dialog, purchase sheet) may
    keep the previous language until the app is next launched.
-   Print preferences.
-   Storage/download management.
-   Privacy policy.
-   Terms.
-   Support.
-   App version.

## 5. MVP functional requirements

Must-have: 1. English and Arabic localization, including real RTL
layouts. 2. Native iOS and Android apps. 3. Home, categories, catalog,
and book details. 4. Free and premium content states. 5. SVG rendering
and tap-to-fill. 6. Brush, eraser, palette, undo, redo, zoom, and pan.
7. Autosave and local artwork gallery. 8. Offline access to downloaded
content. 9. Blank and colored PDF export. 10. Native printing. 11.
Parent gate and basic parent area. 12. Individual in-app purchases and
restore. 13. Basic content administration workflow.

Subscription may be architected for later but is not a launch blocker.

## 6. Non-functional requirements

-   Smooth interaction on supported devices.
-   Reliable autosave and recovery after app termination.
-   Responsive phone/tablet layouts.
-   Accessible touch targets and readable text.
-   Correct Arabic shaping and RTL mirroring.
-   Clear loading, empty, offline, and error states.
-   Secure purchase verification.
-   Minimal permissions and data collection.
-   Maintainable code and automated tests for critical logic.

## 7. Out of scope for MVP

-   Child registration or profiles.
-   Social sharing/community features inside the app.
-   Chat, comments, public galleries, or leaderboards.
-   Advertising.
-   Complex AI generation inside the app.
-   User-uploaded illustrations.
-   Multi-device cloud sync of child artwork unless later approved.
-   Active subscription sales before the content library supports the
    offer.

## 8. Acceptance criteria for MVP

A release candidate is not ready until: - A user can open and color a
sample illustration on both platforms. - Tap-to-fill selects the correct
region after zooming and panning. - Undo/redo and reset work
predictably. - Artwork survives app restart. - Offline downloaded
artwork remains usable. - Blank and colored PDFs preserve quality and
proportions. - Native print flow works on supported devices. - Arabic
layouts are genuinely RTL and visually reviewed. - Purchases are
verified securely and restore works. - Parent-only actions are
protected. - Privacy disclosures and store declarations have been
reviewed.
