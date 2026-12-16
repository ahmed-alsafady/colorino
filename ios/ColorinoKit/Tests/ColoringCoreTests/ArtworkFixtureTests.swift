import Foundation
import Testing
@testable import ColoringCore

@Suite("Artwork fixtures (spec/fixtures/artwork)")
struct ArtworkFixtureTests {
    static let expectations = try! Fixtures.json("artwork/expectations.json").objectValue!
    static let validFiles = expectations["valid"]!.arrayValue!.map { $0.stringValue! }
    static let invalidFiles = expectations["invalid"]!.objectValue!.map { ($0.key, $0.value.stringValue!) }.sorted { $0.0 < $1.0 }
    static let corruptFiles = expectations["corrupt"]!.arrayValue!.map { $0.stringValue! }
    static let futureFiles = expectations["future"]!.objectValue!.keys.sorted()

    @Test("valid files load and round-trip unchanged, unknown fields included", arguments: validFiles)
    func validRoundTrip(file: String) throws {
        let original = try Fixtures.json("artwork/" + file)
        let artwork = try ArtworkCodec.decode(Fixtures.data("artwork/" + file))
        #expect(artwork.toJSON() == original)
        let rewritten = try JSONValue.parse(ArtworkCodec.encode(artwork))
        #expect(rewritten == original)
    }

    @Test("invalid files are rejected with the expected code", arguments: invalidFiles)
    func invalid(file: String, code: String) throws {
        let data = try Fixtures.data("artwork/" + file)
        do {
            _ = try ArtworkCodec.decode(data)
            Issue.record("\(file) was accepted")
        } catch let ArtworkReadError.invalid(issues) {
            #expect(issues.map(\.code).contains(code), "\(issues)")
        } catch {
            Issue.record("\(file): unexpected \(error)")
        }
    }

    @Test("corrupt files are unreadable", arguments: corruptFiles)
    func corrupt(file: String) throws {
        let data = try Fixtures.data("artwork/" + file)
        #expect(throws: ArtworkReadError.unreadable) { try ArtworkCodec.decode(data) }
    }

    @Test("newer schema versions are refused", arguments: futureFiles)
    func future(file: String) throws {
        let data = try Fixtures.data("artwork/" + file)
        #expect(throws: ArtworkReadError.newerSchema(2)) { try ArtworkCodec.decode(data) }
    }

    @Test("unknown fields survive at every level")
    func unknownFields() throws {
        let file = Self.expectations["unknown_fields_must_round_trip"]!.stringValue!
        let artwork = try ArtworkCodec.decode(Fixtures.data("artwork/" + file))
        #expect(artwork.extra["future_feature"] != nil)
        #expect(artwork.strokes[0].extra["pressure"] != nil)
    }
}

@Suite("Reconcile scenarios (spec/fixtures/artwork/reconcile)")
struct ReconcileTests {
    struct Scenario: CustomTestStringConvertible, Sendable {
        let id: String
        let artwork: JSONValue
        let installed: InstalledIllustration
        let expected: JSONValue
        var testDescription: String { id }
    }

    static let scenarios: [Scenario] = {
        let root = try! Fixtures.json("artwork/reconcile/scenarios.json")
        return root.objectValue!["scenarios"]!.arrayValue!.map { item in
            let o = item.objectValue!
            let c = o["current"]!.objectValue!
            return Scenario(
                id: o["id"]!.stringValue!,
                artwork: o["artwork"]!,
                installed: InstalledIllustration(
                    illustrationID: c["illustration_id"]!.stringValue!,
                    version: c["version"]!.intValue!,
                    viewBox: c["view_box"]!.arrayValue!.map { $0.numberValue! },
                    regionIDs: c["region_ids"]!.arrayValue!.map { $0.stringValue! },
                    geometryCompatibleWith: c["geometry_compatible_with"]?.arrayValue?.map { $0.intValue! } ?? []
                ),
                expected: o["expected"]!
            )
        }
    }()

    @Test(arguments: scenarios)
    func scenario(_ s: Scenario) throws {
        let artwork = try ArtworkCodec.decode(s.artwork)
        let result = try ArtworkReconciler.reconcile(artwork, with: s.installed)
        #expect(result.toJSON() == s.expected)
    }

    @Test func refusesAnotherIllustration() throws {
        let artwork = try ArtworkCodec.decode(Fixtures.data("artwork/valid/dinosaur_basic.json"))
        let other = InstalledIllustration(illustrationID: "cat_001", version: 1, viewBox: [0, 0, 1, 1], regionIDs: [])
        #expect(throws: ReconcileError.self) { try ArtworkReconciler.reconcile(artwork, with: other) }
    }
}
