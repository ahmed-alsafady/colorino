import DrawTrace
import SwiftUI

/// The Draw tab (ADR 017): a blank page to draw on, the child's drawings,
/// and the trace-the-dots pages in two levels.
struct DrawHomeScreen: View {
    @Environment(LanguageService.self) private var lang
    @Environment(DrawLibrary.self) private var draw
    @Environment(AppNavigator.self) private var navigator
    @Environment(SoundPlayer.self) private var sound
    @LayoutMetrics private var metrics

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Brand.Spacing.xl) {
                TabTitle(text: lang.text("Draw"))
                drawingsShelf
                traceShelf(.dots, title: "Trace the dots", symbol: "circle.dotted")
                traceShelf(.numbers, title: "Join 1-2-3", symbol: "number.circle.fill")
            }
            .padding(.horizontal, metrics.screenPadding)
            .padding(.bottom, Brand.Spacing.xxl)
        }
        .background(Brand.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { draw.reload() }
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
            header("My drawings", symbol: "pencil.and.scribble", id: "draw.section.drawings")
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
                            navigator.open(record.pageVersion > 0 ? .page(record.pageID) : .drawing(record.pageID))
                        } label: {
                            VStack(spacing: Brand.Spacing.s) {
                                DrawingThumbnail(record: record)
                                    .frame(width: cardSize.width, height: cardSize.height)
                                caption(lang.text("My drawing"))
                                    .frame(width: cardSize.width)
                            }
                        }
                        .buttonStyle(PressableCardStyle())
                        .popIn(index + 1)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(lang.text("My drawing"))
                        .accessibilityIdentifier("draw.drawing.\(index)")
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
        let entries = draw.tracePages.filter { $0.level == level }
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
