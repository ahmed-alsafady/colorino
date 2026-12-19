import BookMaker
import ColoringCore
import DrawTrace
import SwiftUI

/// Build a page (ADR 018): the child drags pictures onto the page, makes
/// them bigger or smaller, turns, flips, copies or removes them, then taps
/// Color it! to turn the page into one they can color.
struct PageBuilderScreen: View {
    let pageID: String
    @Environment(BookLibrary.self) private var books
    @Environment(PageLibrary.self) private var library
    @Environment(AppNavigator.self) private var navigator
    @Environment(LanguageService.self) private var lang
    @Environment(SoundPlayer.self) private var sound
    @Environment(\.dismiss) private var dismiss
    @LayoutMetrics private var metrics

    @State private var pieces: [Placement] = []
    @State private var loaded = false
    @State private var selected: Int?
    @State private var undoStack: [[Placement]] = []
    @State private var category = 0
    @State private var drag: DragState?
    @State private var overBin = false
    @State private var building = false
    @State private var notice: String?

    struct DragState {
        let index: Int
        let start: Placement
        let startPoint: Point
        var moved = false
    }

    private var pageNumber: Int {
        guard let page = books.page(pageID), let book = books.book(page.bookID) else { return 1 }
        return (book.pages.firstIndex(of: pageID) ?? 0) + 1
    }

    private var bookTitle: String {
        guard let page = books.page(pageID), let book = books.book(page.bookID) else { return "" }
        return books.title(of: book, language: lang.code)
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenTopBar(title: lang.text("Page") + " " + BookLibrary.number(pageNumber, language: lang.code), onBack: { dismiss() }) {
                Button {
                    undo()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                }
                .buttonStyle(StickerButtonStyle(pastel: .peach))
                .disabled(undoStack.isEmpty || building)
                .accessibilityLabel(lang.text("Undo"))
                .accessibilityIdentifier("builder.undo")
                Button {
                    colorIt()
                } label: {
                    Label(lang.text("Color it!"), systemImage: "paintpalette.fill")
                        .brandFont(.label)
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, Brand.Spacing.s)
                }
                .buttonStyle(PrimaryButtonStyle())
                .fixedSize()
                .disabled(pieces.isEmpty || building)
                .opacity(pieces.isEmpty ? 0.5 : 1)
                .accessibilityIdentifier("builder.colorIt")
            }
            canvas
            toolRow
            tray
        }
        .background(Brand.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .overlay {
            if building {
                VStack(spacing: Brand.Spacing.m) {
                    ProgressView().controlSize(.large).tint(Brand.grape)
                    Text(lang.text("Getting your page ready…"))
                        .brandFont(.headline)
                        .foregroundStyle(Brand.plum)
                }
                .padding(Brand.Spacing.xl)
                .background(StickerBackground(fill: .white, edge: Brand.neutralEdge, radius: Brand.Radius.card))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("builder.building")
            }
        }
        .overlay(alignment: .bottom) {
            if let notice {
                Text(notice)
                    .brandFont(.label)
                    .foregroundStyle(Brand.plum)
                    .padding(.horizontal, Brand.Spacing.l)
                    .padding(.vertical, Brand.Spacing.s)
                    .background(Capsule().fill(Brand.Pastel.butter.surface))
                    .padding(.bottom, 220)
                    .transition(.opacity)
                    .accessibilityIdentifier("builder.notice")
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            pieces = books.page(pageID)?.pieces ?? []
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(bookTitle)
    }

    // MARK: Page

    private var canvas: some View {
        GeometryReader { geo in
            let fit = PageFit(size: geo.size)
            ZStack(alignment: .topLeading) {
                Path(roundedRect: fit.pageRect, cornerRadius: Brand.Radius.tile)
                    .fill(Color.white)
                PlacedPiecesLayer(placements: pieces, library: books.pieces, selected: selected, fading: overBin ? drag?.index : nil)
                if let drag, drag.moved {
                    bin(fit: fit)
                }
                if pieces.isEmpty {
                    Text(lang.text("Tap a picture below to add it."))
                        .brandFont(.headline)
                        .foregroundStyle(Brand.plumSoft)
                        .multilineTextAlignment(.center)
                        .padding(Brand.Spacing.xl)
                        .frame(width: fit.pageRect.width, height: fit.pageRect.height)
                        .offset(x: fit.pageRect.minX, y: fit.pageRect.minY)
                        .allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in dragChanged(value, fit: fit) }
                    .onEnded { value in dragEnded(value, fit: fit) }
            )
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(lang.text("Your page"))
            .accessibilityValue(pieces.compactMap { books.pieces.pieces[$0.piece]?.title.text(for: lang.code) }.joined(separator: ", "))
            .accessibilityHint(lang.text("Drag a picture to move it"))
            .accessibilityIdentifier("builder.canvas")
        }
        .padding(.horizontal, metrics.layout == .regular ? Brand.Spacing.xl : Brand.Spacing.m)
        .padding(.vertical, Brand.Spacing.s)
    }

    /// The bin a picture can be dropped on, at the bottom of the page.
    private func bin(fit: PageFit) -> some View {
        let rect = binRect(fit: fit)
        return HStack(spacing: Brand.Spacing.s) {
            Image(systemName: "trash.fill").font(.system(size: 24, weight: .bold))
            Text(lang.text("Drop here to remove")).brandFont(.label).lineLimit(1).minimumScaleFactor(0.7)
        }
        .foregroundStyle(overBin ? .white : Brand.berry)
        .frame(width: rect.width, height: rect.height)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(overBin ? Brand.berry : Brand.berry.opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Brand.berry, style: StrokeStyle(lineWidth: 3, dash: overBin ? [] : [8, 6]))
        )
        .scaleEffect(overBin ? 1.06 : 1)
        .offset(x: rect.minX, y: rect.minY)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func binRect(fit: PageFit) -> CGRect {
        let page = fit.pageRect
        let width = min(260, page.width * 0.6)
        return CGRect(x: page.midX - width / 2, y: page.maxY - 86, width: width, height: 70)
    }

    // MARK: Dragging

    /// The front-most picture whose box holds the point.
    private func hit(_ p: Point) -> Int? {
        for index in pieces.indices.reversed() {
            let pl = pieces[index]
            let half = Double(pl.size) / 2
            if abs(p.x - Double(pl.x)) <= half, abs(p.y - Double(pl.y)) <= half { return index }
        }
        return nil
    }

    private func dragChanged(_ value: DragGesture.Value, fit: PageFit) {
        guard !building else { return }
        let point = fit.page(value.location)
        if drag == nil {
            let start = fit.page(value.startLocation)
            guard let index = hit(start) else {
                selected = nil
                return
            }
            // The picture being moved comes to the front.
            pushUndo()
            var moved = pieces
            let piece = moved.remove(at: index)
            moved.append(piece)
            pieces = moved
            selected = moved.count - 1
            drag = DragState(index: moved.count - 1, start: piece, startPoint: start)
        }
        guard var state = drag else { return }
        let dx = point.x - state.startPoint.x, dy = point.y - state.startPoint.y
        if !state.moved, dx * dx + dy * dy < 100 { return }
        state.moved = true
        drag = state
        var p = state.start
        p.x = state.start.x + Int(dx.rounded())
        p.y = state.start.y + Int(dy.rounded())
        pieces[state.index] = p
        let wasOver = overBin
        overBin = binRect(fit: fit).contains(value.location)
        if overBin != wasOver { sound.play(.tick) }
    }

    private func dragEnded(_ value: DragGesture.Value, fit: PageFit) {
        guard let state = drag else { return }
        drag = nil
        if overBin {
            overBin = false
            remove(at: state.index, pushing: false)
            return
        }
        if state.moved {
            pieces[state.index] = pieces[state.index].kept()
        } else if undoStack.last == pieces {
            // A tap on the front picture changed nothing to undo.
            undoStack.removeLast()
        }
        save()
    }

    // MARK: Tools

    private var toolRow: some View {
        Group {
            if let selected, pieces.indices.contains(selected) {
                HStack(spacing: Brand.Spacing.s) {
                    tool("Bigger", symbol: "plus.magnifyingglass", id: "builder.bigger") { change(selected) { $0.resized(bigger: true) } }
                        .disabled(pieces[selected].size >= Placement.maxSize)
                    tool("Smaller", symbol: "minus.magnifyingglass", id: "builder.smaller") { change(selected) { $0.resized(bigger: false) } }
                        .disabled(pieces[selected].size <= Placement.minSize)
                    tool("Turn", symbol: "arrow.clockwise", id: "builder.turn") { change(selected) { var p = $0; p.turn = (p.turn + 1) % 8; return p } }
                    tool("Flip", symbol: "arrow.left.and.right.righttriangle.left.righttriangle.right", id: "builder.flip") { change(selected) { var p = $0; p.flip.toggle(); return p } }
                    tool("Copy", symbol: "plus.square.on.square", id: "builder.copy") { copy(selected) }
                    tool("Remove", symbol: "trash.fill", id: "builder.remove", danger: true) { remove(at: selected, pushing: true) }
                }
            } else {
                Text(lang.text(pieces.isEmpty ? "Pick a picture below." : "Tap a picture on the page to change it."))
                    .brandFont(.label)
                    .foregroundStyle(Brand.plumSoft)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 64)
            }
        }
        .frame(minHeight: 72)
        .padding(.horizontal, metrics.screenPadding)
    }

    private func tool(_ label: String, symbol: String, id: String, danger: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: symbol).font(.system(size: 20, weight: .bold))
                Text(lang.text(label)).font(.system(size: 12, weight: .heavy, design: .rounded)).lineLimit(1).minimumScaleFactor(0.6)
            }
            .foregroundStyle(danger ? .white : Brand.plum)
            .frame(maxWidth: .infinity, minHeight: 60)
            .background(StickerBackground(fill: danger ? Brand.berry : .white, edge: danger ? Brand.berry.opacity(0.7) : Brand.neutralEdge, radius: 16))
            .padding(.bottom, Brand.Depth.edge)
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityLabel(lang.text(label))
        .accessibilityIdentifier(id)
    }

    // MARK: Tray

    private var tray: some View {
        let categories = books.pieces.categories
        return VStack(spacing: Brand.Spacing.s) {
            HStack(spacing: Brand.Spacing.xs) {
                ForEach(Array(categories.enumerated()), id: \.element.id) { index, cat in
                    Button {
                        category = index
                        sound.play(.tick)
                    } label: {
                        Text(cat.title.text(for: lang.code))
                            .brandFont(.label)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .foregroundStyle(category == index ? .white : Brand.plum)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Capsule().fill(category == index ? Brand.grape : .white))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(category == index ? [.isSelected] : [])
                    .accessibilityIdentifier("builder.category.\(cat.id)")
                }
            }
            if categories.indices.contains(category) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Brand.Spacing.s) {
                        ForEach(categories[category].pieces, id: \.self) { id in
                            if let piece = books.pieces.pieces[id] {
                                Button {
                                    add(id)
                                } label: {
                                    PieceTile(piece: piece)
                                        .padding(10)
                                        .frame(width: 76, height: 76)
                                        .background(StickerBackground(fill: .white, edge: Brand.neutralEdge, radius: 18))
                                        .padding(.bottom, Brand.Depth.edge)
                                }
                                .buttonStyle(PressableCardStyle())
                                .accessibilityLabel(piece.title.text(for: lang.code))
                                .accessibilityHint(lang.text("Adds it to the page"))
                                .accessibilityIdentifier("builder.piece.\(id)")
                            }
                        }
                    }
                    .padding(.horizontal, metrics.screenPadding)
                }
            }
        }
        .padding(.top, Brand.Spacing.xs)
        .padding(.bottom, Brand.Spacing.m)
    }

    // MARK: Changes

    private func pushUndo() {
        undoStack.append(pieces)
        if undoStack.count > 60 { undoStack.removeFirst() }
    }

    private func add(_ id: String) {
        guard pieces.count < Placement.maxPerPage else {
            show(lang.text("The page is full. Color it!"))
            return
        }
        pushUndo()
        // Each new picture lands a little lower and to the right, so they don't stack exactly.
        let step = (pieces.count % 5) * 40
        let placement = Placement(piece: id, x: 600 - 80 + step, y: 700 - 80 + step).kept()
        pieces.append(placement)
        selected = pieces.count - 1
        sound.play(.tick)
        save()
    }

    private func change(_ index: Int, _ transform: (Placement) -> Placement) {
        guard pieces.indices.contains(index) else { return }
        pushUndo()
        pieces[index] = transform(pieces[index]).kept()
        sound.play(.tick)
        save()
    }

    private func copy(_ index: Int) {
        guard pieces.indices.contains(index), pieces.count < Placement.maxPerPage else {
            show(lang.text("The page is full. Color it!"))
            return
        }
        pushUndo()
        var copy = pieces[index]
        copy.x += 60
        copy.y += 60
        pieces.append(copy.kept())
        selected = pieces.count - 1
        sound.play(.tick)
        save()
    }

    private func remove(at index: Int, pushing: Bool) {
        guard pieces.indices.contains(index) else { return }
        if pushing { pushUndo() }
        pieces.remove(at: index)
        selected = nil
        sound.play(.swoosh)
        save()
    }

    private func undo() {
        guard let previous = undoStack.popLast() else { return }
        pieces = previous
        selected = nil
        sound.play(.swoosh)
        save()
    }

    private func save() {
        books.savePieces(pageID, pieces)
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
        guard !pieces.isEmpty, !building else { return }
        save()
        building = true
        Task {
            let result = await books.colorIt(pageID, artworks: library.store)
            building = false
            switch result {
            case .success:
                sound.play(.twinkle)
                navigator.replaceTop(with: .page(pageID))
            case .failure(.build(.noShapes)):
                show(lang.text("Make a picture bigger so you can color it!"))
            case .failure:
                show(lang.text("Oops, try again"))
            }
        }
    }
}
