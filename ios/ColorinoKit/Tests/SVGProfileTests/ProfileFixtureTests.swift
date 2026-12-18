import ColoringCore
import Foundation
import Testing
@testable import SVGProfile

/// Paths into the repository, so the reader is tested against the shared spec/ and content/ files.
enum Repo {
    static let root: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // SVGProfileTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // ColorinoKit
        .deletingLastPathComponent() // ios
        .deletingLastPathComponent() // repository root

    static func data(_ path: String) throws -> Data {
        try Data(contentsOf: root.appendingPathComponent(path))
    }

    static func json(_ path: String) throws -> [String: JSONValue] {
        try JSONValue.parse(data(path)).objectValue!
    }

    static func illustration(_ id: String) throws -> ProfileDocument {
        try ProfileReader.read(data("content/illustrations/\(id)/\(id).svg"))
    }
}

@Suite("SVG Profile fixtures (spec/fixtures/svg)")
struct ProfileFixtureTests {
    static let cases = try! Repo.json("spec/fixtures/svg/cases.json")
    static let valid: [String] = cases["valid"]!.arrayValue!.map { $0.stringValue! }
    static let invalid: [(String, String)] = cases["invalid"]!.objectValue!
        .map { ($0.key, $0.value.objectValue!["code"]!.stringValue!) }
        .sorted { $0.0 < $1.0 }

    @Test(arguments: valid)
    func validFileHasNoErrors(_ file: String) throws {
        let data = try Repo.data("spec/fixtures/svg/\(file)")
        do {
            _ = try ProfileReader.read(data)
        } catch let ProfileReader.ReadError.invalid(issues) {
            Issue.record("\(file): \(issues.map(\.description).joined(separator: "; "))")
        }
    }

    @Test(arguments: invalid)
    func invalidFileReportsItsCode(_ file: String, _ code: String) throws {
        let data = try Repo.data("spec/fixtures/svg/\(file)")
        do {
            _ = try ProfileReader.read(data)
            Issue.record("\(file) was accepted; expected \(code)")
        } catch let ProfileReader.ReadError.invalid(issues) {
            let codes = issues.map(\.code)
            #expect(codes.contains(code), "\(file): expected \(code), got \(codes)")
        }
    }

    @Test func everyInvalidFixtureIsListed() throws {
        let dir = Repo.root.appendingPathComponent("spec/fixtures/svg/invalid")
        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".svg") }
        let listed = Set(Self.invalid.map { String($0.0.dropFirst("invalid/".count)) })
        #expect(Set(files) == listed)
    }
}

@Suite("Content illustrations")
struct ContentIllustrationTests {
    @Test func dinosaurParses() throws {
        let doc = try Repo.illustration("dinosaur_001")
        #expect(doc.illustrationID == "dinosaur_001")
        #expect(doc.version == 1)
        #expect(doc.viewBox == Size(width: 1200, height: 1600))
        #expect(doc.regionIDs == ["tail", "body", "belly", "spots", "feet", "head", "eyes"])
        #expect(!doc.lineArt.isEmpty)
        #expect(doc.regions.first { $0.id == "body" }?.subpaths.count == 3)
    }

    @Test func stressParses() throws {
        let doc = try Repo.illustration("stress_001")
        #expect(doc.illustrationID == "stress_001")
        #expect(doc.viewBox == Size(width: 1000, height: 1000))
        #expect(doc.regionIDs.count == 11)
        #expect(doc.regions.first { $0.id == "donut_evenodd" }?.fillRule == .evenodd)
    }

    @Test(arguments: ["dinosaur_001", "stress_001"])
    func everyRegionHasAVisibleLabelPoint(_ id: String) throws {
        let tester = try Repo.illustration(id).makeHitTester()
        for region in tester.regions {
            let p = try #require(tester.labelPoint(for: region.id), "\(id)/\(region.id)")
            #expect(tester.exactRegion(at: p) == region.id, "\(id)/\(region.id)")
        }
    }

    @Test func manifestRegionsMatchSVG() throws {
        for id in ["dinosaur_001", "stress_001"] {
            let doc = try Repo.illustration(id)
            let manifest = try Repo.json("content/illustrations/\(id)/manifest.json")
            if let regions = manifest["regions"]?.arrayValue {
                let ids = regions.compactMap { $0.stringValue ?? $0.objectValue?["id"]?.stringValue }
                if !ids.isEmpty { #expect(Set(ids) == Set(doc.regionIDs), "\(id)") }
            }
        }
    }
}

@Suite("Hit-testing fixtures (spec/fixtures/hittest)")
struct HitTestFixtureTests {
    static func point(_ v: JSONValue?) -> Point {
        let a = v!.arrayValue!.map { $0.numberValue! }
        return Point(x: a[0], y: a[1])
    }

    @Test(arguments: ["dinosaur_001", "stress_001"])
    func exactCases(_ id: String) throws {
        let fixture = try Repo.json("spec/fixtures/hittest/\(id).json")
        let tester = try Repo.illustration(id).makeHitTester()
        for item in fixture["cases"]!.arrayValue! {
            let o = item.objectValue!
            let got = tester.exactRegion(at: Self.point(o["point"]))
            #expect(got == o["expected"]!.stringValue, "\(id)/\(o["id"]!.stringValue!)")
        }
    }

    @Test func screenCases() throws {
        let fixture = try Repo.json("spec/fixtures/hittest/dinosaur_001_screen.json")
        let doc = try Repo.illustration("dinosaur_001")
        let tester = doc.makeHitTester()
        var setups: [String: (ViewTransform, ViewState)] = [:]
        for item in fixture["setups"]!.arrayValue! {
            let o = item.objectValue!
            let c = o["canvas"]!.objectValue!, v = o["view"]!.objectValue!
            let transform = ViewTransform(
                canvas: Size(width: c["width"]!.numberValue!, height: c["height"]!.numberValue!),
                viewBox: doc.viewBox
            )
            let view = ViewState(zoom: v["zoom"]!.numberValue!, panX: v["panX"]!.numberValue!, panY: v["panY"]!.numberValue!)
            setups[o["id"]!.stringValue!] = (transform, view)
        }
        for item in fixture["cases"]!.arrayValue! {
            let o = item.objectValue!
            let label = o["id"]!.stringValue!
            let (transform, view) = setups[o["setup"]!.stringValue!]!
            let svg = transform.svgPoint(fromCanvas: Self.point(o["touch"]), view: view)
            let want = Self.point(o["expected_svg_point"])
            #expect(abs(svg.x - want.x) < 0.01 && abs(svg.y - want.y) < 0.01, "\(label): \(svg)")
            let got = tester.region(at: svg, tolerance: transform.tapTolerance(view))
            #expect(got == o["expected"]!.stringValue, "\(label)")
        }
    }

    /// The page background (spec/svg-profile-v1.md §8.1): picked only when no
    /// region is, and only inside the viewBox.
    @Test func backgroundCases() throws {
        let fixture = try Repo.json("spec/fixtures/hittest/background.json")
        let doc = try Repo.illustration("dinosaur_001")
        let tester = doc.makeHitTester()
        var setups: [String: (ViewTransform, ViewState)] = [:]
        for item in fixture["setups"]!.arrayValue! {
            let o = item.objectValue!
            let c = o["canvas"]!.objectValue!, v = o["view"]!.objectValue!
            let transform = ViewTransform(
                canvas: Size(width: c["width"]!.numberValue!, height: c["height"]!.numberValue!),
                viewBox: doc.viewBox
            )
            let view = ViewState(zoom: v["zoom"]!.numberValue!, panX: v["panX"]!.numberValue!, panY: v["panY"]!.numberValue!)
            setups[o["id"]!.stringValue!] = (transform, view)
        }
        let cases = fixture["cases"]!.arrayValue!
        #expect(cases.contains { $0.objectValue!["expected"]!.stringValue == Identifier.background })
        for item in cases {
            let o = item.objectValue!
            let label = o["id"]!.stringValue!
            let (transform, view) = setups[o["setup"]!.stringValue!]!
            let svg = transform.svgPoint(fromCanvas: Self.point(o["touch"]), view: view)
            let want = Self.point(o["expected_svg_point"])
            #expect(abs(svg.x - want.x) < 0.01 && abs(svg.y - want.y) < 0.01, "\(label): \(svg)")
            let got = tester.target(at: svg, tolerance: transform.tapTolerance(view), viewBox: doc.viewBox)
            #expect(got == o["expected"]!.stringValue, "\(label)")
        }
    }

    @Test func backgroundLabelPointIsOnTheEmptyPage() throws {
        let doc = try Repo.illustration("dinosaur_001")
        let tester = doc.makeHitTester()
        let p = try #require(tester.backgroundLabelPoint(viewBox: doc.viewBox))
        #expect(tester.exactRegion(at: p) == nil)
        #expect(tester.target(at: p, tolerance: 0, viewBox: doc.viewBox) == Identifier.background)
    }
}

@Suite("Path data parser")
struct PathDataParserTests {
    @Test func parsesClosedSubpaths() {
        let r = PathDataParser.parse("M0 0 L10 0 L10 10 Z M20 20 Q25 25 30 20 C30 30 20 30 20 20 Z")
        #expect(r.issues.isEmpty)
        #expect(r.subpaths.count == 2)
    }

    @Test func rejectsRelativeCommands() {
        let r = PathDataParser.parse("m0 0 l10 0 l0 10 z")
        #expect(!r.issues.isEmpty)
    }

    @Test func rejectsUnclosedSubpath() {
        let r = PathDataParser.parse("M0 0 L10 0 L10 10")
        #expect(!r.issues.isEmpty)
    }
}

@Suite("Color ideas (spec/svg-profile-v1.md §13.1)")
struct ColorIdeaTests {
    static func manifest(_ id: String) throws -> IllustrationManifest {
        try IllustrationManifest.decode(Repo.data("content/illustrations/\(id)/manifest.json"))
    }

    @Test func dinosaurHasAnIdeaForEveryRegionAndTheBackground() throws {
        let m = try Self.manifest("dinosaur_001")
        #expect(m.hasColorIdeas)
        #expect(m.regions.allSatisfy { $0.suggestedColor != nil })
        #expect(m.suggestedBackground == RGBColor(hex: "#A9DDF5"))
        let fills = m.colorIdeaFills
        #expect(fills["body"] == RGBColor(hex: "#9BD770"))
        #expect(fills[Identifier.background] == RGBColor(hex: "#A9DDF5"))
        #expect(Set(fills.keys) == Set(m.regions.map(\.id) + [Identifier.background]))
    }

    @Test func pageColorsAreDistinctRegionsFirstThenBackground() throws {
        let m = try Self.manifest("dinosaur_001")
        let colors = m.pageColors
        #expect(colors.count == Set(colors).count)
        #expect(colors.first == RGBColor(hex: "#9BD770"))
        #expect(colors.last == RGBColor(hex: "#A9DDF5"))
    }

    @Test func stressPageHasNoIdeas() throws {
        let m = try Self.manifest("stress_001")
        #expect(!m.hasColorIdeas)
        #expect(m.pageColors.isEmpty)
        #expect(m.colorIdeaFills[Identifier.background] == nil)
    }

    @Test func aBadIdeaColorIsRejected() throws {
        let json = """
        {"illustration_id":"x_001","version":1,"svg_file":"x_001.svg","svg_sha256":"00","title":{"en":"X","ar":"X"},
         "regions":[{"id":"a","default_color":"#FFFFFF","suggested_color":"green","label":{"en":"A","ar":"A"}}]}
        """
        #expect(throws: DecodingError.self) { try IllustrationManifest.decode(Data(json.utf8)) }
    }
}
