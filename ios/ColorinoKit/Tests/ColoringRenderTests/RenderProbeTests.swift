#if canImport(CoreGraphics)
import ColoringCore
@testable import ColoringRender
import CoreGraphics
import Foundation
import SVGProfile
import Testing

enum Repo {
    static let root: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // ColoringRenderTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // ColorinoKit
        .deletingLastPathComponent() // ios
        .deletingLastPathComponent() // repository root

    static func data(_ path: String) throws -> Data {
        try Data(contentsOf: root.appendingPathComponent(path))
    }
}

/// An illustration loaded the way the app loads it, plus flattened
/// geometry the tests use to pick probe points far from any edge.
struct Loaded {
    let document: ProfileDocument
    let manifest: IllustrationManifest
    let scene: RenderScene
    let tester: HitTester
    let lineArt: [HitRegion]

    init(_ id: String) throws {
        let svg = try Repo.data("content/illustrations/\(id)/\(id).svg")
        manifest = try IllustrationManifest.decode(Repo.data("content/illustrations/\(id)/manifest.json"))
        document = try ProfileReader.read(svg)
        scene = RenderScene(document: document, defaultColors: manifest.defaultColors)
        tester = document.makeHitTester()
        lineArt = document.lineArt.map { HitRegion(id: "lineart", fillRule: $0.fillRule, subpaths: $0.subpaths) }
    }

    func inLineArt(_ p: Point) -> Bool {
        lineArt.contains { Polygons.contains($0.polygons, rule: $0.fillRule, p) }
    }

    /// Distance to the nearest edge of any region or line-art shape.
    func edgeDistance(_ p: Point) -> Double {
        (tester.regions + lineArt).map { Polygons.boundaryDistance($0.polygons, p) }.min() ?? .infinity
    }
}

struct Device: CustomTestStringConvertible, Sendable {
    let name: String
    let canvas: Size
    let view: ViewState
    var testDescription: String { name }

    static let all = [
        Device(name: "small phone 375x667", canvas: Size(width: 375, height: 667), view: .reset),
        Device(name: "large phone 430x932", canvas: Size(width: 430, height: 932), view: .reset),
        Device(name: "tablet 1024x1366", canvas: Size(width: 1024, height: 1366), view: .reset),
        Device(name: "phone zoom 2.5", canvas: Size(width: 360, height: 520), view: ViewState(zoom: 2.5, panX: -345, panY: -465)),
    ]
}

let mint = RGBColor(hex: "#A8E6CF")!
let lavender = RGBColor(hex: "#B9A7F5")!
let peach = RGBColor(hex: "#FFD3B6")!
let sun = RGBColor(hex: "#FFE38A")!
let berry = RGBColor(hex: "#E5577A")!

func close(_ a: RGBColor, _ b: RGBColor, tolerance: Int = 2) -> Bool {
    abs(Int(a.red) - Int(b.red)) <= tolerance && abs(Int(a.green) - Int(b.green)) <= tolerance
        && abs(Int(a.blue) - Int(b.blue)) <= tolerance
}

func segmentDistance(_ p: Point, _ a: Point, _ b: Point) -> Double {
    let dx = b.x - a.x, dy = b.y - a.y
    let t = max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / (dx * dx + dy * dy)))
    return hypot(p.x - (a.x + t * dx), p.y - (a.y + t * dy))
}

/// Pixel probes instead of reference images: every probe sits at least two
/// pixels from any edge, so anti-aliasing never decides the answer and the
/// expected color follows from the spec's paint order alone.
@Suite("Renderer pixel probes (dinosaur_001)")
struct RenderProbeTests {
    @Test(arguments: Device.all)
    func fillsAndLineArtFollowPaintOrder(_ device: Device) throws {
        let art = try Loaded("dinosaur_001")
        let state = ArtworkState(fills: ["body": mint, "head": lavender, "belly": peach, "tail": sun])
        let image = try #require(BitmapRenderer.image(art.scene, state: state, canvas: device.canvas, view: device.view))
        let pixels = try #require(PixelReader(image))
        let transform = ViewTransform(canvas: device.canvas, viewBox: art.document.viewBox)
        let margin = transform.svgLength(fromCanvas: 2.5, view: device.view)
        let ink = art.document.lineArt[0].fill

        var regionProbes = 0, lineProbes = 0, failures: [String] = []
        for y in stride(from: 0.0, through: device.canvas.height, by: 7) {
            for x in stride(from: 0.0, through: device.canvas.width, by: 7) {
                let p = transform.svgPoint(fromCanvas: Point(x: x, y: y), view: device.view)
                guard p.x > margin, p.y > margin, p.x < art.document.viewBox.width - margin,
                      p.y < art.document.viewBox.height - margin, art.edgeDistance(p) >= margin
                else { continue }
                let expected: RGBColor
                if art.inLineArt(p) {
                    expected = ink
                    lineProbes += 1
                } else {
                    let region = art.tester.exactRegion(at: p)
                    expected = region.map { state.fills[$0] ?? art.manifest.defaultColors[$0]! } ?? .white
                    regionProbes += 1
                }
                let got = try #require(pixels.color(x: Int(x), y: Int(y)))
                if !close(got, expected) { failures.append("(\(x),\(y)) svg \(p): got \(got), want \(expected)") }
            }
        }
        #expect(failures.isEmpty, "\(failures.prefix(10))")
        #expect(regionProbes > 500)
        // Line art is only a few units thick: at phone scales no pixel is 2.5 pt
        // inside it, so only the tablet must find line-art probes.
        if device.canvas.width >= 1000 { #expect(lineProbes > 0) }
    }

    @Test(arguments: Device.all)
    func strokesStayInsideTheirRegion(_ device: Device) throws {
        let art = try Loaded("dinosaur_001")
        // A wide brush stroke that starts in the body and runs out past the
        // tail and off the page, and an eraser stroke across it.
        let brushA = Point(x: 600, y: 950), brushB = Point(x: 20, y: 950)
        let eraserA = Point(x: 450, y: 880), eraserB = Point(x: 450, y: 1020)
        let brush = Stroke(tool: .brush, regionID: "body", color: berry, width: 60, points: [brushA.x, brushA.y, brushB.x, brushB.y])
        let eraser = Stroke(tool: .eraser, regionID: "body", color: nil, width: 30, points: [eraserA.x, eraserA.y, eraserB.x, eraserB.y])
        let state = ArtworkState(fills: ["body": mint, "tail": sun], strokes: [brush, eraser])
        let image = try #require(BitmapRenderer.image(art.scene, state: state, canvas: device.canvas, view: device.view))
        let pixels = try #require(PixelReader(image))
        let transform = ViewTransform(canvas: device.canvas, viewBox: art.document.viewBox)
        let margin = transform.svgLength(fromCanvas: 2.5, view: device.view)

        var inside = 0, outside = 0, failures: [String] = []
        for y in stride(from: 0.0, through: device.canvas.height, by: 3) {
            for x in stride(from: 0.0, through: device.canvas.width, by: 3) {
                let p = transform.svgPoint(fromCanvas: Point(x: x, y: y), view: device.view)
                let dBrush = segmentDistance(p, brushA, brushB), dEraser = segmentDistance(p, eraserA, eraserB)
                guard dBrush < 30 - margin, abs(dEraser - 15) >= margin, p.x > margin, p.y > margin,
                      art.edgeDistance(p) >= margin, !art.inLineArt(p)
                else { continue }
                let region = art.tester.exactRegion(at: p)
                let expected: RGBColor
                if region == "body" {
                    expected = dEraser < 15 ? mint : berry
                    inside += 1
                } else {
                    expected = region.map { state.fills[$0] ?? art.manifest.defaultColors[$0]! } ?? .white
                    outside += 1
                }
                guard let got = pixels.color(x: Int(x), y: Int(y)) else { continue }
                if !close(got, expected) { failures.append("(\(x),\(y)) svg \(p) in \(region ?? "-"): got \(got), want \(expected)") }
            }
        }
        #expect(failures.isEmpty, "\(failures.prefix(10))")
        #expect(inside > 0)
        if device.view.zoom == 1 { #expect(outside > 0) }
    }

    @Test func emptyArtworkIsWhiteWithLineArt() throws {
        let art = try Loaded("dinosaur_001")
        let image = try #require(BitmapRenderer.image(art.scene, state: .empty, canvas: Size(width: 300, height: 400)))
        let pixels = try #require(PixelReader(image))
        var dark = 0
        for y in 0 ..< pixels.height { for x in 0 ..< pixels.width where pixels.color(x: x, y: y)!.red < 128 { dark += 1 } }
        #expect(dark > 500, "line art should be visible")
    }
}

@Suite("Stroke geometry (spec/artwork-format-v1.md §3.4)")
struct StrokeGeometryTests {
    func elements(_ path: CGPath) -> [CGPathElementType] {
        var out: [CGPathElementType] = []
        path.applyWithBlock { out.append($0.pointee.type) }
        return out
    }

    @Test func twoPointsAreALine() {
        let s = Stroke(tool: .brush, regionID: "body", color: berry, width: 10, points: [0, 0, 10, 10])
        #expect(elements(ColoringRenderer.centerline(s)) == [.moveToPoint, .addLineToPoint])
    }

    @Test func morePointsUseMidpointQuadratics() {
        let s = Stroke(tool: .brush, regionID: "body", color: berry, width: 10, points: [0, 0, 10, 0, 20, 10, 30, 10])
        let path = ColoringRenderer.centerline(s)
        #expect(elements(path) == [.moveToPoint, .addQuadCurveToPoint, .addQuadCurveToPoint, .addLineToPoint])
        #expect(path.currentPoint == CGPoint(x: 30, y: 10))
    }
}

@Suite("Illustration manifest")
struct ManifestTests {
    @Test(arguments: ["dinosaur_001", "stress_001"])
    func manifestMatchesItsSVG(_ id: String) throws {
        let svg = try Repo.data("content/illustrations/\(id)/\(id).svg")
        let manifest = try IllustrationManifest.decode(Repo.data("content/illustrations/\(id)/manifest.json"))
        #expect(manifest.matches(svg: svg))
        #expect(manifest.matches(try ProfileReader.read(svg)))
        #expect(!manifest.matches(svg: svg + Data([0x20])))
        #expect(manifest.regions.allSatisfy { !$0.label.en.isEmpty && !$0.label.ar.isEmpty })
    }
}
#endif

#if canImport(CoreGraphics)
/// Live-frame rendering (M01 step 7): while a finger is down the app draws
/// a cached image of the page plus only what the stroke changes. These tests
/// check that the shortcut looks the same as a full render and stays fast.
@Suite("Live stroke frames")
struct LiveFrameTests {
    static func busyState(_ art: Loaded) -> ArtworkState {
        var state = ArtworkState(fills: ["body": mint, "head": lavender, "belly": peach, "tail": sun])
        var seed: UInt64 = 42
        func next() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double(seed >> 11) / Double(UInt64(1) << 53)
        }
        let regions = art.document.regionIDs
        for i in 0 ..< 40 {
            var points: [Double] = []
            var x = 200 + next() * 800, y = 300 + next() * 1000
            for _ in 0 ..< 300 {
                x += (next() - 0.5) * 12
                y += (next() - 0.5) * 12
                points += [x, y]
            }
            state.strokes.append(Stroke(tool: i % 5 == 0 ? .eraser : .brush, regionID: regions[i % regions.count],
                                        color: i % 5 == 0 ? nil : berry, width: 20, points: points))
        }
        return state
    }

    /// A long live stroke in the body that runs under the belly, spots and head.
    static let live: Stroke = {
        var points: [Double] = []
        for step in 0 ... 500 {
            let t = Double(step) / 500
            let x: Double = 380 + 480 * t
            let y: Double = 980 - 330 * t + 60 * sin(t * 18)
            points.append(x)
            points.append(y)
        }
        return Stroke(id: "live", tool: .brush, regionID: "body", color: lavender, width: 40, points: points)
    }()

    /// Replays the live stroke point by point onto the page the way the app
    /// does, returning the final image and the time of each increment.
    static func replay(art: Loaded, state: ArtworkState, canvas: Size, scale: Double) throws -> (CGImage, [Double]) {
        let base = try #require(BitmapRenderer.image(art.scene, state: state, canvas: canvas, scale: scale))
        let context = try #require(BitmapRenderer.makeContext(canvas: canvas, view: .reset, viewBox: art.document.viewBox, scale: scale))
        context.saveGState()
        context.concatenate(context.ctm.inverted())
        context.draw(base, in: CGRect(x: 0, y: 0, width: base.width, height: base.height))
        context.restoreGState()

        let clock = ContinuousClock()
        var times: [Double] = []
        let n = live.points.count / 2
        for k in 1 ... n {
            var partial = live
            partial.points = Array(live.points[0 ..< 2 * k])
            let d = clock.measure {
                ColoringRenderer.drawLive(partial, scene: art.scene, state: state,
                                          area: ColoringRenderer.recentArea(of: partial, lastPoints: 4), in: context)
            }
            times.append(Double(d.components.seconds) * 1000 + Double(d.components.attoseconds) / 1e15)
        }
        return (try #require(context.makeImage()), times)
    }

    @Test func liveFrameMatchesFullRender() throws {
        let art = try Loaded("dinosaur_001")
        let state = Self.busyState(art)
        let canvas = Size(width: 390, height: 844)
        let (image, _) = try Self.replay(art: art, state: state, canvas: canvas, scale: 2)
        let fast = try #require(PixelReader(image))
        var full = state
        full.strokes.append(Self.live)
        let reference = try #require(PixelReader(BitmapRenderer.image(art.scene, state: full, canvas: canvas, scale: 2)!))

        var different = 0
        var minX = Int.max, minY = Int.max, maxX = 0, maxY = 0
        var samples: [String] = []
        for y in 0 ..< fast.height {
            for x in 0 ..< fast.width where !close(fast.color(x: x, y: y)!, reference.color(x: x, y: y)!, tolerance: 24) {
                different += 1
                minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
                if different % 500 == 1 { samples.append("(\(x),\(y)) fast \(fast.color(x: x, y: y)!) ref \(reference.color(x: x, y: y)!)") }
            }
        }
        let share = Double(different) / Double(fast.width * fast.height)
        print("live replay diff: \(different) px, box x \(minX)...\(maxX) y \(minY)...\(maxY); samples \(samples.prefix(12))")
        #expect(share < 0.002, "\(different) pixels differ")
    }

    @Test func liveDiagnostics() throws {
        let art = try Loaded("dinosaur_001")
        let state = Self.busyState(art)
        let canvas = Size(width: 390, height: 844)
        let base = try #require(BitmapRenderer.image(art.scene, state: state, canvas: canvas, scale: 2))
        var full = state
        full.strokes.append(Self.live)
        let reference = try #require(PixelReader(BitmapRenderer.image(art.scene, state: full, canvas: canvas, scale: 2)!))

        func onBase(_ body: (CGContext) -> Void) throws -> PixelReader {
            let context = try #require(BitmapRenderer.makeContext(canvas: canvas, view: .reset, viewBox: art.document.viewBox, scale: 2))
            context.saveGState()
            context.concatenate(context.ctm.inverted())
            context.draw(base, in: CGRect(x: 0, y: 0, width: base.width, height: base.height))
            context.restoreGState()
            body(context)
            return try #require(PixelReader(context.makeImage()!))
        }
        func count(_ r: PixelReader) -> Int {
            var n = 0
            for y in 0 ..< r.height { for x in 0 ..< r.width where !close(r.color(x: x, y: y)!, reference.color(x: x, y: y)!, tolerance: 24) { n += 1 } }
            return n
        }
        let redraw = try onBase { ColoringRenderer.draw(art.scene, state: full, in: $0) }
        let once = try onBase { ColoringRenderer.drawLive(Self.live, scene: art.scene, state: state, in: $0) }
        let noClip = try onBase { ctx in
            for region in art.scene.regions {
                var strokes = state.strokes.filter { $0.regionID == region.id }
                if region.id == "body" { strokes.append(Self.live) }
                ColoringRenderer.drawRegion(region, fill: state.fills[region.id] ?? region.defaultColor, strokes: strokes, in: ctx)
            }
            for line in art.scene.lineArt { ColoringRenderer.drawLineArt(line, in: ctx) }
        }
        let baseReader = try #require(PixelReader(base))
        print("diag: full redraw over base \(count(redraw)), drawLive once \(count(once)), regions without white or clip \(count(noClip)), base alone \(count(baseReader))")
        for (x, y) in [(323, 866), (410, 812), (437, 802)] {
            print("diag px (\(x),\(y)): ref \(reference.color(x: x, y: y)!) base \(baseReader.color(x: x, y: y)!) once \(once.color(x: x, y: y)!) redraw \(redraw.color(x: x, y: y)!) noClip \(noClip.color(x: x, y: y)!)")
        }
    }

    @Test func liveFrameIsFastEnough() throws {
        let art = try Loaded("dinosaur_001")
        let state = Self.busyState(art)
        let canvas = Size(width: 390, height: 844)
        let clock = ContinuousClock()
        let full = clock.measure { _ = BitmapRenderer.image(art.scene, state: state, canvas: canvas, scale: 3) }
        let (_, times) = try Self.replay(art: art, state: state, canvas: canvas, scale: 3)
        let sorted = times.sorted()
        let median = sorted[sorted.count / 2], p95 = sorted[sorted.count * 95 / 100]
        print("390x844 @3x, 40 strokes x 300 points: full render \(full), live increment median \(median) ms, p95 \(p95) ms")
        // CI runners are slower and busier than devices: this guards against
        // regressions at a 60 fps median and 30 fps p95. The real 60 fps
        // check is done on device.
        #expect(median < 16, "median \(median) ms")
        #expect(p95 < 33, "p95 \(p95) ms")
    }
}
#endif
