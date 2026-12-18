import ColoringCore
import Foundation
import Testing
@testable import ArtworkStorage

enum Repo {
    static let root: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    static func fixture(_ path: String) throws -> Data {
        try Data(contentsOf: root.appendingPathComponent("spec/fixtures/artwork").appendingPathComponent(path))
    }
}

func temporaryRoot() -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("colorino-tests-\(UUID().uuidString)", isDirectory: true)
}

func sample(_ id: String = "3f2b8c1e-6a4d-4f7e-9b2a-1c5d8e9f0a7b", body: String = "#A8E6CF", updated: String = "2026-12-17T10:00:00Z") -> Artwork {
    Artwork(artworkID: id, illustrationID: "dinosaur_001", illustrationVersion: 1, viewBox: [0, 0, 1200, 1600],
            createdAt: "2026-12-17T09:00:00Z", updatedAt: updated, fills: ["body": RGBColor(hex: body)!])
}

@Suite("Artwork store (spec/artwork-format-v1.md §5–6)")
struct ArtworkStoreTests {
    @Test func saveThenLoadRoundTrips() async throws {
        let store = ArtworkStore(root: temporaryRoot())
        let artwork = sample()
        try await store.save(artwork)
        let loaded = try #require(try await store.load(artwork.artworkID))
        #expect(loaded.artwork == artwork)
        #expect(!loaded.fromBackup)
        #expect(await store.artworkIDs() == [artwork.artworkID])
    }

    @Test func deleteAllRemovesOnlyThatIllustrationsArtwork() async throws {
        let store = ArtworkStore(root: temporaryRoot())
        try await store.save(sample("11111111-1111-4111-8111-111111111111"))
        var other = sample("22222222-2222-4222-8222-222222222222")
        other.illustrationID = "drawn_000000000001"
        try await store.save(other)
        try await store.deleteAll(for: "drawn_000000000001")
        #expect(await store.artworkIDs() == ["11111111-1111-4111-8111-111111111111"])
        #expect(await store.latest(for: "drawn_000000000001") == nil)
    }

    @Test func missingArtworkIsNil() async throws {
        let store = ArtworkStore(root: temporaryRoot())
        #expect(try await store.load("nope") == nil)
    }

    @Test func secondSaveKeepsThePreviousAsBackup() async throws {
        let store = ArtworkStore(root: temporaryRoot())
        try await store.save(sample(body: "#A8E6CF"))
        try await store.save(sample(body: "#B9A7F5"))
        let dir = await store.folder(sample().artworkID)
        let backup = try ArtworkCodec.decode(Data(contentsOf: dir.appendingPathComponent(ArtworkStore.backupName)))
        #expect(backup.fills["body"] == RGBColor(hex: "#A8E6CF"))
    }

    @Test(arguments: ["corrupt/truncated.json", "corrupt/empty.json", "corrupt/not_json.json", "invalid/bad_fill_color.json"])
    func damagedFileFallsBackToBackup(_ damaged: String) async throws {
        let store = ArtworkStore(root: temporaryRoot())
        try await store.save(sample(body: "#A8E6CF"))
        try await store.save(sample(body: "#B9A7F5"))
        let dir = await store.folder(sample().artworkID)
        try Repo.fixture(damaged).write(to: dir.appendingPathComponent(ArtworkStore.fileName))

        let loaded = try #require(try await store.load(sample().artworkID))
        #expect(loaded.fromBackup)
        #expect(loaded.artwork.fills["body"] == RGBColor(hex: "#A8E6CF"))

        // Saving over a damaged file must not replace the good backup with it.
        try await store.save(sample(body: "#FFD3B6"))
        let backup = try ArtworkCodec.decode(Data(contentsOf: dir.appendingPathComponent(ArtworkStore.backupName)))
        #expect(backup.fills["body"] == RGBColor(hex: "#A8E6CF"))
    }

    @Test func bothDamagedIsAnErrorAndFilesStay() async throws {
        let store = ArtworkStore(root: temporaryRoot())
        try await store.save(sample())
        let dir = await store.folder(sample().artworkID)
        try Repo.fixture("corrupt/truncated.json").write(to: dir.appendingPathComponent(ArtworkStore.fileName))
        try Repo.fixture("corrupt/not_json.json").write(to: dir.appendingPathComponent(ArtworkStore.backupName))
        await #expect(throws: ArtworkStore.LoadError.self) { try await store.load(sample().artworkID) }
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent(ArtworkStore.fileName).path))
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent(ArtworkStore.backupName).path))
    }

    @Test func newerSchemaIsNeitherOpenedNorOverwritten() async throws {
        let store = ArtworkStore(root: temporaryRoot())
        let future = try Repo.fixture("future/schema_version_2.json")
        let id = try #require(JSONValue.parse(future).objectValue?["artwork_id"]?.stringValue)
        let dir = await store.folder(id)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try future.write(to: dir.appendingPathComponent(ArtworkStore.fileName))

        await #expect(throws: ArtworkStore.LoadError.newerSchema(2)) { try await store.load(id) }
        var mine = sample(id)
        mine.fills = [:]
        await #expect(throws: ArtworkStore.SaveError.newerSchemaOnDisk(2)) { try await store.save(mine) }
        #expect(try Data(contentsOf: dir.appendingPathComponent(ArtworkStore.fileName)) == future)
    }

    @Test func latestPicksTheMostRecentlyUpdated() async throws {
        let store = ArtworkStore(root: temporaryRoot())
        try await store.save(sample("11111111-1111-4111-8111-111111111111", updated: "2026-12-17T10:00:00Z"))
        try await store.save(sample("22222222-2222-4222-8222-222222222222", updated: "2026-12-17T11:00:00Z"))
        #expect(await store.latest(for: "dinosaur_001")?.artwork.artworkID == "22222222-2222-4222-8222-222222222222")
        #expect(await store.latest(for: "stress_001") == nil)
    }
}
