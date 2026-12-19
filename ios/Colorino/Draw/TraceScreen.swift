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
    @Environment(ParentGate.self) private var gate
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @LayoutMetrics private var metrics

    @State private var session: TraceSession?
    @State private var live: [Point] = []
    @State private var tracing = false
    @State private var linesDone = 0
    @State private var celebrating = false
    /// When the show-me-how animation of the current line started.
    @State private var demoStart: Date?
    @State private var printing = false

    private var title: String {
        draw.tracePages.first { $0.id == pageID }?.title.text(for: lang.code) ?? ""
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenTopBar(title: title, titleBelow: true, onBack: { dismiss() }) {
                Button {
                    gate.request { printing = true }
                } label: {
                    Image(systemName: "printer.fill")
                }
                .buttonStyle(StickerButtonStyle(pastel: .sky))
                .accessibilityLabel(lang.text("Print or share"))
                .accessibilityIdentifier("trace.print")
                Button {
                    openForColoring()
                } label: {
                    HStack(spacing: Brand.Spacing.xs) {
                        Text(lang.text("Color now"))
                            .lineLimit(1)
                        Image(systemName: "forward.end.fill")
                            .flipsForRightToLeftLayoutDirection(true)
                    }
                    .brandFont(.label)
                    .foregroundStyle(Brand.plum)
                    .padding(.horizontal, Brand.Spacing.m)
                    .frame(minHeight: metrics.childTool)
                    .background(StickerBackground(fill: Brand.Pastel.mint.surface, edge: Brand.Pastel.mint.edge, radius: Brand.Radius.small))
                }
                .buttonStyle(PressableCardStyle())
                .accessibilityHint(lang.text("Color the picture now"))
                .accessibilityIdentifier("trace.skip")
            }
            if let session {
                hint(session.page.level)
                canvas(session)
                progress(session)
                bottomBar(session)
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
            if session == nil, let page = draw.tracePage(pageID) {
                session = TraceSession(page: page)
                startDemo()
            }
        }
        .task(id: demoStart) {
            // The demo clears itself once it has played.
            guard let start = demoStart, let line = session?.currentLine else { return }
            let total = TraceDemo.duration(line) + TraceDemo.fade
            try? await Task.sleep(for: .seconds(max(0, total - Date().timeIntervalSince(start))))
            if !Task.isCancelled, demoStart == start { demoStart = nil }
        }
        .sheet(isPresented: $printing) {
            PrintSheetLoader(pageID: pageID, tracePage: session?.page)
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
                if let start = demoStart, let line = session.currentLine {
                    TimelineView(.animation) { context in
                        TraceDemo(line: line, elapsed: context.date.timeIntervalSince(start))
                    }
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }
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

    /// Show me how and Undo, big and near the child's thumb.
    private func bottomBar(_ session: TraceSession) -> some View {
        HStack(spacing: Brand.Spacing.m) {
            Button {
                startDemo(force: true)
            } label: {
                Label(lang.text("Show me how"), systemImage: "hand.point.up.left.fill")
                    .brandFont(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .buttonStyle(PrimaryButtonStyle(fill: Brand.Pastel.butter.surface, edge: Brand.Pastel.butter.edge, foreground: Brand.plum))
            .disabled(session.isFinished)
            .accessibilityIdentifier("trace.showMe")
            Button {
                undo()
            } label: {
                Image(systemName: "arrow.uturn.backward")
            }
            .buttonStyle(StickerButtonStyle(pastel: .peach))
            .disabled(session.ink[safe: session.current]?.isEmpty ?? true)
            .accessibilityLabel(lang.text("Undo"))
            .accessibilityIdentifier("trace.undo")
        }
        .padding(.horizontal, metrics.layout == .regular ? Brand.Spacing.xl : Brand.Spacing.m)
        .padding(.bottom, Brand.Spacing.s)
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

    /// Plays the show-me-how animation for the current line: a finger moves
    /// from the green start along the line, leaving a trail, then fades.
    /// Automatic plays are skipped under Reduce Motion; the button always plays.
    private func startDemo(force: Bool = false) {
        guard session?.isFinished == false, force || !reduceMotion else { return }
        demoStart = Date()
    }

    private func began(_ p: Point) {
        guard let session, !session.isFinished, !celebrating else { return }
        // The child takes over: the demo clears at once.
        demoStart = nil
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
            // Show where the next line starts.
            startDemo()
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

/// The show-me-how animation (spec/trace-pages-v1.md §5): a finger travels
/// the line from its start at a steady pace, leaving a soft trail, then the
/// whole thing fades away.
struct TraceDemo: View {
    let line: GuideLine
    let elapsed: TimeInterval

    /// Page units per second, kept between 1.2 s and 3 s per line.
    static func duration(_ line: GuideLine) -> TimeInterval {
        min(3, max(1.2, line.length / 600))
    }

    static let fade: TimeInterval = 0.6

    var body: some View {
        Canvas { context, size in
            let fit = PageFit(size: size)
            let travel = Self.duration(line)
            let progress = min(1, max(0, elapsed / travel))
            let fading = max(0, elapsed - travel) / Self.fade
            context.opacity = max(0, 1 - fading)
            // The trail: the line up to the finger.
            let end = line.length * progress
            var points: [Point] = []
            var s = 0.0
            while s < end {
                points.append(line.point(at: s))
                s += 8
            }
            points.append(line.point(at: end))
            let style = StrokeStyle(lineWidth: CGFloat(TraceRules.inkWidth) * fit.scale, lineCap: .round, lineJoin: .round)
            context.stroke(fit.path(points), with: .color(Brand.teal.opacity(0.55)), style: style)
            // The finger: a ring where the child's fingertip goes, and a hand beside it.
            let tip = fit.view(line.point(at: end))
            let r = 30 * fit.scale
            context.fill(Path(ellipseIn: CGRect(x: tip.x - r, y: tip.y - r, width: 2 * r, height: 2 * r)), with: .color(Brand.teal.opacity(0.35)))
            context.stroke(Path(ellipseIn: CGRect(x: tip.x - r, y: tip.y - r, width: 2 * r, height: 2 * r)), with: .color(.white), lineWidth: 3)
            let hand = context.resolve(Image(systemName: "hand.point.up.left.fill"))
            let side = max(28, 90 * fit.scale)
            var shaded = hand
            shaded.shading = .color(Brand.plum)
            context.draw(shaded, in: CGRect(x: tip.x - side * 0.1, y: tip.y - side * 0.05, width: side, height: side))
        }
        .accessibilityHidden(true)
    }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
