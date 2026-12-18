import DrawTrace
import SwiftUI

/// The Draw tab (ADR 017): a blank page to draw on, the child's drawings,
/// and the trace-the-dots pages in two levels.
struct DrawHomeScreen: View {
    @Environment(LanguageService.self) private var lang
    @Environment(DrawLibrary.self) private var draw
    @Environment(AppNavigator.self) private var navigator
    @Environment(SoundPlayer.self) private var sound
    @Environment(ParentGate.self) private var gate
    @Environment(PageLibrary.self) private var library
    @LayoutMetrics private var metrics
    /// A grown-up opened the gate to remove drawings.
    @State private var editing = false
    @State private var confirmingDelete: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Brand.Spacing.xl) {
                TabTitle(text: lang.text("Draw"))
                drawingsShelf
                traceShelf(.dots, title: "Trace the dots", symbol: "circle.dotted")
                letterShelf(.abc, title: "ABC", symbol: "textformat.abc")
                letterShelf(.arabic, title: "أ ب ت", symbol: "character.textbox")
                traceShelf(.numbers, title: "Join 1-2-3", symbol: "number.circle.fill")
            }
            .padding(.horizontal, metrics.screenPadding)
            .padding(.bottom, Brand.Spacing.xxl)
        }
        .background(Brand.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { draw.reload() }
        .onDisappear { editing = false }
        // An alert, not a dialog: on iPad a dialog becomes a popover (ADR 015).
        .alert(lang.text("Delete this drawing?"), isPresented: Binding(get: { confirmingDelete != nil }, set: { if !$0 { confirmingDelete = nil } })) {
            Button(lang.text("Delete"), role: .destructive) {
                guard let id = confirmingDelete else { return }
                confirmingDelete = nil
                Task {
                    await draw.deleteDrawing(id, artworks: library.store)
                    library.forget(id)
                    if draw.drawings.isEmpty { editing = false }
                }
            }
            Button(lang.text("Keep it"), role: .cancel) { confirmingDelete = nil }
        } message: {
            Text(lang.text("The drawing and its coloring will be gone for good."))
        }
    }

    private var cardSize: CGSize { metrics.shelfThumbnail }

    private func header(_ title: String, symbol: String, id: String) -> some View {
        Label(lang.text(title), systemImage: symbol)
            .brandFont(.headline)
            .foregroundStyle(Brand.plum)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier(id)
    }

    // MARK: My drawings

    private var drawingsShelf: some View {
        VStack(alignment: .leading, spacing: Brand.Spacing.m) {
            HStack {
                header("My drawings", symbol: "pencil.and.scribble", id: "draw.section.drawings")
                Spacer()
                if !draw.drawings.isEmpty {
                    if editing {
                        Button(lang.text("Done")) { editing = false }
                            .brandFont(.label)
                            .buttonStyle(.borderedProminent)
                            .tint(Brand.grape)
                            .accessibilityIdentifier("draw.doneDeleting")
                    } else {
                        // Removing a drawing is for grown-ups: behind the gate.
                        Button {
                            gate.request { editing = true }
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(StickerButtonStyle(pastel: .peach, size: metrics.parentBadge))
                        .accessibilityLabel(lang.text("Delete drawings"))
                        .accessibilityHint(lang.text("For grown-ups"))
                        .accessibilityIdentifier("draw.deleteDrawings")
                    }
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: Brand.Spacing.l) {
                    Button {
                        guard let id = draw.newDrawing() else { return }
                        sound.play(.tick)
                        navigator.open(.drawing(id))
                    } label: {
                        VStack(spacing: Brand.Spacing.s) {
                            ZStack {
                                StickerBackground(fill: .white, edge: Brand.Pastel.lavender.edge, radius: Brand.Radius.small)
                                VStack(spacing: Brand.Spacing.s) {
                                    Image(systemName: "plus")
                                        .font(.system(size: 34, weight: .heavy, design: .rounded))
                                        .foregroundStyle(Brand.grape)
                                        .frame(width: 64, height: 64)
                                        .background(Circle().fill(Brand.lavenderMist))
                                }
                            }
                            .frame(width: cardSize.width, height: cardSize.height)
                            caption(lang.text("Blank page"))
                                .frame(width: cardSize.width)
                        }
                    }
                    .buttonStyle(PressableCardStyle())
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(lang.text("Blank page"))
                    .accessibilityHint(lang.text("Draw your own picture, then color it"))
                    .accessibilityIdentifier("draw.blank")

                    ForEach(Array(draw.drawings.enumerated()), id: \.element.pageID) { index, record in
                        Button {
                            if editing {
                                confirmingDelete = record.pageID
                            } else {
                                navigator.open(record.pageVersion > 0 ? .page(record.pageID) : .drawing(record.pageID))
                            }
                        } label: {
                            VStack(spacing: Brand.Spacing.s) {
                                DrawingThumbnail(record: record)
                                    .frame(width: cardSize.width, height: cardSize.height)
                                    .overlay(alignment: .topTrailing) {
                                        if editing {
                                            Image(systemName: "minus")
                                                .font(.system(size: 18, weight: .heavy))
                                                .foregroundStyle(.white)
                                                .frame(width: 36, height: 36)
                                                .background(Circle().fill(Brand.berry))
                                                .overlay(Circle().strokeBorder(.white, lineWidth: 3))
                                                .offset(x: 10, y: -10)
                                                .accessibilityHidden(true)
                                        }
                                    }
                                caption(lang.text("My drawing"))
                                    .frame(width: cardSize.width)
                            }
                        }
                        .buttonStyle(PressableCardStyle())
                        .popIn(index + 1)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(lang.text(editing ? "Delete this drawing?" : "My drawing"))
                        .accessibilityIdentifier("draw.drawing.\(index)")
                    }
                }
                .padding(.vertical, Brand.Spacing.s)
                .padding(.top, editing ? 10 : 0)
                .padding(.bottom, Brand.Depth.edge)
                .padding(.horizontal, 12)
            }
        }
    }

    // MARK: Letters

    /// A row of letter pages: A to Z, or the Arabic letters (which run right
    /// to left in Arabic, like the rest of the screen).
    private func letterShelf(_ shelf: TraceShelf, title: String, symbol: String) -> some View {
        let entries = draw.tracePages.filter { $0.shelf == shelf }
        return VStack(alignment: .leading, spacing: Brand.Spacing.m) {
            header(title, symbol: symbol, id: "draw.section.\(shelf.rawValue)")
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: Brand.Spacing.m) {
                    ForEach(entries) { entry in
                        NavigationLink(value: Route.trace(entry.id)) {
                            ZStack {
                                StickerBackground(fill: .white, edge: Brand.neutralEdge, radius: Brand.Radius.small)
                                if let page = draw.tracePage(entry.id) {
                                    TraceGuideLayer(page: page)
                                        .padding(6)
                                }
                            }
                            .frame(width: cardSize.width * 0.8, height: cardSize.height * 0.8)
                        }
                        .buttonStyle(PressableCardStyle())
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(entry.title.text(for: lang.code))
                        .accessibilityAddTraits(.isButton)
                        .accessibilityIdentifier("draw.trace.\(entry.id)")
                    }
                }
                .padding(.vertical, Brand.Spacing.s)
                .padding(.bottom, Brand.Depth.edge)
                .padding(.horizontal, 2)
            }
        }
    }

    // MARK: Trace pages

    private func traceShelf(_ level: TraceLevel, title: String, symbol: String) -> some View {
        let entries = draw.tracePages.filter { $0.level == level && $0.shelf == .pictures }
        return VStack(alignment: .leading, spacing: Brand.Spacing.m) {
            header(title, symbol: symbol, id: "draw.section.\(level.rawValue)")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: cardSize.width, maximum: cardSize.width * 1.4), spacing: Brand.Spacing.l)],
                      alignment: .leading, spacing: Brand.Spacing.l) {
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                    NavigationLink(value: Route.trace(entry.id)) {
                        VStack(spacing: Brand.Spacing.s) {
                            ZStack {
                                StickerBackground(fill: .white, edge: Brand.neutralEdge, radius: Brand.Radius.small)
                                if let page = draw.tracePage(entry.id) {
                                    TraceGuideLayer(page: page)
                                        .padding(6)
                                }
                            }
                            .aspectRatio(3 / 4, contentMode: .fit)
                            caption(entry.title.text(for: lang.code))
                        }
                    }
                    .buttonStyle(PressableCardStyle())
                    .popIn(index)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("draw.trace.\(entry.id)")
                }
            }
        }
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .brandFont(.label)
            .foregroundStyle(Brand.plum)
            .lineLimit(2)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
    }
}
