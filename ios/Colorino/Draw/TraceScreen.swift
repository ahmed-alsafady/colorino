import ColoringCore
import DrawTrace
import SwiftUI

/// A trace-the-dots page (spec/trace-pages-v1.md §4–§5): the child follows
/// the dots from the green start, one line at a time. When every line is
/// traced, Rino celebrates and the page opens for coloring. Skip opens it
/// straight away.
struct TraceScreen: View {
    let pageID: String
    @Environment(DrawLibrary.self) private var draw
    @Environment(AppNavigator.self) private var navigator
    @Environment(LanguageService.self) private var lang
    @Environment(SoundPlayer.self) private var sound
    @Environment(SettingsStore.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @LayoutMetrics private var metrics

    @State private var session: TraceSession?
    @State private var live: [Point] = []
    @State private var tracing = false
    @State private var linesDone = 0
    @State private var celebrating = false

    private var title: String {
        draw.tracePages.first { $0.id == pageID }?.title.text(for: lang.code) ?? ""
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenTopBar(title: title, onBack: { dismiss() }) {
                Button {
                    undo()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                }
                .buttonStyle(StickerButtonStyle(pastel: .peach))
                .disabled(session?.ink[safe: session?.current ?? 0]?.isEmpty ?? true)
                .accessibilityLabel(lang.text("Undo"))
                .accessibilityIdentifier("trace.undo")
                Button {
                    openForColoring()
                } label: {
                    Image(systemName: "forward.end.fill")
                }
                .buttonStyle(StickerButtonStyle(pastel: .mint))
                .accessibilityLabel(lang.text("Skip"))
                .accessibilityHint(lang.text("Color the picture now"))
                .accessibilityIdentifier("trace.skip")
            }
            if let session {
                progress(session)
                canvas(session)
                hint(session.page.level)
            } else {
                ContentUnavailableView(lang.text("Can't open this picture"), systemImage: "exclamationmark.triangle")
            }
        }
        .background(Brand.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .overlay {
            if celebrating {
                CelebrationOverlay(text: lang.text("You traced it!")) { openForColoring() }
            }
        }
        .sensoryFeedback(trigger: linesDone) { _, now in settings.haptics && now > 0 ? .success : nil }
        .onAppear {
            if session == nil, let page = draw.tracePage(pageID) { session = TraceSession(page: page) }
        }
    }

    // MARK: Parts

    /// One pip per line; done lines are filled.
    private func progress(_ session: TraceSession) -> some View {
        HStack(spacing: Brand.Spacing.s) {
            ForEach(0 ..< session.page.lines.count, id: \.self) { i in
                Circle()
                    .fill(i < session.current ? Brand.teal : Brand.neutralEdge)
                    .frame(width: 14, height: 14)
                    .overlay {
                        if i == session.current {
                            Circle().strokeBorder(Brand.teal, lineWidth: 3)
                        }
                    }
            }
        }
        .padding(.top, Brand.Spacing.s)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(format: lang.text("%@ of %@ lines traced"),
                                   session.current.formatted(.number.locale(lang.locale)),
                                   session.page.lines.count.formatted(.number.locale(lang.locale))))
        .accessibilityIdentifier("trace.progress")
    }

    private func canvas(_ session: TraceSession) -> some View {
        GeometryReader { geo in
            let fit = PageFit(size: geo.size)
            ZStack(alignment: .topLeading) {
                Path(roundedRect: fit.pageRect, cornerRadius: Brand.Radius.tile)
                    .fill(Color.white)
                TraceGuideLayer(page: session.page, current: session.current, ink: session.allInk, liveInk: live)
                TouchSurface(handlers: .init(
                    began: { location, _ in began(fit.page(location)) },
                    moved: { locations in moved(locations.map { fit.page($0) }) },
                    ended: { location, _ in ended(fit.page(location)) },
                    cancelled: { live = []; tracing = false },
                    twoFingerBegan: { _, _ in live = []; tracing = false },
                    twoFingerChanged: { _, _ in },
                    twoFingerEnded: {}
                ))
                .accessibilityHidden(true)
            }
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(lang.text("Tracing page"))
            .accessibilityHint(lang.text("Follow the dots with one finger"))
            .accessibilityIdentifier("trace.canvas")
        }
        .padding(.horizontal, metrics.layout == .regular ? Brand.Spacing.xl : Brand.Spacing.m)
        .padding(.vertical, Brand.Spacing.s)
    }

    private func hint(_ level: TraceLevel) -> some View {
        HStack(spacing: Brand.Spacing.s) {
            Image("Rino")
                .resizable()
                .scaledToFit()
                .frame(width: 44, height: 44)
                .accessibilityHidden(true)
            Text(lang.text(level == .dots ? "Start at the green dot. Wobbly is fine!" : "Join the dots: 1, 2, 3… Wobbly is fine!"))
                .brandFont(.label)
                .foregroundStyle(Brand.plum)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, metrics.screenPadding)
        .padding(.bottom, Brand.Spacing.m)
    }

    // MARK: Input

    private func began(_ p: Point) {
        guard let session, !session.isFinished, !celebrating else { return }
        tracing = true
        live = [p]
    }

    private func moved(_ points: [Point]) {
        guard tracing else { return }
        for p in points {
            guard let last = live.last else { live.append(p); continue }
            let dx = p.x - last.x, dy = p.y - last.y
            if dx * dx + dy * dy >= 4 { live.append(p) }
        }
    }

    private func ended(_ p: Point) {
        guard tracing, var session else { return }
        moved([p])
        tracing = false
        let stroke = live
        live = []
        let lineDone = session.add(stroke)
        self.session = session
        guard lineDone else { return }
        linesDone += 1
        if session.isFinished {
            sound.play(.chime)
            withAnimation { celebrating = true }
        } else {
            sound.play(.twinkle)
        }
    }

    private func undo() {
        guard var session, session.undo() else { return }
        self.session = session
        sound.play(.swoosh)
    }

    private func openForColoring() {
        celebrating = false
        navigator.replaceTop(with: .page(pageID))
    }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
