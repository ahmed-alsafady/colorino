import ArtworkStorage
import ColoringCore
import DrawTrace
import Foundation
import Observation

/// The Draw tab's pages (ADR 017): the child's own drawings, stored on the
/// device (spec/drawn-pages-v1.md), and the bundled trace-the-dots pages
/// (spec/trace-pages-v1.md).
@MainActor
@Observable
final class DrawLibrary {
    /// Trace pages in shelf order.
    let tracePages: [TraceEntry]
    /// The child's drawings, newest change first.
    private(set) var drawings: [DrawingRecord] = []

    @ObservationIgnored let store: DrawingStore?
    @ObservationIgnored private let bundle: Bundle

    struct TraceEntry: Identifiable, Hashable {
        let id: String
        let level: TraceLevel
        let shelf: TraceShelf
        let title: LocalizedName
    }

    init(store: DrawingStore?, bundle: Bundle = .main) {
        self.store = store
        self.bundle = bundle
        let list = bundle.url(forResource: "trace-pages", withExtension: "json", subdirectory: "trace")
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? TracePage.decodeList($0) } ?? []
        tracePages = list.compactMap { entry in
            guard let manifest = try? PageAssets.manifest(entry.pageID, bundle: bundle) else { return nil }
            return TraceEntry(id: entry.pageID, level: entry.level, shelf: entry.shelf, title: LocalizedName(en: manifest.title.text(for: "en"), ar: manifest.title.text(for: "ar")))
        }
        reload()
    }

    /// Titles of the pages a child can color here, for My Art and thumbnails.
    var pages: [String: CatalogPage] {
        var out: [String: CatalogPage] = [:]
        for entry in tracePages { out[entry.id] = CatalogPage(id: entry.id, title: entry.title) }
        for record in drawings where record.pageVersion > 0 {
            out[record.pageID] = CatalogPage(id: record.pageID, title: LocalizedName(en: "My drawing", ar: "رسمتي"))
        }
        return out
    }

    func reload() {
        drawings = store?.records() ?? []
    }

    func record(_ pageID: String) -> DrawingRecord? {
        store?.record(pageID)
    }

    /// A new, empty drawing, saved so it shows on the shelf.
    func newDrawing() -> String? {
        guard let store else { return nil }
        let record = DrawingRecord(pageID: DrawingStore.newPageID())
        do {
            try store.save(record)
        } catch {
            return nil
        }
        reload()
        return record.pageID
    }

    func save(_ record: DrawingRecord) {
        guard let store else { return }
        var record = record
        record.updatedAt = DrawingRecord.timestamp(Date())
        try? store.save(record)
        reload()
    }

    /// Removes a drawing for good, with every saved coloring of it.
    func deleteDrawing(_ pageID: String, artworks: ArtworkStore?) async {
        try? await artworks?.deleteAll(for: pageID)
        delete(pageID)
        onPageBuilt?(pageID)
    }

    func delete(_ pageID: String) {
        try? store?.delete(pageID)
        reload()
    }

    @ObservationIgnored private var traceCache: [String: TracePage] = [:]

    func tracePage(_ pageID: String) -> TracePage? {
        guard pageID.hasPrefix("trace_") else { return nil }
        if let cached = traceCache[pageID] { return cached }
        let page = loadTracePage(pageID)
        traceCache[pageID] = page
        return page
    }

    private func loadTracePage(_ pageID: String) -> TracePage? {
        guard let url = bundle.resourceURL?.appendingPathComponent("trace/\(pageID)/trace.json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? TracePage.decode(data)
    }

    enum BuildError: Error {
        case noStore
        case build(DrawnPageError)
        case save(String)
    }

    /// Color it! (spec/drawn-pages-v1.md §5–§6): builds the page from the
    /// drawing, moves any saved coloring onto the new shapes, and stores
    /// both. Returns once the page can be opened.
    func colorIt(_ drawing: DrawingRecord, artworks: ArtworkStore?) async -> Result<Void, BuildError> {
        guard let store else { return .failure(.noStore) }
        if drawing.pageVersion > 0, drawing.builtLines == drawing.lines, store.isBuilt(drawing.pageID) {
            return .success(())
        }
        let built: BuiltDrawnPage
        do {
            built = try await Task.detached(priority: .userInitiated) {
                try DrawnPageBuilder.build(pageID: drawing.pageID, version: drawing.pageVersion + 1, lines: drawing.lines)
            }.value
        } catch let error as DrawnPageError {
            return .failure(.build(error))
        } catch {
            return .failure(.save(String(describing: error)))
        }
        if let artworks, drawing.pageVersion > 0, let saved = await artworks.latest(for: drawing.pageID) {
            let now = Timestamp.string(from: Date())
            let old = drawing.builtLines ?? []
            let artwork = saved.artwork
            let moved = await Task.detached(priority: .userInitiated) {
                DrawnArtworkRemap.remap(artwork, oldLines: old, newLines: drawing.lines, cell: built.cell, newVersion: built.version, now: now)
            }.value
            do {
                try await artworks.save(moved)
            } catch {
                return .failure(.save(String(describing: error)))
            }
        }
        var record = drawing
        record.pageVersion = built.version
        record.builtLines = drawing.lines
        record.updatedAt = DrawingRecord.timestamp(Date())
        do {
            try store.save(record, page: built)
        } catch {
            return .failure(.save(String(describing: error)))
        }
        reload()
        onPageBuilt?(drawing.pageID)
        return .success(())
    }

    /// Told after a page is built, so thumbnails and lists refresh.
    @ObservationIgnored var onPageBuilt: ((String) -> Void)?
}
