import ColoringCore
import ColoringRender
import SwiftUI

/// Milestone 01 coloring screen: the page, tap-to-fill and the palette.
/// Brush, eraser, undo and export controls arrive in steps 7 to 10.
struct ColoringScreen: View {
    @State private var model: ColoringModel?
    @State private var loadError: String?
    private let illustrationID: String

    init(illustrationID: String = "dinosaur_001") {
        self.illustrationID = illustrationID
    }

    var body: some View {
        Group {
            if let model {
                ColoringPage(model: model)
            } else if let loadError {
                ContentUnavailableView("Can't open this picture", systemImage: "exclamationmark.triangle", description: Text(loadError))
            } else {
                ProgressView()
            }
        }
        .task {
            guard model == nil else { return }
            do {
                model = try ColoringModel.load(illustrationID)
            } catch {
                loadError = String(describing: error)
            }
        }
    }
}

struct ColoringPage: View {
    @Bindable var model: ColoringModel
    private let language = Locale.current.language.languageCode?.identifier ?? "en"

    var body: some View {
        VStack(spacing: 0) {
            Text(model.manifest.title.text(for: language))
                .font(.title2.bold())
                .padding(.top, 8)
            ColoringCanvas(model: model, language: language)
                .padding(12)
            PaletteBar(selected: $model.selectedColor, language: language)
        }
        .background(Color(red: 0.97, green: 0.96, blue: 0.99))
    }
}

struct ColoringCanvas: View {
    let model: ColoringModel
    let language: String

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let state = model.session.state
            let view = model.view
            let scene = model.scene
            ZStack(alignment: .topLeading) {
                Canvas { context, canvasSize in
                    context.withCGContext { cg in
                        cg.concatenate(ColoringRenderer.transform(
                            canvas: Size(width: canvasSize.width, height: canvasSize.height),
                            viewBox: scene.viewBox, view: view
                        ))
                        ColoringRenderer.draw(scene, state: state, in: cg)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .local) { location in
                    model.tap(at: location, canvas: size)
                }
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
    let action: () -> Void

    var body: some View {
        Color.clear
            .frame(width: 24, height: 24)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityValue(fill.map { $0.hex } ?? "not colored")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
    }
}

struct PaletteBar: View {
    @Binding var selected: RGBColor
    let language: String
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
                    Text("Custom color")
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
        .animation(.easeOut(duration: 0.15), value: selected)
    }
}

#Preview {
    ColoringScreen()
}
