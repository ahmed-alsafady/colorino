import ArtworkStorage
import ColoringCore
import ColoringRender
import DrawTrace
import SwiftUI

/// The coloring screen: a top bar (back, title, color idea, missed spots, print), the page, the
/// tools and the palette. Tapping outside the drawing colors the page
/// background (spec/svg-profile-v1.md §8.1).
struct ColoringScreen: View {
    let pageID: String
    @State private var model: ColoringModel?
    @State private var loadError: String?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(LanguageService.self) private var lang
    @Environment(PageLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Group {
            if let model {
                ColoringPage(model: model, onBack: { dismiss() })
            } else if let loadError {
                VStack {
                    ScreenTopBar(title: "", onBack: { dismiss() })
                    ContentUnavailableView(lang.text("Can't open this picture"), systemImage: "exclamationmark.triangle", description: Text(loadError))
                }
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Brand.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .task {
            guard model == nil else { return }
            do {
                let opened = try await ColoringModel.open(pageID, store: library.store)
                opened.onSaved = { [weak library] id in library?.didSave(id) }
                model = opened
            } catch {
                loadError = String(describing: error)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .background, let model else { return }
            // Finish the write even if the app is suspended right after.
            let task = UIApplication.shared.beginBackgroundTask(withName: "Save artwork")
            Task {
                await model.flush()
                UIApplication.shared.endBackgroundTask(task)
            }
        }
        .onDisappear { model?.saveNow() }
    }
}

struct ColoringPage: View {
    @Bindable var model: ColoringModel
    let onBack: () -> Void
    @Environment(LanguageService.self) private var lang
    @Environment(SettingsStore.self) private var settings
    @Environment(SoundPlayer.self) private var sound
    @Environment(ParentGate.self) private var gate
    @Environment(AppNavigator.self) private var navigator
    @Environment(DrawLibrary.self) private var draw
    @State private var printing = false
    @State private var celebrating = 0
    @State private var showingIdea = false
    private var language: String { lang.code }
    private var offersIdeas: Bool { settings.colorIdeas && model.manifest.hasColorIdeas }
    private var pageColors: [RGBColor] { offersIdeas ? model.manifest.pageColors : [] }

    @LayoutMetrics private var metrics

    var body: some View {
        GeometryReader { geo in
            // Landscape-shaped windows put the tools beside the page so the
            // page keeps its height (ADR 015). In Arabic the HStack mirrors
            // and the tools sit on the left; the page itself never mirrors.
            // A short window (a phone in landscape) has no room for the tools
            // above the palette, so the tools move to the other side.
            let sideBySide = geo.size.width > geo.size.height * 1.15
            let split = geo.size.height < 520
            VStack(spacing: 0) {
                topBar
                if sideBySide {
                    HStack(spacing: 0) {
                        if split {
                            ToolRow(model: model, layout: .grid)
                                .padding(.leading, Brand.Spacing.m)
                        }
                        canvas
                        VStack(spacing: Brand.Spacing.m) {
                            if !split { ToolRow(model: model, layout: .grid) }
                            PaletteBar(selected: $model.selectedColor, language: language, recent: settings.recentColors, ideas: pageColors, axis: .vertical)
                                .clipShape(RoundedRectangle(cornerRadius: Brand.Radius.tile, style: .continuous))
                        }
                        .frame(width: split ? PaletteBar.columnWidth(metrics) : max(2 * metrics.childTool + 12, PaletteBar.columnWidth(metrics)))
                        .padding(.vertical, Brand.Spacing.s)
                        .padding(.trailing, Brand.Spacing.m)
                    }
                } else {
                    canvas
                    ToolRow(model: model)
                    PaletteBar(selected: $model.selectedColor, language: language, recent: settings.recentColors, ideas: pageColors)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .background(Brand.cream.ignoresSafeArea())
        .overlay {
            if celebrating > 0 {
                CelebrationOverlay(text: lang.text("You did it!")) { celebrating = 0 }
                    .id(celebrating)
            }
        }
        .onChange(of: model.isComplete) { was, now in
            // Only when the child finishes the page now, not when a finished page opens.
            guard now, !was else { return }
            celebrating += 1
            sound.play(.chime)
        }
        .sensoryFeedback(trigger: celebrating) { _, now in settings.haptics && now > 0 ? .success : nil }
        .task(id: model.missedSpotsRequest) {
            // The glow fades by itself after a few seconds.
            guard model.showingMissedSpots else { return }
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.4)) { model.hideMissedSpots() }
        }
        .onAppear {
            let settings = settings
            model.onColorUsed = { settings.rememberColor($0) }
        }
        .onChange(of: model.fillEvents) { sound.play(.fill) }
        .onChange(of: model.historyEvents) { sound.play(.swoosh) }
        .sensoryFeedback(trigger: model.fillEvents) { _, _ in settings.haptics ? .impact(weight: .light) : nil }
        .sheet(isPresented: $printing) {
            PrintSheet(model: model, tracePage: draw.tracePage(model.manifest.illustrationID))
        }
    }

    private var topBar: some View {
        ScreenTopBar(title: model.manifest.title.text(for: language), onBack: onBack) {
            if model.manifest.illustrationID.hasPrefix("drawn_") {
                // The child's own drawing: back to the pen (ADR 017).
                Button {
                    model.saveNow()
                    navigator.replaceTop(with: .drawing(model.manifest.illustrationID))
                } label: {
                    Image(systemName: "pencil.line")
                }
                .buttonStyle(StickerButtonStyle(pastel: .lavender))
                .accessibilityLabel(lang.text("Draw more"))
                .accessibilityIdentifier("coloring.drawMore")
            }
            if model.manifest.illustrationID.hasPrefix("bookpage_") {
                // A page of the child's own book: back to moving pictures (ADR 018).
                Button {
                    model.saveNow()
                    navigator.replaceTop(with: .bookPage(model.manifest.illustrationID))
                } label: {
                    Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                }
                .buttonStyle(StickerButtonStyle(pastel: .lavender))
                .accessibilityLabel(lang.text("Move pictures"))
                .accessibilityIdentifier("coloring.movePictures")
            }
            if offersIdeas {
                Button {
                    withAnimation(Brand.spring) { showingIdea.toggle() }
                    sound.play(.tick)
                } label: {
                    Image(systemName: showingIdea ? "lightbulb.fill" : "lightbulb")
                }
                .buttonStyle(StickerButtonStyle(pastel: .butter, selected: showingIdea))
                .accessibilityLabel(lang.text("Show me"))
                .accessibilityHint(lang.text("Shows the picture colored in, as an idea"))
                .accessibilityAddTraits(showingIdea ? .isSelected : [])
                .accessibilityIdentifier("coloring.colorIdea")
            }
            Button {
                model.showMissedSpots()
                sound.play(.twinkle)
            } label: {
                Image(systemName: "sparkle.magnifyingglass")
            }
            .buttonStyle(StickerButtonStyle(pastel: .mint))
            .disabled(model.isComplete)
            .accessibilityLabel(lang.text("Find missed spots"))
            .accessibilityIdentifier("coloring.missedSpots")
            Button {
                gate.request { printing = true }
            } label: {
                Image(systemName: "printer.fill")
            }
            .buttonStyle(StickerButtonStyle(pastel: .sky))
            .accessibilityLabel(lang.text("Print or share"))
            .accessibilityIdentifier("coloring.print")
        }
    }

    private var canvas: some View {
        // The page itself is never mirrored, in either language.
        ColoringCanvas(model: model, language: language, backgroundLabel: lang.text("Page background"))
            .environment(\.layoutDirection, .leftToRight)
            .background(StickerBackground(fill: .white, edge: Brand.neutralEdge, radius: Brand.Radius.tile, depth: Brand.Depth.edgeLarge))
            .overlay(alignment: .topLeading) {
                if showingIdea, offersIdeas {
                    ColorIdeaCard(model: model) {
                        withAnimation(Brand.spring) { showingIdea = false }
                    }
                    .padding(Brand.Spacing.s)
                    .transition(.scale(scale: 0.3, anchor: .topLeading).combined(with: .opacity))
                }
            }
            .padding(.horizontal, metrics.layout == .regular ? Brand.Spacing.xl : Brand.Spacing.m)
            .padding(.vertical, Brand.Spacing.s)
    }
}

/// "Show me": the page colored with its color ideas, in a corner card over
/// the page (spec/svg-profile-v1.md §13.1). A tap puts it away.
struct ColorIdeaCard: View {
    let model: ColoringModel
    let onClose: () -> Void
    @Environment(LanguageService.self) private var lang
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { geo in
            // About two fifths of the page, in the page's own shape.
            let viewBox = model.scene.viewBox
            let aspect = CGFloat(viewBox.width / viewBox.height)
            let width = min(geo.size.width * 0.42, geo.size.height * 0.42 * aspect)
            let size = CGSize(width: width, height: width / aspect)
            Button(action: onClose) {
                Group {
                    if let image = model.colorIdeaImage(size: size, scale: displayScale) {
                        Image(decorative: image, scale: displayScale)
                            .resizable()
                    } else {
                        Color.white
                    }
                }
                .frame(width: size.width, height: size.height)
                .clipShape(RoundedRectangle(cornerRadius: Brand.Radius.tile - 4, style: .continuous))
                .padding(6)
                .background(StickerBackground(fill: .white, edge: Brand.neutralEdge, radius: Brand.Radius.tile))
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "lightbulb.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Brand.plum)
                        .padding(6)
                        .background(Circle().fill(Brand.Pastel.butter.surface))
                        .offset(x: 6, y: -6)
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(lang.text("Color idea"))
            .accessibilityHint(lang.text("Tap to put it away"))
            .accessibilityIdentifier("colorIdea.preview")
        }
    }
}

/// The top bar shared by the child screens: back, a title that never runs
/// under the buttons, and trailing actions.
struct ScreenTopBar<Actions: View>: View {
    let title: String
    let onBack: () -> Void
    /// Always puts the title on its own line under the buttons.
    var titleBelow = false
    let actions: () -> Actions
    @Environment(LanguageService.self) private var lang

    init(title: String, titleBelow: Bool = false, onBack: @escaping () -> Void, @ViewBuilder actions: @escaping () -> Actions) {
        self.title = title
        self.titleBelow = titleBelow
        self.onBack = onBack
        self.actions = actions
    }

    var body: some View {
        // The title is never squeezed by the buttons: when it does not fit
        // in full beside them, it moves to its own line under them.
        Group {
            if titleBelow {
                stacked
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Brand.Spacing.m) {
                        backButton
                        titleText
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .frame(maxWidth: .infinity)
                        actionButtons
                    }
                    stacked
                }
            }
        }
        .padding(.horizontal, Brand.Spacing.m)
        .padding(.top, Brand.Spacing.s)
    }

    /// Buttons on one row, the title on its own line under them.
    private var stacked: some View {
        VStack(spacing: Brand.Spacing.xs) {
            HStack(spacing: Brand.Spacing.m) {
                backButton
                Spacer(minLength: 0)
                actionButtons
            }
            titleText
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }

    private var backButton: some View {
        Button(action: onBack) {
            Image(systemName: "chevron.backward")
        }
        .buttonStyle(StickerButtonStyle(pastel: .lavender))
        .accessibilityLabel(lang.text("Back"))
        .accessibilityIdentifier("nav.back")
    }

    private var titleText: some View {
        Text(title)
            .brandFont(.headline)
            .foregroundStyle(Brand.plum)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("screen.title")
    }

    private var actionButtons: some View {
        HStack(spacing: Brand.Spacing.s) { actions() }
    }
}

extension ScreenTopBar where Actions == EmptyView {
    init(title: String, onBack: @escaping () -> Void) {
        self.init(title: title, onBack: onBack) { EmptyView() }
    }
}

struct ColoringCanvas: View {
    let model: ColoringModel
    let language: String
    let backgroundLabel: String
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let state = model.session.state
            let view = model.view
            let scene = model.scene
            let base = model.pageImage(size: size, scale: displayScale)
            ZStack(alignment: .topLeading) {
                Canvas { context, canvasSize in
                    let canvas = Size(width: canvasSize.width, height: canvasSize.height)
                    let current = ColoringRenderer.transform(canvas: canvas, viewBox: scene.viewBox, view: view)
                    guard let base else {
                        context.withCGContext { cg in
                            cg.concatenate(current)
                            ColoringRenderer.draw(scene, state: state, in: cg)
                        }
                        return
                    }
                    var page = context
                    if base.view != view {
                        // Mid-pinch: move the last image to where the page is now.
                        let rendered = ColoringRenderer.transform(canvas: canvas, viewBox: scene.viewBox, view: base.view)
                        page.concatenate(rendered.inverted().concatenating(current))
                    }
                    page.draw(Image(decorative: base.image, scale: base.scale), in: CGRect(origin: .zero, size: base.size))
                }
                .accessibilityHidden(true)

                if model.showingMissedSpots {
                    MissedSpotsGlow(model: model, language: language)
                        .id(model.missedSpotsRequest)
                        .transition(.opacity)
                }

                TouchSurface(handlers: .init(
                    began: { model.touchBegan(at: $0, time: $1, canvas: size) },
                    moved: { model.touchMoved(to: $0, canvas: size) },
                    ended: { model.touchEnded(at: $0, time: $1, canvas: size) },
                    cancelled: { model.touchCancelled() },
                    twoFingerBegan: { model.twoFingerBegan(centroid: $0, spread: $1) },
                    twoFingerChanged: { model.twoFingerChanged(centroid: $0, spread: $1, canvas: size) },
                    twoFingerEnded: { model.twoFingerEnded() },
                    pencilSwitchTool: { model.switchTool() }
                ))
                .accessibilityHidden(true)

                // One accessibility element per target, placed inside it, so
                // VoiceOver can fill it and UI tests can find it.
                let transform = model.transform(canvas: size)
                ForEach(model.targetIDs, id: \.self) { id in
                    if let p = model.labelPoints[id] {
                        let c = transform.canvasPoint(fromSVG: p, view: view)
                        RegionAccessibilityElement(
                            label: model.label(of: id, language: language, background: backgroundLabel),
                            fill: model.fillColor(of: id)
                        ) { model.fill(id) }
                        .accessibilityIdentifier("region.\(id)")
                        .position(x: c.x, y: c.y)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: Brand.Radius.tile, style: .continuous))
        }
    }
}

struct RegionAccessibilityElement: View {
    let label: String
    let fill: RGBColor?
    @Environment(LanguageService.self) private var lang
    private var notColored: String { lang.text("not colored") }
    let action: () -> Void

    var body: some View {
        Color.clear
            .frame(width: 24, height: 24)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityValue(fill.map { $0.hex } ?? notColored)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
    }
}

/// Brush, eraser and brush size; then undo, redo and start over. As a row
/// under the page (buttons shrink a little on narrow phones so it always
/// fits) or as a grid beside it in landscape.
struct ToolRow: View {
    enum Layout { case row, grid }

    @Bindable var model: ColoringModel
    var layout: Layout = .row
    @Environment(LanguageService.self) private var lang
    @Environment(SoundPlayer.self) private var sound
    @LayoutMetrics private var metrics
    @State private var confirmingReset = false

    private let gap: CGFloat = 8

    var body: some View {
        Group {
            switch layout {
            case .row:
                GeometryReader { geo in
                    let size = min(metrics.childTool, (geo.size.width - 2 * Brand.Spacing.m - 6 * gap - 12) / 6)
                    HStack(spacing: gap) {
                        toolButton(.brush, size: size)
                        toolButton(.eraser, size: size)
                        sizeButton(size: size)
                        Spacer(minLength: 12)
                        undoButton(size: size)
                        redoButton(size: size)
                        resetButton(size: size)
                    }
                    .padding(.horizontal, Brand.Spacing.m)
                    .frame(width: geo.size.width, height: geo.size.height)
                }
                .frame(height: metrics.childTool + Brand.Depth.edge + 8)
            case .grid:
                let size = metrics.childTool
                Grid(horizontalSpacing: gap + 4, verticalSpacing: gap) {
                    GridRow {
                        toolButton(.brush, size: size)
                        toolButton(.eraser, size: size)
                    }
                    GridRow {
                        sizeButton(size: size)
                        resetButton(size: size)
                    }
                    GridRow {
                        undoButton(size: size)
                        redoButton(size: size)
                    }
                }
            }
        }
        // An alert, not a confirmation dialog: on iPad a dialog becomes a
        // popover that hides "Keep coloring" (ADR 015).
        .alert(lang.text("Start this picture again?"), isPresented: $confirmingReset) {
            Button(lang.text("Start over"), role: .destructive) {
                model.reset()
                sound.play(.chime)
            }
            Button(lang.text("Keep coloring"), role: .cancel) {}
        } message: {
            Text(lang.text("You can still bring it back with Undo."))
        }
    }

    private func toolButton(_ option: ColoringModel.Tool, size: CGFloat) -> some View {
        Button {
            model.tool = option
            sound.play(.tick)
        } label: {
            Image(systemName: option == .brush ? "paintbrush.pointed.fill" : "eraser.fill")
        }
        .buttonStyle(StickerButtonStyle(pastel: .mint, size: size, selected: model.tool == option))
        .accessibilityLabel(lang.text(option == .brush ? "Brush" : "Eraser"))
        .accessibilityAddTraits(model.tool == option ? .isSelected : [])
        .accessibilityIdentifier("tool.\(option.rawValue)")
    }

    private func sizeButton(size: CGFloat) -> some View {
        Button {
            model.brushSize = model.brushSize.next
            sound.play(.tick)
        } label: {
            Circle()
                .fill(Brand.plum)
                .frame(width: model.brushSize.rawValue * 0.9, height: model.brushSize.rawValue * 0.9)
        }
        .buttonStyle(StickerButtonStyle(pastel: .peach, size: size))
        .accessibilityLabel(lang.text("Brush size"))
        .accessibilityValue(lang.text(model.brushSize.name))
        .accessibilityIdentifier("tool.size")
    }

    private func undoButton(size: CGFloat) -> some View {
        Button { model.undo() } label: { Image(systemName: "arrow.uturn.backward") }
            .buttonStyle(StickerButtonStyle(pastel: .lavender, size: size))
            .disabled(!model.canUndo)
            .accessibilityLabel(lang.text("Undo"))
            .accessibilityIdentifier("history.undo")
    }

    private func redoButton(size: CGFloat) -> some View {
        Button { model.redo() } label: { Image(systemName: "arrow.uturn.forward") }
            .buttonStyle(StickerButtonStyle(pastel: .lavender, size: size))
            .disabled(!model.canRedo)
            .accessibilityLabel(lang.text("Redo"))
            .accessibilityIdentifier("history.redo")
    }

    private func resetButton(size: CGFloat) -> some View {
        Button { confirmingReset = true } label: { Image(systemName: "trash.fill") }
            .buttonStyle(StickerButtonStyle(pastel: .peach, size: size))
            .disabled(!model.hasPaint)
            .accessibilityLabel(lang.text("Clear picture"))
            .accessibilityIdentifier("history.reset")
    }
}

extension ColoringModel.BrushSize {
    var next: Self {
        switch self {
        case .small: .medium
        case .medium: .large
        case .large: .small
        }
    }

    var name: String {
        switch self {
        case .small: "Small brush"
        case .medium: "Medium brush"
        case .large: "Large brush"
        }
    }
}

/// The crayons. Order is the same in both languages; a grape ring and a
/// check mark the chosen one. A scrolling row under the page, or two
/// scrolling columns beside it in landscape.
struct PaletteBar: View {
    @Binding var selected: RGBColor
    let language: String
    /// The colors the child used last, newest first; shown before the crayons.
    var recent: [RGBColor] = []
    /// This page's color ideas (spec/svg-profile-v1.md §13.1), behind a light bulb.
    var ideas: [RGBColor] = []
    var axis: Axis = .horizontal
    @Environment(LanguageService.self) private var lang
    @Environment(SoundPlayer.self) private var sound
    @LayoutMetrics private var metrics
    @State private var custom: Color = .pink
    @State private var showingIdeas = false

    private var swatch: CGFloat { Self.swatchSize(metrics) }

    static func swatchSize(_ metrics: Brand.Metrics) -> CGFloat {
        metrics.layout == .regular ? 60 : 52
    }

    /// Width of the two-column palette beside the page.
    static func columnWidth(_ metrics: Brand.Metrics) -> CGFloat {
        2 * (swatchSize(metrics) + 8) + 10 + 2 * Brand.Spacing.m
    }

    var body: some View {
        ScrollViewReader { proxy in
            Group {
                switch axis {
                case .horizontal:
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) { crayons }
                            .padding(.horizontal, Brand.Spacing.l)
                            .padding(.vertical, Brand.Spacing.m)
                    }
                case .vertical:
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVGrid(columns: Array(repeating: GridItem(.fixed(swatch + 8), spacing: 10), count: 2), spacing: 10) {
                            crayons
                        }
                        .padding(Brand.Spacing.m)
                    }
                }
            }
            .onAppear {
                if let current = Palette.colors.first(where: { $0.color == selected }) { proxy.scrollTo(current.id) }
            }
        }
        .background(Brand.lavenderMist)
        // Palette order is the same in both languages.
        .environment(\.layoutDirection, .leftToRight)
        .animation(Brand.spring, value: selected)
        .animation(Brand.spring, value: showingIdeas)
    }

    @ViewBuilder
    private var crayons: some View {
        ForEach(Array(recent.prefix(SettingsStore.recentColorLimit).enumerated()), id: \.offset) { index, color in
            let isSelected = color == selected
            Button {
                selected = color
                sound.play(.tick)
            } label: {
                Swatch(color: color.swiftUIColor, selected: isSelected, size: swatch)
                    .overlay(alignment: .bottomLeading) {
                        if index == 0 { RecentBadge() }
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Self.name(of: color, language: language, custom: lang.text("Your color")))
            .accessibilityHint(lang.text("Used recently"))
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityIdentifier("palette.recent.\(index)")
        }
        if !recent.isEmpty, axis == .horizontal {
            divider
        }
        if !ideas.isEmpty {
            Button {
                showingIdeas.toggle()
                sound.play(.tick)
            } label: {
                Image(systemName: showingIdeas ? "lightbulb.fill" : "lightbulb")
                    .font(.system(size: swatch * 0.42, weight: .bold))
                    .foregroundStyle(Brand.plum)
                    .frame(width: swatch, height: swatch)
                    .background(Circle().fill(Brand.Pastel.butter.surface))
                    .overlay(Circle().strokeBorder(Brand.Pastel.butter.edge, lineWidth: 2))
                    .padding(4)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(lang.text("Page colors"))
            .accessibilityValue(lang.text(showingIdeas ? "Shown" : "Hidden"))
            .accessibilityIdentifier("palette.ideas")
            if showingIdeas {
                ForEach(Array(ideas.enumerated()), id: \.offset) { index, color in
                    let isSelected = color == selected
                    Button {
                        selected = color
                        sound.play(.tick)
                    } label: {
                        Swatch(color: color.swiftUIColor, selected: isSelected, size: swatch)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Self.name(of: color, language: language, custom: lang.text("Your color")))
                    .accessibilityHint(lang.text("Color idea for this page"))
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    .accessibilityIdentifier("palette.idea.\(index)")
                    .transition(.scale.combined(with: .opacity))
                }
            }
            if axis == .horizontal { divider }
        }
        ForEach(Palette.colors) { crayon in
            let isSelected = crayon.color == selected
            Button {
                selected = crayon.color
                sound.play(.tick)
            } label: {
                Swatch(color: crayon.color.swiftUIColor, selected: isSelected, size: swatch)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(language == "ar" ? crayon.arabicName : crayon.name)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityIdentifier("palette.\(crayon.id)")
            .id(crayon.id)
        }
        ColorPicker(selection: $custom, supportsOpacity: false) {
            Text(lang.text("Custom color"))
        }
        .labelsHidden()
        .scaleEffect(swatch / 52 * 1.5)
        .frame(width: swatch, height: swatch)
        .accessibilityIdentifier("palette.custom")
        .onChange(of: custom) { _, color in
            selected = RGBColor(color)
        }
    }

    private var divider: some View {
        Capsule()
            .fill(Brand.plum.opacity(0.2))
            .frame(width: 3, height: swatch * 0.7)
            .accessibilityHidden(true)
    }

    /// The crayon's name, or a word for a color the child mixed themselves.
    static func name(of color: RGBColor, language: String, custom: String) -> String {
        guard let crayon = Palette.colors.first(where: { $0.color == color }) else { return custom }
        return language == "ar" ? crayon.arabicName : crayon.name
    }
}

/// A small clock on the newest recent color.
private struct RecentBadge: View {
    var body: some View {
        Image(systemName: "clock.arrow.circlepath")
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.white)
            .padding(3)
            .background(Circle().fill(Brand.grape))
            .accessibilityHidden(true)
    }
}

/// "Find missed spots": the regions that are still empty glow and pulse,
/// with a sparkle on each so even a tiny one is easy to see. Coloring a
/// region stops its glow. Under Reduce Motion the glow holds still.
struct MissedSpotsGlow: View {
    let model: ColoringModel
    let language: String
    @Environment(LanguageService.self) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let missed = model.missedRegionIDs
            let scene = model.scene
            let view = model.view
            ZStack(alignment: .topLeading) {
                Canvas { context, canvasSize in
                    let current = ColoringRenderer.transform(
                        canvas: Size(width: canvasSize.width, height: canvasSize.height),
                        viewBox: scene.viewBox, view: view
                    )
                    for id in missed {
                        guard let region = scene.region(id) else { continue }
                        let path = Path(region.path).applying(current)
                        context.fill(path, with: .color(Brand.Pastel.butter.surface.opacity(0.6)), style: FillStyle(eoFill: region.fillRule == .evenOdd))
                        context.stroke(path, with: .color(Brand.grape), style: StrokeStyle(lineWidth: 4, lineJoin: .round))
                    }
                }
                .opacity(pulse ? 1 : 0.35)

                let transform = model.transform(canvas: size)
                ForEach(missed, id: \.self) { id in
                    if let p = model.labelPoints[id] {
                        let c = transform.canvasPoint(fromSVG: p, view: view)
                        Image(systemName: "sparkle")
                            .font(.system(size: 20, weight: .heavy))
                            .foregroundStyle(Brand.grape)
                            .shadow(color: .white, radius: 2)
                            .scaleEffect(pulse ? 1.15 : 0.85)
                            .accessibilityLabel(lang.text("Missed spot") + ": " + model.label(of: id, language: language, background: ""))
                            .accessibilityIdentifier("missed.\(id)")
                            .position(x: c.x, y: c.y)
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            if reduceMotion {
                pulse = true
            } else {
                withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) { pulse = true }
            }
        }
    }
}

private struct Swatch: View {
    let color: Color
    let selected: Bool
    var size: CGFloat = 52

    var body: some View {
        Circle()
            .fill(color)
            .overlay(Circle().strokeBorder(Brand.plum.opacity(0.18), lineWidth: 1.5))
            .frame(width: size, height: size)
            .padding(4)
            .overlay {
                if selected { Circle().strokeBorder(Brand.grape, lineWidth: Brand.Depth.ring) }
            }
            .overlay(alignment: .topTrailing) {
                if selected { SelectionCheck() }
            }
            .scaleEffect(selected ? 1.08 : 1)
    }
}
