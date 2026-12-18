import ColoringCore
import DrawTrace
import Foundation
import SVGProfile
import Testing

/// Repository files the tests read.
enum Repo {
    static let root: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // DrawTraceTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // ColorinoKit
        .deletingLastPathComponent() // ios
        .deletingLastPathComponent() // repository root

    static func url(_ path: String) -> URL { root.appendingPathComponent(path) }
}

private func points(_ any: Any?) -> [Point] {
    ((any as? [[NSNumber]]) ?? []).map { Point(x: $0[0].doubleValue, y: $0[1].doubleValue) }
}

private func object(_ path: String) throws -> [String: Any] {
    guard let o = try JSONSerialization.jsonObject(with: Data(contentsOf: Repo.url(path))) as? [String: Any] else {
        throw CocoaError(.fileReadCorruptFile)
    }
    return o
}

struct DrawnCase: Sendable, CustomStringConvertible {
    let name: String
    let lines: [PenLine]
    let cell: Int
    let regions: [(id: String, d: String)]
    var description: String { name }

    static func all() -> [DrawnCase] {
        guard let fx = try? object("spec/fixtures/drawn/regions.json"), let cases = fx["cases"] as? [[String: Any]] else { return [] }
        return cases.map { c in
            let lines = (c["lines"] as? [[String: Any]] ?? []).map { PenLine(width: ($0["width"] as? NSNumber)?.doubleValue ?? 0, points: points($0["points"])) }
            let expected = c["expected"] as? [String: Any] ?? [:]
            let regions = (expected["regions"] as? [[String: String]] ?? []).map { (id: $0["id"] ?? "", d: $0["d"] ?? "") }
            return DrawnCase(name: c["name"] as? String ?? "?", lines: lines, cell: (expected["cell"] as? NSNumber)?.intValue ?? 0, regions: regions)
        }
    }
}

@Suite("Drawn page regions (spec/fixtures/drawn/regions.json)")
struct DrawnRegionsFixtureTests {
    @Test func fixturesLoaded() {
        #expect(DrawnCase.all().count >= 10)
    }

    @Test(arguments: DrawnCase.all())
    func matchesFixture(_ c: DrawnCase) {
        let found = DrawnRegions.find(c.lines)
        #expect(found.cell == c.cell)
        #expect(found.regions.map(\.id) == c.regions.map(\.id))
        for (actual, expected) in zip(found.regions, c.regions) {
            #expect(actual.pathData == expected.d, "\(c.name) \(expected.id)")
        }
    }
}

@Suite("Drawn page building (spec/drawn-pages-v1.md §5)")
struct DrawnPageBuilderTests {
    private func house() throws -> [PenLine] {
        try #require(DrawnCase.all().first { $0.name == "house" }).lines
    }

    @Test func buildsAValidPage() throws {
        let page = try DrawnPageBuilder.build(pageID: "drawn_0123456789ab", version: 3, lines: house())
        let document = try ProfileReader.read(page.svg)
        #expect(document.illustrationID == "drawn_0123456789ab")
        #expect(document.version == 3)
        #expect(document.regionIDs == ["shape_01", "shape_02", "shape_03", "shape_04", "shape_05"])
        #expect(document.lineArt.count == 5)
        let manifest = try IllustrationManifest.decode(page.manifest)
        #expect(manifest.matches(svg: page.svg))
        #expect(manifest.matches(document))
        #expect(manifest.title.text(for: "en") == "My drawing")
    }

    @Test func anEmptyPageOrADotHasNoShapesToColor() {
        #expect(throws: DrawnPageError.noShapes) {
            try DrawnPageBuilder.build(pageID: "drawn_000000000000", version: 1, lines: [])
        }
        #expect(throws: DrawnPageError.noShapes) {
            try DrawnPageBuilder.build(pageID: "drawn_000000000001", version: 1, lines: [PenLine(width: 24, points: [Point(x: 600, y: 800)])])
        }
    }
}

@Suite("Drawing more keeps the coloring (spec/drawn-pages-v1.md §6)")
struct DrawnRemapTests {
    @Test func splittingASquareKeepsItsColorOnBothHalves() {
        let square = PenLine(width: 12, points: [Point(x: 300, y: 300), Point(x: 900, y: 300), Point(x: 900, y: 900), Point(x: 300, y: 900), Point(x: 300, y: 300)])
        let split = PenLine(width: 12, points: [Point(x: 600, y: 300), Point(x: 600, y: 900)])
        let red = RGBColor(hex: "#E63946")!
        let blue = RGBColor(hex: "#2C7FD6")!
        let artwork = Artwork(
            illustrationID: "drawn_000000000002", illustrationVersion: 1, viewBox: [0, 0, 1200, 1600],
            createdAt: "2026-12-18T18:00:00Z", updatedAt: "2026-12-18T18:00:00Z",
            fills: ["shape_01": red, Identifier.background: blue],
            strokes: [Stroke(tool: .brush, regionID: "shape_01", color: blue, width: 10, points: [400, 400, 500, 500])]
        )
        let moved = DrawnArtworkRemap.remap(artwork, oldLines: [square], newLines: [square, split], cell: 4, newVersion: 2, now: "2026-12-18T18:01:00Z")
        #expect(moved.illustrationVersion == 2)
        #expect(moved.fills["shape_01"] == red)
        #expect(moved.fills["shape_02"] == red)
        #expect(moved.fills[Identifier.background] == blue)
        #expect(moved.strokes.count == 1)
        #expect(moved.orphaned.strokes.isEmpty)
    }

    @Test func erasingAShapeOrphansItsStrokes() {
        let square = PenLine(width: 12, points: [Point(x: 300, y: 300), Point(x: 900, y: 300), Point(x: 900, y: 900), Point(x: 300, y: 900), Point(x: 300, y: 300)])
        let artwork = Artwork(
            illustrationID: "drawn_000000000003", illustrationVersion: 1, viewBox: [0, 0, 1200, 1600],
            createdAt: "2026-12-18T18:00:00Z", updatedAt: "2026-12-18T18:00:00Z",
            fills: ["shape_01": .white],
            strokes: [Stroke(tool: .brush, regionID: "shape_01", color: .white, width: 10, points: [400, 400])]
        )
        let moved = DrawnArtworkRemap.remap(artwork, oldLines: [square], newLines: [], cell: 4, newVersion: 2, now: "2026-12-18T18:01:00Z")
        #expect(moved.fills.isEmpty)
        #expect(moved.strokes.isEmpty)
        #expect(moved.orphaned.strokes.count == 1)
    }
}

@Suite("Drawing storage (spec/drawn-pages-v1.md §2–§3)")
struct DrawingStoreTests {
    @Test func roundTripKeepsLinesAndUnknownFields() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("drawings-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let store = DrawingStore(root: root)
        let id = DrawingStore.newPageID()
        #expect(id.count == "drawn_".count + 12)
        let square = PenLine(width: 12, points: [Point(x: 300.5, y: 300), Point(x: 900, y: 300), Point(x: 900, y: 900), Point(x: 300, y: 900), Point(x: 300.5, y: 300)])
        var record = DrawingRecord(pageID: id, lines: [square])
        try store.save(record)
        #expect(store.isBuilt(id) == false)
        let page = try DrawnPageBuilder.build(pageID: id, version: 1, lines: record.lines)
        record.pageVersion = 1
        try store.save(record, page: page)
        #expect(store.isBuilt(id))
        // Saving the drawing alone keeps the built page.
        record.lines.append(PenLine(width: 24, points: [Point(x: 5, y: 5)]))
        try store.save(record)
        #expect(store.isBuilt(id))
        let read = try #require(store.record(id))
        #expect(read.lines == record.lines)
        #expect(read.pageVersion == 1)
        #expect(store.records().map(\.pageID) == [id])

        let withExtra = Data(#"{"drawing_version":1,"page_id":"drawn_aaaaaaaaaaaa","page_version":0,"lines":[],"created_at":"2026-12-18T18:00:00Z","updated_at":"2026-12-18T18:00:00Z","future":7}"#.utf8)
        let decoded = try DrawingRecord.decode(withExtra)
        let again = try JSONSerialization.jsonObject(with: decoded.encode()) as? [String: Any]
        #expect((again?["future"] as? NSNumber)?.intValue == 7)
    }
}

@Suite("Trace guides (spec/fixtures/trace/guides.json)")
struct TraceGuideFixtureTests {
    private func line(_ any: Any?) -> GuideLine {
        let o = any as? [String: Any] ?? [:]
        return GuideLine(points: points(o["points"]), closed: o["closed"] as? Bool ?? false)
    }

    private func close(_ a: [Point], _ b: [Point]) -> Bool {
        a.count == b.count && zip(a, b).allSatisfy { abs($0.x - $1.x) < 1e-6 && abs($0.y - $1.y) < 1e-6 }
    }

    @Test func dotsAndCheckpoints() throws {
        let fx = try object("spec/fixtures/trace/guides.json")
        let cases = try #require(fx["dots"] as? [[String: Any]])
        #expect(cases.count >= 5)
        for c in cases {
            let l = line(c["line"])
            #expect(close(l.dots, points(c["dots"])), "\(c["name"] ?? "")")
            #expect(l.checkpoints.count == (c["checkpoints"] as? NSNumber)?.intValue)
        }
    }

    @Test func numberPositions() throws {
        let fx = try object("spec/fixtures/trace/guides.json")
        let numbers = try #require(fx["numbers"] as? [String: Any])
        let rawLines: [Any] = numbers["lines"] as? [Any] ?? []
        let lines: [GuideLine] = rawLines.map { line($0) }
        #expect(close(TraceRules.numberPositions(lines), points(numbers["positions"])))
    }

    @Test func coverage() throws {
        let fx = try object("spec/fixtures/trace/guides.json")
        let coverage = try #require(fx["coverage"] as? [String: Any])
        let l = line(coverage["line"])
        let cases = try #require(coverage["cases"] as? [[String: Any]])
        for c in cases {
            let rawStrokes: [Any] = c["strokes"] as? [Any] ?? []
            let strokes: [[Point]] = rawStrokes.map { points($0) }
            let result = l.coverage(of: strokes)
            #expect(result.covered == (c["covered"] as? NSNumber)?.intValue, "\(c["name"] ?? "")")
            #expect(result.total == (c["total"] as? NSNumber)?.intValue)
            #expect(l.isTraced(by: strokes) == (c["traced"] as? Bool))
        }
    }
}

@Suite("Trace pages (content/trace)")
struct TracePageTests {
    @Test func everyListedPageLoadsAndMatchesItsIllustration() throws {
        let list = try TracePage.decodeList(Data(contentsOf: Repo.url("content/trace/trace-pages.json")))
        #expect(list.count == 66)
        #expect(list.filter { $0.shelf == .abc }.count == 26)
        #expect(list.filter { $0.shelf == .arabic }.count == 28)
        for entry in list {
            let folder = Repo.url("content/trace/\(entry.pageID)")
            let page = try TracePage.decode(Data(contentsOf: folder.appendingPathComponent("trace.json")))
            #expect(page.level == entry.level)
            let manifest = try IllustrationManifest.decode(Data(contentsOf: folder.appendingPathComponent("manifest.json")))
            #expect(manifest.version == page.version)
            let svg = try Data(contentsOf: folder.appendingPathComponent("\(entry.pageID).svg"))
            #expect(manifest.matches(svg: svg))
            #expect(try ProfileReader.read(svg).illustrationID == page.pageID)
        }
    }

    @Test func sessionMovesThroughLinesAndFinishes() throws {
        let page = try TracePage.decode(Data(contentsOf: Repo.url("content/trace/trace_ball/trace.json")))
        var session = TraceSession(page: page)
        let stray = session.add([Point(x: 0, y: 0)])
        #expect(stray == false)
        let undone = session.undo()
        #expect(undone)
        for line in page.lines {
            var path = line.points
            if line.closed { path.append(line.points[0]) }
            let finished = session.add(path)
            #expect(finished)
        }
        #expect(session.isFinished)
        let after = session.add([Point(x: 1, y: 1)])
        #expect(after == false)
    }
}
