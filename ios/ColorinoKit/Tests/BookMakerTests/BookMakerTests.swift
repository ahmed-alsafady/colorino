import BookMaker
import ColoringCore
import DrawTrace
import Foundation
import SVGProfile
import Testing

/// Repository files the tests read.
enum Repo {
    static let root: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // BookMakerTests
        .deletingLastPathComponent() // Tests
        .deletingLastPathComponent() // ColorinoKit
        .deletingLastPathComponent() // ios
        .deletingLastPathComponent() // repository root

    static func url(_ path: String) -> URL { root.appendingPathComponent(path) }
}

private func object(_ path: String) throws -> [String: Any] {
    guard let o = try JSONSerialization.jsonObject(with: Data(contentsOf: Repo.url(path))) as? [String: Any] else {
        throw CocoaError(.fileReadCorruptFile)
    }
    return o
}

private func library() throws -> PieceLibrary {
    try PieceLibrary.decode(Data(contentsOf: Repo.url("content/book-pieces/pieces.json")))
}

struct BookCase: Sendable, CustomStringConvertible {
    let name: String
    let placements: [Placement]
    let lines: [PenLine]
    let cell: Int
    let regionIDs: [String]
    var description: String { name }

    static func all() -> [BookCase] {
        guard let fx = try? object("spec/fixtures/book/lines.json"), let cases = fx["cases"] as? [[String: Any]] else { return [] }
        return cases.map { c in
            let placements = (c["placements"] as? [[String: Any]] ?? []).map { p in
                Placement(
                    piece: p["piece"] as? String ?? "",
                    x: (p["x"] as? NSNumber)?.intValue ?? 0,
                    y: (p["y"] as? NSNumber)?.intValue ?? 0,
                    size: (p["size"] as? NSNumber)?.intValue ?? 0,
                    turn: (p["turn"] as? NSNumber)?.intValue ?? 0,
                    flip: p["flip"] as? Bool ?? false
                )
            }
            let expected = c["expected"] as? [String: Any] ?? [:]
            let lines = (expected["lines"] as? [[String: Any]] ?? []).map { l in
                PenLine(
                    width: (l["width"] as? NSNumber)?.doubleValue ?? 0,
                    points: ((l["points"] as? [[NSNumber]]) ?? []).map { Point(x: $0[0].doubleValue, y: $0[1].doubleValue) }
                )
            }
            return BookCase(
                name: c["name"] as? String ?? "?",
                placements: placements,
                lines: lines,
                cell: (expected["cell"] as? NSNumber)?.intValue ?? 0,
                regionIDs: expected["region_ids"] as? [String] ?? []
            )
        }
    }
}

@Suite("Book page lines (spec/fixtures/book/lines.json)")
struct BookLinesFixtureTests {
    @Test func fixturesLoaded() {
        #expect(BookCase.all().count >= 8)
    }

    @Test(arguments: BookCase.all())
    func linesMatch(_ c: BookCase) throws {
        let lines = PlacementLines.lines(c.placements, library: try library())
        #expect(lines.count == c.lines.count)
        for (k, (got, want)) in zip(lines, c.lines).enumerated() {
            #expect(got.width == want.width, "line \(k)")
            #expect(got.points.count == want.points.count, "line \(k) point count")
            if let i = got.points.indices.first(where: { $0 < want.points.count && got.points[$0] != want.points[$0] }) {
                Issue.record("line \(k) differs at point \(i): got \(got.points[i]) want \(want.points[i])")
            }
        }
        let found = DrawnRegions.find(lines, gap: PlacementLines.gap)
        #expect(found.cell == c.cell)
        #expect(found.regions.map(\.id) == c.regionIDs)
    }
}

@Suite("Piece library")
struct PieceLibraryTests {
    @Test func everyPieceIsListedAndParses() throws {
        let lib = try library()
        #expect(lib.pieces.count >= 20)
        let listed = Set(lib.categories.flatMap(\.pieces))
        #expect(listed == Set(lib.pieces.keys))
        for piece in lib.pieces.values { #expect(!piece.subpaths.isEmpty, "\(piece.id)") }
    }

    @Test func rejectsOtherPathData() {
        #expect(throws: PiecePath.PathError.self) { try PiecePath.flatten("M0 0 Q10 10 20 20") }
        #expect(throws: PiecePath.PathError.self) { try PiecePath.flatten("M0 0 L120 0") }
        #expect(throws: PiecePath.PathError.self) { try PiecePath.flatten("L0 0") }
    }

    @Test func roundsHalfUp() {
        #expect(PlacementLines.r1(1.25) == 1.3)
        #expect(PlacementLines.r1(-1.25) == -1.2)
    }
}

@Suite("Placements")
struct PlacementTests {
    @Test func keptOnThePage() {
        let p = Placement(piece: "car", x: -50, y: 5000, size: 2000, turn: 9).kept()
        #expect(p.size == Placement.maxSize)
        #expect(p.x == 550)
        #expect(p.y == 1050)
        #expect(p.turn == 1)
    }

    @Test func biggerAndSmaller() {
        let p = Placement(piece: "car", x: 600, y: 800, size: 450)
        #expect(p.resized(bigger: true).size == 540)
        #expect(p.resized(bigger: false).size == 375)
        #expect(Placement(piece: "car", x: 600, y: 800, size: 300).resized(bigger: false).size == 300)
    }
}

@Suite("Building book pages")
struct BookPageBuildTests {
    @Test func buildsAProfilePage() throws {
        let lib = try library()
        let pieces = [Placement(piece: "cloud", x: 600, y: 500), Placement(piece: "car", x: 600, y: 1100, size: 700)]
        let built = try BookPageBuilder.build(pageID: "bookpage_000000000001", version: 1, pieces: pieces, library: lib)
        let doc = try ProfileReader.read(built.svg)
        #expect(doc.regions.count == built.regionIDs.count)
        #expect(built.regionIDs.count >= 5)
        let manifest = try JSONSerialization.jsonObject(with: built.manifest) as? [String: Any]
        #expect((manifest?["title"] as? [String: String])?["en"] == "My book page")
    }

    @Test func emptyPageHasNothingToColor() throws {
        #expect(throws: DrawnPageError.noShapes) {
            try BookPageBuilder.build(pageID: "bookpage_000000000002", version: 1, pieces: [], library: try library())
        }
    }
}

@Suite("Book store")
struct BookStoreTests {
    @Test func roundTripsBooksAndPages() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("books-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let store = BookStore(root: root)
        let pageID = BookStore.newPageID()
        var book = BookRecord(bookID: BookStore.newBookID(), color: "sky")
        book.pages = [pageID]
        book.title = "Cars"
        try store.save(book)
        var page = BookPageRecord(pageID: pageID, bookID: book.bookID, pieces: [Placement(piece: "car", x: 600, y: 800, turn: 3, flip: true)])
        try store.save(page)
        #expect(store.books() == [book])
        #expect(store.page(pageID) == page)
        #expect(!store.isBuilt(pageID))

        let built = try BookPageBuilder.build(pageID: pageID, version: 1, pieces: page.pieces, library: try library())
        page.pageVersion = 1
        page.builtPieces = page.pieces
        try store.save(page, page: built)
        #expect(store.isBuilt(pageID))
        #expect(store.page(pageID)?.builtPieces == page.pieces)

        try store.deleteBook(book.bookID)
        #expect(store.books().isEmpty)
        #expect(store.page(pageID) == nil)
    }

    @Test func keepsUnknownFields() throws {
        let json = #"{"book_version":1,"book_id":"book_aaaaaaaaaaaa","color":"mint","pages":[],"created_at":"a","updated_at":"b","future":true}"#
        let record = try BookRecord.decode(Data(json.utf8))
        let again = try JSONSerialization.jsonObject(with: record.encode()) as? [String: Any]
        #expect(again?["future"] as? Bool == true)
    }
}
