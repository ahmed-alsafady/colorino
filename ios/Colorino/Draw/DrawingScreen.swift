import ColoringCore
import DrawTrace
import SwiftUI

/// The blank page (ADR 017, spec/drawn-pages-v1.md): the child draws with
/// a thin or thick pen, rubs lines out, and taps Color it! to turn the
/// closed shapes into a page they can color.
struct DrawingScreen: View {
    let pageID: String
    @Environment(DrawLibrary.self) private var draw
    @Environment(PageLibrary.self) private var library
    @Environment(AppNavigator.self) private var navigator
    @Environment(LanguageService.self) private var lang
    @Environment(SoundPlayer.self) private var sound
    @Environment(\.dismiss) private var dismiss
    @LayoutMetrics private var metrics

    @State private var record: DrawingRecord?
    @State private var tool: Tool = .thin
    @State private var live: PenLine?
    @State private var undoStack: [[PenLine]] = []
    @State private var redoStack: [[PenLine]] = []
    @State private var erasing = false
    @State private var building = false
    @State private var notice: String?

    enum Tool: Equatable {
        case thin, thick, eraser

        var width: Double { self == .thick ? DrawingRecord.thickWidth : DrawingRecord.thinWidth }
    }

    /// Points closer than this to the last one are not kept (page units).
    static let minStep = 2.0
    /// The eraser reaches this far past a line's edge (page units).
    static let eraserReach = 12.0

    var body: some View {
        VStack(spacing: 0) {
            ScreenTopBar(title: lang.text("My drawing"), onBack: { dismiss() }) {
                Button {
                    undo()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                }
                .buttonStyle(StickerButtonStyle(pastel: .peach))
                .disabled(undoStack.isEmpty || building)
                .accessibilityLabel(lang.text("Undo"))
                .accessibilityIdentifier("drawing.undo")
                Button {
                    redo()
                } label: {
                    Image(systemName: "arrow.uturn.forward")
                }
                .buttonStyle(StickerButtonStyle(pastel: .peach))
                .disabled(redoStack.isEmpty || building)
                .accessibilityLabel(lang.text("Redo"))
                .accessibilityIdentifier("drawing.redo")
            }
            canvas
            tools
        }
        .background(Brand.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .overlay {
            if building {
                VStack(spacing: Brand.Spacing.m) {
                    ProgressView()
                        .controlSize(.large)
                        .tint(Brand.grape)
                    Text(lang.text("Finding your shapes…"))
                        .brandFont(.headline)
                        .foregroundStyle(Brand.plum)
                }
                .padding(Brand.Spacing.xl)
                .background(StickerBackground(fill: .white, edge: Brand.neutralEdge, radius: Brand.Radius.card))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("drawing.building")
            }
        }
        .onAppear {
            if record == nil { record = draw.record(pageID) ?? DrawingRecord(pageID: pageID) }
        }
        .onDisappear {
            // A blank page the child left without drawing is not kept.
            if let record, record.lines.isEmpty, record.pageVersion == 0 {
                draw.delete(record.pageID)
            }
        }
    }

    // MARK: Page

    private var canvas: some View {
        GeometryReader { geo in
            let size = geo.size
            let fit = PageFit(size: size)
            ZStack(alignment: .topLeading) {
                Path(roundedRect: fit.pageRect, cornerRadius: Brand.Radius.tile)
                    .fill(Color.white)
                PenLinesLayer(lines: record?.lines ?? [], live: live)
                TouchSurface(handlers: .init(
                    began: { location, _ in began(fit.page(location)) },
                    moved: { locations in moved(locations.map { fit.page($0) }) },
                    ended: { location, _ in ended(fit.page(location)) },
                    cancelled: { cancelled() },
                    twoFingerBegan: { _, _ in cancelled() },
                    twoFingerChanged: { _, _ in },
                    twoFingerEnded: {},
                    pencilSwitchTool: { switchTool() }
                ))
                .accessibilityHidden(true)
            }
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(lang.text("Drawing page"))
            .accessibilityHint(lang.text("Draw with one finger"))
            .accessibilityIdentifier("drawing.canvas")
        }
        .padding(.horizontal, metrics.layout == .regular ? Brand.Spacing.xl : Brand.Spacing.m)
        .padding(.vertical, Brand.Spacing.s)
    }

    private var tools: some View {
        HStack(spacing: Brand.Spacing.m) {
            toolButton(.thin, symbol: "pencil", label: "Thin pen", id: "drawing.pen.thin")
            toolButton(.thick, symbol: "paintbrush.pointed.fill", label: "Thick pen", id: "drawing.pen.thick")
            toolButton(.eraser, symbol: "eraser.fill", label: "Eraser", id: "drawing.eraser")
            Spacer(minLength: Brand.Spacing.s)
            Button {
                colorIt()
            } label: {
                Label(lang.text("Color it!"), systemImage: "paintpalette.fill")
                    .brandFont(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .buttonStyle(PrimaryButtonStyle())
            .frame(maxWidth: 220)
            .disabled((record?.lines.isEmpty ?? true) || building)
            .opacity((record?.lines.isEmpty ?? true) ? 0.5 : 1)
            .accessibilityIdentifier("drawing.colorIt")
        }
        .overlay(alignment: .top) {
            if let notice {
                Text(notice)
                    .brandFont(.label)
                    .foregroundStyle(Brand.plum)
                    .padding(.horizontal, Brand.Spacing.l)
                    .padding(.vertical, Brand.Spacing.s)
                    .background(Capsule().fill(Brand.Pastel.butter.surface))
                    .offset(y: -52)
                    .transition(.opacity)
                    .accessibilityIdentifier("drawing.notice")
            }
        }
        .padding(.horizontal, metrics.screenPadding)
        .padding(.top, Brand.Spacing.s)
        .padding(.bottom, Brand.Spacing.m)
    }

    private func toolButton(_ value: Tool, symbol: String, label: String, id: String) -> some View {
        Button {
            tool = value
            sound.play(.tick)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: value == .thick ? 26 : 20, weight: .bold))
        }
        .buttonStyle(StickerButtonStyle(pastel: value == .eraser ? .sky : .lavender, selected: tool == value))
        .accessibilityLabel(lang.text(label))
        .accessibilityAddTraits(tool == value ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    private func switchTool() {
        tool = tool == .eraser ? .thin : .eraser
    }

    // MARK: Input

    private static func clamped(_ p: Point) -> Point {
        let box = DrawnRegions.viewBox
        return Point(x: min(max(p.x, 0), box.width), y: min(max(p.y, 0), box.height))
    }

    private func began(_ p: Point) {
        guard let record, !building else { return }
        let p = Self.clamped(p)
        if tool == .eraser {
            erasing = true
            pushUndo(record.lines)
            erase(at: p)
            return
        }
        guard record.lines.count < DrawingRecord.maxLines else {
            show(lang.text("The page is full. Color it!"))
            return
        }
        pushUndo(record.lines)
        live = PenLine(width: tool.width, points: [DrawingRecord.stored(p)])
    }

    private func moved(_ points: [Point]) {
        if erasing {
            for p in points { erase(at: Self.clamped(p)) }
            return
        }
        guard var line = live else { return }
        for p in points {
            let q = DrawingRecord.stored(Self.clamped(p))
            guard let last = line.points.last else { continue }
            let dx = q.x - last.x, dy = q.y - last.y
            guard dx * dx + dy * dy >= Self.minStep * Self.minStep else { continue }
            if line.points.count >= DrawingRecord.maxPoints {
                // A full line ends here and the next point starts a new one (spec §1).
                guard keep(line), let count = record?.lines.count, count < DrawingRecord.maxLines else {
                    live = nil
                    return
                }
                line = PenLine(width: line.width, points: [last])
            }
            line.points.append(q)
        }
        live = line
    }

    /// Adds a finished line to the drawing. False when the page is full.
    @discardableResult
    private func keep(_ line: PenLine) -> Bool {
        guard var record, record.lines.count < DrawingRecord.maxLines else { return false }
        record.lines.append(line)
        self.record = record
        return true
    }

    private func ended(_ p: Point) {
        if erasing {
            erase(at: Self.clamped(p))
            erasing = false
            if undoStack.last == record?.lines { undoStack.removeLast() } else { commit() }
            return
        }
        guard live != nil else { return }
        moved([p])
        if let finished = live { keep(finished) }
        live = nil
        commit()
    }

    private func cancelled() {
        if live != nil {
            // The line never happened: drop its undo step too.
            live = nil
            if undoStack.last == record?.lines { undoStack.removeLast() }
        }
        if erasing {
            erasing = false
            if undoStack.last == record?.lines { undoStack.removeLast() } else { commit() }
        }
    }

    /// Removes every line the eraser touches (spec/drawn-pages-v1.md §3).
    private func erase(at p: Point) {
        guard var record else { return }
        let before = record.lines.count
        record.lines.removeAll { line in Self.distance(from: p, to: line) <= line.width / 2 + Self.eraserReach }
        if record.lines.count != before {
            self.record = record
            sound.play(.swoosh)
        }
    }

    static func distance(from p: Point, to line: PenLine) -> Double {
        guard var a = line.points.first else { return .infinity }
        var best = ((p.x - a.x) * (p.x - a.x) + (p.y - a.y) * (p.y - a.y)).squareRoot()
        for b in line.points.dropFirst() {
            let dx = b.x - a.x, dy = b.y - a.y
            let len2 = dx * dx + dy * dy
            var t = len2 > 0 ? ((p.x - a.x) * dx + (p.y - a.y) * dy) / len2 : 0
            t = min(max(t, 0), 1)
            let cx = a.x + t * dx - p.x, cy = a.y + t * dy - p.y
            best = min(best, (cx * cx + cy * cy).squareRoot())
            a = b
        }
        return best
    }

    // MARK: History and saving

    private func pushUndo(_ lines: [PenLine]) {
        undoStack.append(lines)
        if undoStack.count > 100 { undoStack.removeFirst() }
        redoStack.removeAll()
    }

    private func undo() {
        guard var record, let previous = undoStack.popLast() else { return }
        redoStack.append(record.lines)
        record.lines = previous
        self.record = record
        sound.play(.swoosh)
        commit()
    }

    private func redo() {
        guard var record, let next = redoStack.popLast() else { return }
        undoStack.append(record.lines)
        record.lines = next
        self.record = record
        sound.play(.swoosh)
        commit()
    }

    private func commit() {
        guard let record else { return }
        draw.save(record)
    }

    private func show(_ text: String) {
        withAnimation { notice = text }
        Task {
            try? await Task.sleep(for: .seconds(2.5))
            withAnimation { notice = nil }
        }
    }

    // MARK: Color it!

    private func colorIt() {
        guard let current = record, !current.lines.isEmpty, !building else { return }
        building = true
        let saved = draw.record(pageID) ?? current
        var drawing = current
        drawing.pageVersion = saved.pageVersion
        drawing.builtLines = saved.builtLines
        Task {
            let result = await draw.colorIt(drawing, artworks: library.store)
            building = false
            switch result {
            case .success:
                record = draw.record(pageID)
                sound.play(.twinkle)
                navigator.replaceTop(with: .page(pageID))
            case .failure(.build(.noShapes)):
                show(lang.text("Close a shape so you can color it!"))
            case .failure:
                show(lang.text("Oops, try again"))
            }
        }
    }
}
