import Testing
@testable import ColoringCore

@Suite("Stroke finishing fixture (spec/fixtures/strokes)")
struct StrokeFinishingTests {
    static let data = try! Fixtures.json("strokes/finish.json").objectValue!

    static func numbers(_ v: JSONValue?) -> [Double] {
        v!.arrayValue!.map { $0.numberValue! }
    }

    @Test func finishCasesMatchExactly() {
        for item in Self.data["finish"]!.arrayValue! {
            let o = item.objectValue!
            let got = StrokeFinishing.finish(Self.numbers(o["raw"]))
            #expect(got == Self.numbers(o["expected"]), "\(o["id"]!.stringValue!)")
        }
    }

    @Test func longDragsSplitWhereTheReferenceSplits() {
        for item in Self.data["chunks"]!.arrayValue! {
            let o = item.objectValue!
            let id = o["id"]!.stringValue!
            let raw = Self.numbers(o["raw"])
            let expected = o["expected_chunks"]!.arrayValue!.map { $0.objectValue! }

            var capture = StrokeCapture(tool: .brush, regionID: "body", color: .white, width: 10, start: Point(x: raw[0], y: raw[1]))
            var strokes: [Stroke] = []
            var i = 2
            while i < raw.count {
                if let done = capture.append(Point(x: raw[i], y: raw[i + 1])) { strokes.append(done) }
                i += 2
            }
            if capture.pointCount > 1 || strokes.isEmpty { strokes.append(capture.finish()) }

            #expect(strokes.count == expected.count, "\(id)")
            for (stroke, e) in zip(strokes, expected) {
                let first = e["first_index"]!.intValue!, last = e["last_index"]!.intValue!
                let chunk = Array(raw[(2 * first) ... (2 * last + 1)])
                #expect(stroke.points == StrokeFinishing.finish(chunk), "\(id) chunk from \(first)")
                #expect(e["length"]!.intValue! <= Stroke.maxPoints)
            }
        }
    }
}

@Suite("Stroke capture")
struct StrokeCaptureTests {
    @Test func eraserNeverCarriesAColor() {
        let c = StrokeCapture(tool: .eraser, regionID: "body", color: .white, width: 20, start: Point(x: 1, y: 2))
        #expect(c.finish().color == nil)
        #expect(c.finish().tool == .eraser)
    }

    @Test func regionIsFixedAtTouchDown() {
        var c = StrokeCapture(tool: .brush, regionID: "body", color: .white, width: 20, start: Point(x: 1, y: 2))
        _ = c.append(Point(x: 900, y: 900))
        #expect(c.finish().regionID == "body")
        #expect(c.live.points == [1, 2, 900, 900])
    }

    @Test func roundingHalvesAwayFromZero() {
        #expect(StrokeFinishing.round2(1.125) == 1.13)
        #expect(StrokeFinishing.round2(-1.125) == -1.13)
        #expect(StrokeFinishing.round2(-0.001).sign == .plus)
    }
}
