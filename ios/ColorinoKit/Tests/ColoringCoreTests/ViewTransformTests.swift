import Testing
@testable import ColoringCore

@Suite("View transform fixture (spec/fixtures/transform)")
struct ViewTransformTests {
    static let data = try! Fixtures.json("transform/view_transform.json").objectValue!

    static func size(_ v: JSONValue?) -> Size {
        let o = v!.objectValue!
        return Size(width: o["width"]!.numberValue!, height: o["height"]!.numberValue!)
    }

    static func view(_ v: JSONValue?) -> ViewState {
        let o = v!.objectValue!
        return ViewState(zoom: o["zoom"]!.numberValue!, panX: o["panX"]!.numberValue!, panY: o["panY"]!.numberValue!)
    }

    static func close(_ a: Double, _ b: Double, _ label: String = "") {
        #expect(abs(a - b) < 1e-6, "\(label): \(a) vs \(b)")
    }

    @Test func fit() {
        for item in Self.data["fit"]!.arrayValue! {
            let o = item.objectValue!
            let t = ViewTransform(canvas: Self.size(o["canvas"]), viewBox: Self.size(o["view_box"]))
            let e = o["expected"]!.objectValue!
            Self.close(t.fitScale, e["scale"]!.numberValue!, "scale")
            Self.close(t.fitOffsetX, e["offset_x"]!.numberValue!, "offset_x")
            Self.close(t.fitOffsetY, e["offset_y"]!.numberValue!, "offset_y")
        }
    }

    @Test func matrices() {
        for item in Self.data["matrix"]!.arrayValue! {
            let o = item.objectValue!
            let t = ViewTransform(canvas: Self.size(o["canvas"]), viewBox: Self.size(o["view_box"]))
            let expected = o["expected_matrix"]!.arrayValue!.map { $0.numberValue! }
            for (got, want) in zip(t.matrix(Self.view(o["view"])).values, expected) {
                Self.close(got, want, o["id"]!.stringValue!)
            }
        }
    }

    @Test func pinches() {
        for item in Self.data["pinch"]!.arrayValue! {
            let o = item.objectValue!
            let t = ViewTransform(canvas: Self.size(o["canvas"]), viewBox: Self.size(o["view_box"]))
            let anchor = o["anchor"]!.arrayValue!.map { $0.numberValue! }
            let v = t.pinch(Self.view(o["start"]), factor: o["factor"]!.numberValue!, anchor: Point(x: anchor[0], y: anchor[1]))
            let e = Self.view(o["expected"])
            let id = o["id"]!.stringValue!
            Self.close(v.zoom, e.zoom, id)
            Self.close(v.panX, e.panX, id)
            Self.close(v.panY, e.panY, id)
        }
    }

    @Test func clamps() {
        for item in Self.data["clamp"]!.arrayValue! {
            let o = item.objectValue!
            let t = ViewTransform(canvas: Self.size(o["canvas"]), viewBox: Self.size(o["view_box"]))
            let v = t.clampPan(Self.view(o["view"]))
            let e = Self.view(o["expected"])
            Self.close(v.panX, e.panX, o["id"]!.stringValue!)
            Self.close(v.panY, e.panY, o["id"]!.stringValue!)
        }
    }

    @Test func inverseRoundTrip() {
        let t = ViewTransform(canvas: Size(width: 360, height: 520), viewBox: Size(width: 1200, height: 1600))
        for view in [ViewState(), ViewState(zoom: 3.7, panX: -512.25, panY: -800.5), ViewState(zoom: 6, panX: -1620, panY: -2280)] {
            for p in [Point(x: 0, y: 0), Point(x: 1200, y: 1600), Point(x: 333.3, y: 1234.5)] {
                let back = t.svgPoint(fromCanvas: t.canvasPoint(fromSVG: p, view: view), view: view)
                Self.close(back.x, p.x)
                Self.close(back.y, p.y)
            }
        }
    }

    @Test func toleranceShrinksWithZoom() {
        let t = ViewTransform(canvas: Size(width: 360, height: 520), viewBox: Size(width: 1200, height: 1600))
        Self.close(t.tapTolerance(ViewState()), 40)
        Self.close(t.tapTolerance(ViewState(zoom: 2.5)), 16)
    }
}

@Suite("Geometry")
struct GeometryTests {
    @Test func nonzeroAndEvenodd() {
        func square(_ o: Double, _ s: Double) -> [Point] {
            [Point(x: o, y: o), Point(x: o + s, y: o), Point(x: o + s, y: o + s), Point(x: o, y: o + s)]
        }
        let polys = [square(0, 10), square(2, 6)]
        #expect(Polygons.contains(polys, rule: .nonzero, Point(x: 5, y: 5)))
        #expect(!Polygons.contains(polys, rule: .evenodd, Point(x: 5, y: 5)))
    }

    @Test func circleFlattensWithinTolerance() {
        let k = 0.5522847498 * 100
        let circle = Subpath(start: Point(x: 100, y: 0), segments: [
            .cubic(control1: Point(x: 100, y: k), control2: Point(x: k, y: 100), to: Point(x: 0, y: 100)),
            .cubic(control1: Point(x: -k, y: 100), control2: Point(x: -100, y: k), to: Point(x: -100, y: 0)),
            .cubic(control1: Point(x: -100, y: -k), control2: Point(x: -k, y: -100), to: Point(x: 0, y: -100)),
            .cubic(control1: Point(x: k, y: -100), control2: Point(x: 100, y: -k), to: Point(x: 100, y: 0)),
        ])
        let polygon = Flattener.polygon(circle)
        for p in polygon { #expect(abs((p.x * p.x + p.y * p.y).squareRoot() - 100) < 0.1) }
        let tester = HitTester(regions: [HitRegion(id: "disc", fillRule: .nonzero, subpaths: [circle])])
        #expect(tester.exactRegion(at: Point(x: 0, y: 0)) == "disc")
        #expect(tester.exactRegion(at: Point(x: 99, y: 99)) == nil)
        #expect(tester.region(at: Point(x: 0, y: 105), tolerance: 6) == "disc")
        #expect(tester.region(at: Point(x: 0, y: 105), tolerance: 4) == nil)
    }
}

@Suite("Region label points")
struct LabelPointTests {
    @Test func labelPointShowsItsRegionAwayFromEdges() throws {
        // A square with a smaller square drawn over its middle.
        func square(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) -> Subpath {
            Subpath(start: Point(x: x0, y: y0), segments: [
                .line(to: Point(x: x1, y: y0)), .line(to: Point(x: x1, y: y1)), .line(to: Point(x: x0, y: y1)),
            ])
        }
        let tester = HitTester(regions: [
            HitRegion(id: "big", fillRule: .nonzero, subpaths: [square(0, 0, 100, 100)]),
            HitRegion(id: "eye", fillRule: .nonzero, subpaths: [square(40, 40, 60, 60)]),
        ])
        let eye = try #require(tester.labelPoint(for: "eye"))
        #expect(tester.exactRegion(at: eye) == "eye")
        #expect(abs(eye.x - 50) < 4 && abs(eye.y - 50) < 4)
        let big = try #require(tester.labelPoint(for: "big"))
        #expect(tester.exactRegion(at: big) == "big")
        #expect(Polygons.boundaryDistance(tester.regions[1].polygons, big) > 10)
        #expect(tester.labelPoint(for: "missing") == nil)
    }
}
