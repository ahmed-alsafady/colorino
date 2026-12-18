import ArtworkStorage
import ColoringCore
import ColoringRender
import SwiftUI

/// The coloring screen: a top bar (back, title, sound, print), the page, the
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
    @State private var printing = false
    @State private var celebrating = 0
    private var language: String { lang.code }

    var body: some View {
        VStack(spacing: 0) {
            ScreenTopBar(title: model.manifest.title.text(for: language), onBack: onBack) {
                SoundToggle()
                Button {
                    gate.request { printing = true }
                } label: {
                    Image(systemName: "printer.fill")
                }
                .buttonStyle(StickerButtonStyle(pastel: .sky))
                .accessibilityLabel(lang.text("Print or share"))
                .accessibilityIdentifier("coloring.print")
            }
            // The page itself is never mirrored, in either language.
            ColoringCanvas(model: model, language: language, backgroundLabel: lang.text("Page background"))
                .environment(\.layoutDirection, .leftToRight)
                .background(StickerBackground(fill: .white, edge: Brand.neutralEdge, radius: Brand.Radius.tile, depth: Brand.Depth.edgeLarge))
                .padding(.horizontal, Brand.Spacing.m)
                .padding(.vertical, Brand.Spacing.s)
            ToolRow(model: model)
            PaletteBar(selected: $model.selectedColor, language: language)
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
        .onChange(of: model.fillEvents) { sound.play(.fill) }
        .onChange(of: model.historyEvents) { sound.play(.swoosh) }
        .sensoryFeedback(trigger: model.fillEvents) { _, _ in settings.haptics ? .impact(weight: .light) : nil }
        .sheet(isPresented: $printing) {
            PrintSheet(model: model)
        }
    }
}

/// The top bar shared by the child screens: back, a title that never runs
/// under the buttons, and trailing actions.
struct ScreenTopBar<Actions: View>: View {
    let title: String
    let onBack: () -> Void
    let actions: () -> Actions
    @Environment(LanguageService.self) private var lang

    init(title: String, onBack: @escaping () -> Void, @ViewBuilder actions: @escaping () -> Actions) {
        self.title = title
        self.onBack = onBack
        self.actions = actions
    }

    var body: some View {
        HStack(spacing: Brand.Spacing.m) {
            Button(action: onBack) {
                Image(systemName: "chevron.backward")
            }
            .buttonStyle(StickerButtonStyle(pastel: .lavender))
            .accessibilityLabel(lang.text("Back"))
            .accessibilityIdentifier("nav.back")

            Text(title)
                .brandFont(.headline)
                .foregroundStyle(Brand.plum)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("screen.title")

            HStack(spacing: Brand.Spacing.s) { actions() }
        }
        .padding(.horizontal, Brand.Spacing.m)
        .padding(.top, Brand.Spacing.s)
    }
}

extension ScreenTopBar where Actions == EmptyView {
    init(title: String, onBack: @escaping () -> Void) {
        self.init(title: title, onBack: onBack) { EmptyView() }
    }
}

/// Mute and unmute, always in reach of the child (docs/BRAND.md §9). The
/// choice is shared with the parent area and remembered.
struct SoundToggle: View {
    @Environment(SettingsStore.self) private var settings
    @Environment(SoundPlayer.self) private var sound
    @Environment(LanguageService.self) private var lang

    var body: some View {
        Button {
            settings.soundEffects.toggle()
            sound.play(.tick)
        } label: {
            Image(systemName: settings.soundEffects ? "speaker.wave.2.fill" : "speaker.slash.fill")
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(StickerButtonStyle(pastel: .butter))
        .accessibilityLabel(lang.text(settings.soundEffects ? "Sound on" : "Sound off"))
        .accessibilityIdentifier("sound.toggle")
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

/// Brush, eraser and brush size; then undo, redo and start over. Buttons
/// shrink a little on narrow phones so the row always fits.
struct ToolRow: View {
    @Bindable var model: ColoringModel
    @Environment(LanguageService.self) private var lang
    @Environment(SoundPlayer.self) private var sound
    @State private var confirmingReset = false

    var body: some View {
        GeometryReader { geo in
            let gap: CGFloat = 8
            let size = min(Brand.Touch.childTool, (geo.size.width - 2 * Brand.Spacing.m - 6 * gap - 12) / 6)
            HStack(spacing: gap) {
                ForEach(ColoringModel.Tool.allCases) { option in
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

                Spacer(minLength: 12)

                Button { model.undo() } label: { Image(systemName: "arrow.uturn.backward") }
                    .buttonStyle(StickerButtonStyle(pastel: .lavender, size: size))
                    .disabled(!model.canUndo)
                    .accessibilityLabel(lang.text("Undo"))
                    .accessibilityIdentifier("history.undo")

                Button { model.redo() } label: { Image(systemName: "arrow.uturn.forward") }
                    .buttonStyle(StickerButtonStyle(pastel: .lavender, size: size))
                    .disabled(!model.canRedo)
                    .accessibilityLabel(lang.text("Redo"))
                    .accessibilityIdentifier("history.redo")

                Button { confirmingReset = true } label: { Image(systemName: "trash.fill") }
                    .buttonStyle(StickerButtonStyle(pastel: .peach, size: size))
                    .disabled(!model.hasPaint)
                    .accessibilityLabel(lang.text("Clear picture"))
                    .accessibilityIdentifier("history.reset")
            }
            .padding(.horizontal, Brand.Spacing.m)
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .frame(height: Brand.Touch.childTool + Brand.Depth.edge + 8)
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
/// check mark the chosen one.
struct PaletteBar: View {
    @Binding var selected: RGBColor
    let language: String
    @Environment(LanguageService.self) private var lang
    @Environment(SoundPlayer.self) private var sound
    @State private var custom: Color = .pink

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(Palette.colors) { swatch in
                        let isSelected = swatch.color == selected
                        Button {
                            selected = swatch.color
                            sound.play(.tick)
                        } label: {
                            Swatch(color: swatch.color.swiftUIColor, selected: isSelected)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(language == "ar" ? swatch.arabicName : swatch.name)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                        .accessibilityIdentifier("palette.\(swatch.id)")
                        .id(swatch.id)
                    }
                    ColorPicker(selection: $custom, supportsOpacity: false) {
                        Text(lang.text("Custom color"))
                    }
                    .labelsHidden()
                    .scaleEffect(1.5)
                    .frame(width: 52, height: 52)
                    .accessibilityIdentifier("palette.custom")
                    .onChange(of: custom) { _, color in
                        selected = RGBColor(color)
                    }
                }
                .padding(.horizontal, Brand.Spacing.l)
                .padding(.vertical, Brand.Spacing.m)
            }
            .onAppear {
                if let current = Palette.colors.first(where: { $0.color == selected }) { proxy.scrollTo(current.id) }
            }
        }
        .background(Brand.lavenderMist)
        // Palette order is the same in both languages.
        .environment(\.layoutDirection, .leftToRight)
        .animation(Brand.spring, value: selected)
    }
}

private struct Swatch: View {
    let color: Color
    let selected: Bool

    var body: some View {
        Circle()
            .fill(color)
            .overlay(Circle().strokeBorder(Brand.plum.opacity(0.18), lineWidth: 1.5))
            .frame(width: 52, height: 52)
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
