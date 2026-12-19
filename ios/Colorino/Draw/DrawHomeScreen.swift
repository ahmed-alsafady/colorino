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

    /// The trace shelf showing in the tabs under "Trace and color".
    @State private var shelf: TraceTab = .dots

    /// The four kinds of trace pages, one tab each.
    enum TraceTab: String, CaseIterable, Identifiable {
        case dots, numbers, abc, arabic
        var id: String { rawValue }

        var title: String {
            switch self {
            case .dots: "Dots"
            case .numbers: "1-2-3"
            case .abc: "ABC"
            case .arabic: "أ ب ت"
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Brand.Spacing.xl) {
                TabTitle(text: lang.text("Draw"))
                drawRow
                traceArea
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

    /// Height of the big "Draw your own" card and the drawings beside it.
    private var drawRowHeight: CGFloat { metrics.layout == .regular ? 220 : 160 }

    // MARK: Draw your own + my drawings

    private var drawRow: some View {
        HStack(alignment: .top, spacing: Brand.Spacing.m) {
            Button {
                guard let id = draw.newDrawing() else { return }
                sound.play(.tick)
                navigator.open(.drawing(id))
            } label: {
                VStack(spacing: Brand.Spacing.s) {
                    Image(systemName: "plus")
                        .font(.system(size: 30, weight: .heavy, design: .rounded))
                        .foregroundStyle(Brand.grape)
                        .frame(width: 60, height: 60)
                        .background(Circle().fill(.white))
                    Text(lang.text("Draw your own"))
                        .brandFont(.headline)
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
                .padding(Brand.Spacing.s)
                .frame(maxWidth: .infinity)
                .frame(height: drawRowHeight)
                .background(StickerBackground(fill: Brand.grape, edge: Brand.grapeEdge, radius: Brand.Radius.tile))
            }
            .buttonStyle(PressableCardStyle())
            .accessibilityElement(children: .combine)
            .accessibilityLabel(lang.text("Draw your own"))
            .accessibilityHint(lang.text("Draw your own picture, then color it"))
            .accessibilityIdentifier("draw.blank")

            VStack(alignment: .leading, spacing: Brand.Spacing.s) {
                HStack {
                    Text(lang.text("My drawings"))
                        .brandFont(.label)
                        .foregroundStyle(Brand.plum)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("draw.section.drawings")
                    Spacer(minLength: 0)
                    deleteControl
                }
                if draw.drawings.isEmpty {
                    Text(lang.text("Your drawings will be here."))
                        .brandFont(.label)
                        .foregroundStyle(Brand.plumSoft)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .multilineTextAlignment(.center)
                        .background(RoundedRectangle(cornerRadius: Brand.Radius.small).fill(Brand.lavenderMist))
                } else {
                    drawingsGrid
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: drawRowHeight)
        }
    }

    /// Removing a drawing is for grown-ups: behind the gate.
    @ViewBuilder
    private var deleteControl: some View {
        if !draw.drawings.isEmpty {
            if editing {
                Button(lang.text("Done")) { editing = false }
                    .brandFont(.label)
                    .buttonStyle(.borderedProminent)
                    .tint(Brand.grape)
                    .accessibilityIdentifier("draw.doneDeleting")
            } else {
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

    /// The child's drawings in two rows that scroll sideways.
    private var drawingsGrid: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHGrid(rows: [GridItem(.flexible(), spacing: Brand.Spacing.s), GridItem(.flexible(), spacing: Brand.Spacing.s)], spacing: Brand.Spacing.s) {
                ForEach(Array(draw.drawings.enumerated()), id: \.element.pageID) { index, record in
                    Button {
                        if editing {
                            confirmingDelete = record.pageID
                        } else {
                            navigator.open(record.pageVersion > 0 ? .page(record.pageID) : .drawing(record.pageID))
                        }
                    } label: {
                        DrawingThumbnail(record: record)
                            .aspectRatio(3 / 4, contentMode: .fit)
                            .overlay(alignment: .topTrailing) {
                                if editing {
                                    Image(systemName: "minus")
                                        .font(.system(size: 14, weight: .heavy))
                                        .foregroundStyle(.white)
                                        .frame(width: 28, height: 28)
                                        .background(Circle().fill(Brand.berry))
                                        .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                                        .accessibilityHidden(true)
                                }
                            }
                    }
                    .buttonStyle(PressableCardStyle())
                    .popIn(index + 1)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(lang.text(editing ? "Delete this drawing?" : "My drawing"))
                    .accessibilityIdentifier("draw.drawing.\(index)")
                }
            }
            .padding(.bottom, Brand.Depth.edge)
        }
    }

    // MARK: Trace and color

    private var traceArea: some View {
        VStack(alignment: .leading, spacing: Brand.Spacing.m) {
            Text(lang.text("Trace and color"))
                .brandFont(.title)
                .foregroundStyle(Brand.plum)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: Brand.Spacing.s) {
                ForEach(TraceTab.allCases) { tab in
                    let on = shelf == tab
                    Button {
                        guard shelf != tab else { return }
                        sound.play(.tick)
                        withAnimation(.snappy) { shelf = tab }
                    } label: {
                        Text(tab == .dots || tab == .numbers ? lang.text(tab.title) : tab.title)
                            .brandFont(.label)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .foregroundStyle(on ? .white : Brand.plum)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(Capsule().fill(on ? Brand.teal : .white))
                            .overlay(Capsule().strokeBorder(on ? .clear : Brand.neutralEdge, lineWidth: 2))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? [.isSelected, .isHeader] : .isHeader)
                    .accessibilityIdentifier("draw.section.\(tab.rawValue)")
                }
            }
            traceGrid(shelf)
        }
    }

    private func entries(_ tab: TraceTab) -> [DrawLibrary.TraceEntry] {
        switch tab {
        case .dots: draw.tracePages.filter { $0.level == .dots && $0.shelf == .pictures }
        case .numbers: draw.tracePages.filter { $0.level == .numbers && $0.shelf == .pictures }
        case .abc: draw.tracePages.filter { $0.shelf == .abc }
        case .arabic: draw.tracePages.filter { $0.shelf == .arabic }
        }
    }

    private func traceGrid(_ tab: TraceTab) -> some View {
        let columns = metrics.layout == .regular
            ? [GridItem(.adaptive(minimum: 130), spacing: Brand.Spacing.m)]
            : Array(repeating: GridItem(.flexible(), spacing: Brand.Spacing.m), count: 3)
        return LazyVGrid(columns: columns, spacing: Brand.Spacing.m) {
            ForEach(Array(entries(tab).enumerated()), id: \.element.id) { index, entry in
                NavigationLink(value: Route.trace(entry.id)) {
                    VStack(spacing: Brand.Spacing.xs) {
                        if let page = draw.tracePage(entry.id) {
                            TraceGuideLayer(page: page)
                                .aspectRatio(3 / 4, contentMode: .fit)
                        }
                        if tab == .dots || tab == .numbers {
                            caption(entry.title.text(for: lang.code))
                        }
                    }
                    .padding(Brand.Spacing.s)
                    .frame(maxWidth: .infinity)
                    .background(StickerBackground(fill: .white, edge: Brand.neutralEdge, radius: Brand.Radius.small))
                }
                .buttonStyle(PressableCardStyle())
                .popIn(index % 9)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(entry.title.text(for: lang.code))
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("draw.trace.\(entry.id)")
            }
        }
        .id(tab)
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
