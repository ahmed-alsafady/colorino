import ArtworkStorage
import ColoringCore
import ColoringRender
import CoreGraphics
import Foundation
import Observation
import SVGProfile

/// State of one coloring page: the illustration, the child's edits and the
/// chosen color. Views call its intents; all edits go through ColoringSession.
@MainActor
@Observable
final class ColoringModel {
    enum LoadError: Error, CustomStringConvertible {
        case missingFile(String)
        case invalidSVG([ProfileIssue])
        case manifestMismatch(String)

        var description: String {
            switch self {
            case let .missingFile(name): "Missing bundled file \(name)"
            case let .invalidSVG(issues): "Invalid illustration: \(issues.map(\.description).joined(separator: "; "))"
            case let .manifestMismatch(id): "Manifest does not match the SVG for \(id)"
            }
        }
    }

    let document: ProfileDocument
    let manifest: IllustrationManifest
    let scene: RenderScene
    let hitTester: HitTester
    /// Where VoiceOver and UI tests touch each region, in SVG units.
    let labelPoints: [String: Point]

    enum Tool: String, CaseIterable, Identifiable {
        case brush, eraser
        var id: String { rawValue }
    }

    /// Provisional brush sizes in screen points (spec §3.2).
    enum BrushSize: Double, CaseIterable, Identifiable {
        case small = 8, medium = 16, large = 28
        var id: Double { rawValue }
    }

    /// Gesture thresholds (spec/svg-profile-v1.md §9).
    static let tapMaxDuration: TimeInterval = 0.3
    static let tapMaxMovement: CGFloat = 10
    /// A second finger within this time of touch-down discards the stroke.
    static let strokeCancelWindow: TimeInterval = 0.25

    private(set) var session: ColoringSession

    // MARK: Saving (spec/artwork-format-v1.md §6)

    static let autosaveDelay: Duration = .seconds(1)
    private let store: ArtworkStore?
    /// The saved record: everything the session does not edit (ids, dates,
    /// orphaned data, unknown fields) is kept as read.
    @ObservationIgnored private var artwork: Artwork
    @ObservationIgnored private var pendingSave: Task<Void, Never>?
    @ObservationIgnored private var lastWrite: Task<Void, Never>?
    @ObservationIgnored private var dirty = false
    private(set) var saveProblem: String?

    /// Call after every change: saves one second after the last change, or
    /// right away for undo and redo.
    private func edited(immediately: Bool = false) {
        dirty = true
        pendingSave?.cancel()
        if immediately {
            saveNow()
            return
        }
        pendingSave = Task { [weak self] in
            try? await Task.sleep(for: Self.autosaveDelay)
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    /// Writes the current state now (leaving the screen, going to the background).
    func saveNow() {
        pendingSave?.cancel()
        guard dirty, let store else { return }
        dirty = false
        artwork.fills = session.state.fills
        artwork.strokes = session.state.strokes
        artwork.updatedAt = Timestamp.string(from: Date())
        let snapshot = artwork
        let previous = lastWrite
        lastWrite = Task { [weak self] in
            await previous?.value
            do {
                try await store.save(snapshot)
            } catch {
                self?.saveProblem = String(describing: error)
            }
        }
    }

    /// Waits for every started write to finish.
    func flush() async {
        saveNow()
        await lastWrite?.value
    }
    var selectedColor: RGBColor = Palette.colors[0].color
    var tool: Tool = .brush
    var brushSize: BrushSize = .medium
    var view = ViewState.reset
    /// The stroke being drawn, shown live and clipped like a stored one.
    private(set) var capture: StrokeCapture?

    @ObservationIgnored private var touchStart: (point: CGPoint, time: TimeInterval)?
    @ObservationIgnored private var touchRegion: String?
    @ObservationIgnored private var dragging = false
    @ObservationIgnored private var lastPinch: (centroid: CGPoint, spread: CGFloat)?
    private(set) var isPinching = false

    /// The page as a bitmap. It is rendered in full when the artwork, view
    /// or canvas changes; while a finger moves, only the area around the
    /// newest points is repainted into it (ColoringRenderer.drawLive), so a
    /// touch costs little however busy the page is.
    struct PageKey: Equatable {
        var state: ArtworkState
        var view: ViewState
        var size: CGSize
        var scale: CGFloat
    }

    struct PageImage {
        let image: CGImage
        let view: ViewState
        let size: CGSize
        let scale: CGFloat
    }

    @ObservationIgnored private var page: (context: CGContext, key: PageKey)?
    @ObservationIgnored private var pageImageCache: CGImage?
    /// Bumped whenever the page bitmap changes, so views redraw.
    private(set) var pageRevision = 0

    func pageImage(size: CGSize, scale: CGFloat) -> PageImage? {
        _ = pageRevision
        let key = PageKey(state: session.state, view: view, size: size, scale: scale)
        if let page, let image = pageImageCache {
            var unmoved = page.key
            unmoved.view = view
            // While pinching, reuse the last image moved into place; re-render when the fingers lift.
            if page.key == key || (isPinching && unmoved == key) {
                return PageImage(image: image, view: page.key.view, size: size, scale: scale)
            }
        }
        guard size.width > 0, size.height > 0,
              let context = BitmapRenderer.makeContext(canvas: Size(width: size.width, height: size.height),
                                                       view: view, viewBox: document.viewBox, scale: scale)
        else { return nil }
        ColoringRenderer.draw(scene, state: session.state, in: context)
        page = (context, key)
        pageImageCache = context.makeImage()
        return pageImageCache.map { PageImage(image: $0, view: view, size: size, scale: scale) }
    }

    /// Paints the newest part of the stroke in progress into the page.
    private func drawLiveIncrement(newPoints: Int) {
        guard let capture, let page, page.key.state == session.state, page.key.view == view else { return }
        let live = capture.live
        ColoringRenderer.drawLive(live, scene: scene, state: session.state,
                                  area: ColoringRenderer.recentArea(of: live, lastPoints: newPoints + 3), in: page.context)
        pageImageCache = page.context.makeImage()
        pageRevision += 1
    }

    /// The page shows a stroke that was not kept: render it again.
    private func discardLivePaint() {
        page = nil
        pageRevision += 1
    }

    init(document: ProfileDocument, manifest: IllustrationManifest, artwork: Artwork? = nil, store: ArtworkStore? = nil) {
        self.document = document
        self.manifest = manifest
        self.store = store
        let now = Timestamp.string(from: Date())
        let restored = artwork ?? Artwork(
            illustrationID: manifest.illustrationID, illustrationVersion: manifest.version,
            viewBox: [0, 0, document.viewBox.width, document.viewBox.height], createdAt: now, updatedAt: now
        )
        self.artwork = restored
        session = ColoringSession(state: ArtworkState(fills: restored.fills, strokes: restored.strokes))
        scene = RenderScene(document: document, defaultColors: manifest.defaultColors)
        hitTester = document.makeHitTester()
        var points: [String: Point] = [:]
        for id in document.regionIDs { points[id] = hitTester.labelPoint(for: id) }
        labelPoints = points
    }

    /// Loads a bundled illustration (Milestone 01 ships them inside the app).
    /// Opens an illustration and restores its most recent artwork, reconciled
    /// with the installed version (spec/artwork-format-v1.md §5).
    static func open(_ id: String, store: ArtworkStore?, bundle: Bundle = .main) async throws -> ColoringModel {
        let blank = try load(id, bundle: bundle)
        guard let store, let saved = await store.latest(for: id) else {
            return ColoringModel(document: blank.document, manifest: blank.manifest, store: store)
        }
        let installed = InstalledIllustration(
            illustrationID: blank.manifest.illustrationID, version: blank.manifest.version,
            viewBox: [0, 0, blank.document.viewBox.width, blank.document.viewBox.height],
            regionIDs: blank.document.regionIDs, geometryCompatibleWith: blank.manifest.geometryCompatibleWith
        )
        let artwork = (try? ArtworkReconciler.reconcile(saved.artwork, with: installed)) ?? saved.artwork
        return ColoringModel(document: blank.document, manifest: blank.manifest, artwork: artwork, store: store)
    }

    static func load(_ id: String, bundle: Bundle = .main) throws -> ColoringModel {
        guard let root = bundle.resourceURL?.appendingPathComponent("illustrations/\(id)") else {
            throw LoadError.missingFile(id)
        }
        let manifestURL = root.appendingPathComponent("manifest.json")
        guard let manifestData = try? Data(contentsOf: manifestURL) else { throw LoadError.missingFile("\(id)/manifest.json") }
        let manifest = try IllustrationManifest.decode(manifestData)
        guard let svg = try? Data(contentsOf: root.appendingPathComponent(manifest.svgFile)) else {
            throw LoadError.missingFile("\(id)/\(manifest.svgFile)")
        }
        guard manifest.matches(svg: svg) else { throw LoadError.manifestMismatch(id) }
        let document: ProfileDocument
        do {
            document = try ProfileReader.read(svg)
        } catch let ProfileReader.ReadError.invalid(issues) {
            throw LoadError.invalidSVG(issues)
        }
        guard manifest.matches(document) else { throw LoadError.manifestMismatch(id) }
        return ColoringModel(document: document, manifest: manifest)
    }

    func transform(canvas: CGSize) -> ViewTransform {
        ViewTransform(canvas: Size(width: canvas.width, height: canvas.height), viewBox: document.viewBox)
    }

    private func svgPoint(_ location: CGPoint, canvas: CGSize) -> Point {
        transform(canvas: canvas).svgPoint(fromCanvas: Point(x: location.x, y: location.y), view: view)
    }

    /// Hit-test with the 12 pt nearest-edge fallback.
    func region(at location: CGPoint, canvas: CGSize) -> String? {
        let t = transform(canvas: canvas)
        return hitTester.region(at: svgPoint(location, canvas: canvas), tolerance: t.tapTolerance(view))
    }

    /// The active tool's tap action: fill, or clear the fill with the eraser.
    func tap(at location: CGPoint, canvas: CGSize) {
        guard let region = region(at: location, canvas: canvas) else { return }
        switch tool {
        case .brush: fill(region)
        case .eraser: if session.clearFill(region: region) { edited() }
        }
    }

    // MARK: One finger

    func touchBegan(at location: CGPoint, time: TimeInterval, canvas: CGSize) {
        touchStart = (location, time)
        touchRegion = region(at: location, canvas: canvas)
        dragging = false
        capture = nil
    }

    func touchMoved(to locations: [CGPoint], canvas: CGSize) {
        guard let start = touchStart, let last = locations.last else { return }
        if !dragging {
            guard hypot(last.x - start.point.x, last.y - start.point.y) >= Self.tapMaxMovement else { return }
            dragging = true
            beginStroke(at: start.point, canvas: canvas)
        }
        guard var current = capture else { return }
        var added = 0
        for location in locations {
            if let full = current.append(svgPoint(location, canvas: canvas)) {
                session.add(full)
                edited()
                added = 0
            }
            added += 1
        }
        capture = current
        drawLiveIncrement(newPoints: added)
    }

    func touchEnded(at location: CGPoint, time: TimeInterval, canvas: CGSize) {
        defer { resetTouch() }
        guard let start = touchStart else { return }
        if dragging {
            if let capture {
                session.add(capture.finish())
                edited()
            }
        } else if time - start.time < Self.tapMaxDuration {
            tap(at: start.point, canvas: canvas)
        } else {
            // A long press without moving leaves a single dot.
            beginStroke(at: start.point, canvas: canvas)
            if let capture {
                session.add(capture.finish())
                edited()
            }
        }
    }

    func touchCancelled() {
        if capture != nil { discardLivePaint() }
        resetTouch()
    }

    private func beginStroke(at location: CGPoint, canvas: CGSize) {
        guard let region = touchRegion else { return }
        let width = transform(canvas: canvas).svgLength(fromCanvas: brushSize.rawValue, view: view)
        capture = StrokeCapture(
            tool: tool == .brush ? .brush : .eraser, regionID: region,
            color: selectedColor, width: width, start: svgPoint(location, canvas: canvas)
        )
    }

    private func resetTouch() {
        touchStart = nil
        touchRegion = nil
        dragging = false
        capture = nil
    }

    // MARK: Two fingers

    /// A second finger: keep a stroke that was well under way, drop one that
    /// has only just begun (spec/svg-profile-v1.md §9), then pinch and pan.
    func twoFingerBegan(centroid: CGPoint, spread: CGFloat, now: TimeInterval = ProcessInfo.processInfo.systemUptime) {
        if let start = touchStart, let capture {
            if now - start.time >= Self.strokeCancelWindow {
                session.add(capture.finish())
                edited()
            } else {
                discardLivePaint()
            }
        }
        resetTouch()
        lastPinch = (centroid, spread)
        isPinching = true
    }

    func twoFingerEnded() {
        lastPinch = nil
        isPinching = false
    }

    func twoFingerChanged(centroid: CGPoint, spread: CGFloat, canvas: CGSize) {
        guard let last = lastPinch else {
            lastPinch = (centroid, spread)
            return
        }
        let t = transform(canvas: canvas)
        var next = t.pinch(view, factor: spread / last.spread, anchor: Point(x: centroid.x, y: centroid.y))
        next = t.pan(next, dx: centroid.x - last.centroid.x, dy: centroid.y - last.centroid.y)
        view = next
        lastPinch = (centroid, spread)
    }

    // MARK: Export (spec/artwork-format-v1.md §7)

    /// Writes a vector PDF of the page to a temporary file for sharing or printing.
    func exportPDF(_ mode: PDFExporter.Mode, language: String) -> URL? {
        let title = manifest.title.text(for: language)
        guard let data = PDFExporter.data(scene, state: session.state, mode: mode, title: title) else { return nil }
        let name = mode == .blank ? "\(title) (blank).pdf" : "\(title).pdf"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name.replacingOccurrences(of: "/", with: "-"))
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    // MARK: History

    var canUndo: Bool { session.canUndo }
    var canRedo: Bool { session.canRedo }
    var hasPaint: Bool { session.state != .empty }

    func undo() {
        guard capture == nil else { return }
        if session.undo() { edited(immediately: true) }
    }

    func redo() {
        guard capture == nil else { return }
        if session.redo() { edited(immediately: true) }
    }

    /// Clears the whole page; one undo brings everything back.
    func reset() {
        guard capture == nil else { return }
        if session.reset() { edited() }
    }

    func fill(_ region: String) {
        if session.fill(region: region, with: selectedColor) { edited() }
    }

    func fillColor(of region: String) -> RGBColor? {
        session.state.fills[region]
    }

    func label(of region: String, language: String) -> String {
        manifest.regions.first { $0.id == region }?.label.text(for: language) ?? region
    }
}
