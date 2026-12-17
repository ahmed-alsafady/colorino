import ColoringCore
import ColoringRender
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

    private(set) var session = ColoringSession()
    var selectedColor: RGBColor = Palette.colors[0].color
    var view = ViewState.reset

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

    /// Tap with the fill tool: hit-test with the 12 pt fallback, then fill.
    func tap(at location: CGPoint, canvas: CGSize) {
        let t = transform(canvas: canvas)
        let p = t.svgPoint(fromCanvas: Point(x: location.x, y: location.y), view: view)
        guard let region = hitTester.region(at: p, tolerance: t.tapTolerance(view)) else { return }
        fill(region)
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
