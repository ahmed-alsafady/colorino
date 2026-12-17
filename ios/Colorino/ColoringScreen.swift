import ArtworkStorage
import ColoringCore
import ColoringRender
import SwiftUI

/// Milestone 01 coloring screen: the page, history controls, tools and the
/// palette. Saving and export arrive in steps 9 and 10.
struct ColoringScreen: View {
    @State private var model: ColoringModel?
    @State private var loadError: String?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(LanguageService.self) private var lang
    private let illustrationID: String
    private let store: ArtworkStore?

    init(illustrationID: String = "dinosaur_001", store: ArtworkStore?) {
        self.illustrationID = illustrationID
        self.store = store
    }

    var body: some View {
        Group {
            if let model {
                ColoringPage(model: model)
            } else if let loadError {
                ContentUnavailableView(lang.text("Can't open this picture"), systemImage: "exclamationmark.triangle", description: Text(loadError))
            } else {
                ProgressView()
            }
        }
        .task {
            guard model == nil else { return }
            do {
                model = try await ColoringModel.open(illustrationID, store: store)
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
    @Environment(LanguageService.self) private var lang
    private var language: String { lang.code }

    var body: some View {
        VStack(spacing: 0) {
            HistoryBar(model: model, language: language)
                .overlay {
                    Text(model.manifest.title.text(for: language))
                        .font(.title2.bold())
                        .allowsHitTesting(false)
                }
                .padding(.top, 8)
            // The page itself is never mirrored, in either language.
            ColoringCanvas(model: model, language: language)
                .environment(\.layoutDirection, .leftToRight)
                .padding(12)
            ToolBar(tool: $model.tool, size: $model.brushSize)
            PaletteBar(selected: $model.selectedColor, language: language)
        }
        .background(Color(red: 0.97, green: 0.96, blue: 0.99))
    }
}

struct ColoringCanvas: View {
    let model: ColoringModel
    let language: String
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
                    twoFingerEnded: { model.twoFingerEnded() }
                ))
                .accessibilityHidden(true)

                // One accessibility element per region, placed inside it, so
                // VoiceOver can fill regions and UI tests can find them.
                let transform = model.transform(canvas: size)
                ForEach(model.document.regionIDs, id: \.self) { id in
                    if let p = model.labelPoints[id] {
                        let c = transform.canvasPoint(fromSVG: p, view: view)
                        RegionAccessibilityElement(
                            label: model.label(of: id, language: language),
                            fill: model.fillColor(of: id)
                        ) { model.fill(id) }
                        .accessibilityIdentifier("region.\(id)")
                        .position(x: c.x, y: c.y)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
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

struct HistoryBar: View {
    let model: ColoringModel
    let language: String
    @Environment(LanguageService.self) private var lang
    @State private var confirmingReset = false
    @State private var shareURL: URL?

    var body: some View {
        HStack(spacing: 8) {
            Button { model.undo() } label: {
                Image(systemName: "arrow.uturn.backward").font(.title2).frame(width: 44, height: 44)
            }
            .disabled(!model.canUndo)
            .accessibilityLabel(lang.text("Undo"))
            .accessibilityIdentifier("history.undo")

            Button { model.redo() } label: {
                Image(systemName: "arrow.uturn.forward").font(.title2).frame(width: 44, height: 44)
            }
            .disabled(!model.canRedo)
            .accessibilityLabel(lang.text("Redo"))
            .accessibilityIdentifier("history.redo")

            Spacer()

            // Share and print. Kids-category rules need a parental gate in
            // front of this before release (Phase 2).
            Menu {
                Button(lang.text("Colored picture (PDF)")) { shareURL = model.exportPDF(.colored, language: language) }
                    .accessibilityIdentifier("export.colored")
                Button(lang.text("Blank page to color (PDF)")) { shareURL = model.exportPDF(.blank, language: language) }
                    .accessibilityIdentifier("export.blank")
            } label: {
                Image(systemName: "square.and.arrow.up").font(.title2).frame(width: 44, height: 44)
            }
            .accessibilityLabel(lang.text("Print or share"))
            .accessibilityIdentifier("export.menu")
            .sheet(item: Binding(get: { shareURL.map(SharedFile.init) }, set: { shareURL = $0?.url })) { file in
                ShareSheet(items: [file.url])
            }

            Button(role: .destructive) { confirmingReset = true } label: {
                Image(systemName: "trash").font(.title2).frame(width: 44, height: 44)
            }
            .disabled(!model.hasPaint)
            .accessibilityLabel(lang.text("Clear picture"))
            .accessibilityIdentifier("history.reset")
            .confirmationDialog(lang.text("Start this picture again?"), isPresented: $confirmingReset, titleVisibility: .visible) {
                Button(lang.text("Start over"), role: .destructive) { model.reset() }
                Button(lang.text("Keep coloring"), role: .cancel) {}
            } message: {
                Text(lang.text("You can still bring it back with Undo."))
            }

            LanguageMenu()
        }
        .padding(.horizontal, 12)
    }
}

/// Parents' language switch (ADR 005). Kids-category rules will put this
/// behind the parental gate with the rest of settings in Phase 2.
struct LanguageMenu: View {
    @Environment(LanguageService.self) private var lang

    var body: some View {
        Menu {
            ForEach(LanguageService.Language.allCases) { option in
                Button {
                    lang.select(option)
                } label: {
                    if option == lang.language { Label(option.nativeName, systemImage: "checkmark") } else { Text(option.nativeName) }
                }
                .accessibilityIdentifier("language.\(option.rawValue)")
            }
        } label: {
            Image(systemName: "globe").font(.title2).frame(width: 44, height: 44)
        }
        .accessibilityLabel(lang.text("Language"))
        .accessibilityIdentifier("language.menu")
    }
}

struct SharedFile: Identifiable {
    let url: URL
    var id: URL { url }
}

/// The system share sheet; for a PDF it offers Print, Save to Files and sharing.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

struct ToolBar: View {
    @Binding var tool: ColoringModel.Tool
    @Binding var size: ColoringModel.BrushSize
    @Environment(LanguageService.self) private var lang

    var body: some View {
        HStack(spacing: 12) {
            ForEach(ColoringModel.Tool.allCases) { option in
                Button {
                    tool = option
                } label: {
                    Image(systemName: option == .brush ? "paintbrush.pointed.fill" : "eraser.fill")
                        .font(.title2)
                        .frame(width: 52, height: 44)
                        .background(tool == option ? Color.accentColor.opacity(0.2) : .clear, in: RoundedRectangle(cornerRadius: 12))
                }
                .accessibilityLabel(lang.text(option == .brush ? "Brush" : "Eraser"))
                .accessibilityAddTraits(tool == option ? .isSelected : [])
                .accessibilityIdentifier("tool.\(option.rawValue)")
            }
            Divider().frame(height: 28)
            ForEach(ColoringModel.BrushSize.allCases) { option in
                Button {
                    size = option
                } label: {
                    Circle()
                        .frame(width: option.rawValue * 0.9, height: option.rawValue * 0.9)
                        .frame(width: 44, height: 44)
                        .background(size == option ? Color.accentColor.opacity(0.2) : .clear, in: RoundedRectangle(cornerRadius: 12))
                }
                .accessibilityLabel(lang.text(option == .small ? "Small brush" : option == .medium ? "Medium brush" : "Large brush"))
                .accessibilityAddTraits(size == option ? .isSelected : [])
                .accessibilityIdentifier("size.\(String(describing: option))")
            }
        }
        .foregroundStyle(.primary)
        .padding(.top, 4)
    }
}

struct PaletteBar: View {
    @Binding var selected: RGBColor
    let language: String
    @Environment(LanguageService.self) private var lang
    @State private var custom: Color = .pink

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(Palette.colors) { swatch in
                    let isSelected = swatch.color == selected
                    Button {
                        selected = swatch.color
                    } label: {
                        Circle()
                            .fill(swatch.color.swiftUIColor)
                            .frame(width: 44, height: 44)
                            .overlay(Circle().strokeBorder(.black.opacity(isSelected ? 0.7 : 0.15), lineWidth: isSelected ? 3 : 1))
                            .scaleEffect(isSelected ? 1.1 : 1)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(language == "ar" ? swatch.arabicName : swatch.name)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    .accessibilityIdentifier("palette.\(swatch.id)")
                }
                ColorPicker(selection: $custom, supportsOpacity: false) {
                    Text(lang.text("Custom color"))
                }
                .labelsHidden()
                .frame(width: 44, height: 44)
                .accessibilityIdentifier("palette.custom")
                .onChange(of: custom) { _, color in
                    selected = RGBColor(color)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        // Palette order is the same in both languages.
        .environment(\.layoutDirection, .leftToRight)
        .animation(.easeOut(duration: 0.15), value: selected)
    }
}

#Preview {
    ColoringScreen(store: nil)
        .environment(LanguageService(override: .ar))
}
