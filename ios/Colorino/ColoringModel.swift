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

    private(set) var session = ColoringSession()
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

    init(document: ProfileDocument, manifest: IllustrationManifest) {
        self.document = document
        self.manifest = manifest
        scene = RenderScene(document: document, defaultColors: manifest.defaultColors)
        hitTester = document.makeHitTester()
        var points: [String: Point] = [:]
        for id in document.regionIDs { points[id] = hitTester.labelPoint(for: id) }
        labelPoints = points
    }

    /// Loads a bundled illustration (Milestone 01 ships them inside the app).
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
        case .eraser: session.clearFill(region: region)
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
            if let capture { session.add(capture.finish()) }
        } else if time - start.time < Self.tapMaxDuration {
            tap(at: start.point, canvas: canvas)
        } else {
            // A long press without moving leaves a single dot.
            beginStroke(at: start.point, canvas: canvas)
            if let capture { session.add(capture.finish()) }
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

    // MARK: History

    var canUndo: Bool { session.canUndo }
    var canRedo: Bool { session.canRedo }
    var hasPaint: Bool { session.state != .empty }

    func undo() {
        guard capture == nil else { return }
        session.undo()
    }

    func redo() {
        guard capture == nil else { return }
        session.redo()
    }

    /// Clears the whole page; one undo brings everything back.
    func reset() {
        guard capture == nil else { return }
        session.reset()
    }

    func fill(_ region: String) {
        session.fill(region: region, with: selectedColor)
    }

    func fillColor(of region: String) -> RGBColor? {
        session.state.fills[region]
    }

    func label(of region: String, language: String) -> String {
        manifest.regions.first { $0.id == region }?.label.text(for: language) ?? region
    }
}
