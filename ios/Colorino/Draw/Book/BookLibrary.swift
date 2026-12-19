import ArtworkStorage
import BookMaker
import ColoringCore
import DrawTrace
import Foundation
import Observation

/// Build My Book (ADR 018, spec/book-pages-v1.md): the child's own books,
/// their pages, and the pictures they place on them.
@MainActor
@Observable
final class BookLibrary {
    /// Books in shelf order (oldest first).
    private(set) var books: [BookRecord] = []
    /// Every page of every book, by id.
    private(set) var pages: [String: BookPageRecord] = [:]

    let pieces: PieceLibrary
    @ObservationIgnored let store: BookStore?

    /// Told after a page is built or removed, so thumbnails and lists refresh.
    @ObservationIgnored var onPageChanged: ((String) -> Void)?

    init(store: BookStore?, bundle: Bundle = .main) {
        self.store = store
        pieces = bundle.url(forResource: "pieces", withExtension: "json", subdirectory: "book-pieces")
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? PieceLibrary.decode($0) } ?? PieceLibrary(categories: [], pieces: [])
        reload()
    }

    func reload() {
        guard let store else { return }
        books = store.books()
        var all: [String: BookPageRecord] = [:]
        for book in books {
            for id in book.pages {
                if let page = store.page(id) { all[id] = page }
            }
        }
        pages = all
    }

    func book(_ id: String) -> BookRecord? { books.first { $0.bookID == id } }

    /// The pages of a book that exist, in book order.
    func pages(of book: BookRecord) -> [BookPageRecord] {
        book.pages.compactMap { pages[$0] }
    }

    /// "My book N" when the book has no title (spec §6.1).
    func title(of book: BookRecord, language: String) -> String {
        if let title = book.title, !title.isEmpty { return title }
        let number = (books.firstIndex { $0.bookID == book.bookID } ?? books.count) + 1
        return language == "ar" ? "كتابي " + Self.number(number, language: language) : "My book \(number)"
    }

    /// A whole number in the language's digits (Arabic-Indic for Arabic).
    static func number(_ value: Int, language: String) -> String {
        guard language == "ar" else { return String(value) }
        return String(String(value).map { ch -> Character in
            guard let d = ch.wholeNumberValue, let scalar = UnicodeScalar(0x0660 + d) else { return ch }
            return Character(scalar)
        })
    }

    /// Titles of the built pages, for My Art and thumbnails.
    var catalogPages: [String: CatalogPage] {
        var out: [String: CatalogPage] = [:]
        for page in pages.values where page.pageVersion > 0 {
            out[page.pageID] = CatalogPage(id: page.pageID, title: LocalizedName(en: "My book page", ar: "صفحة من كتابي"))
        }
        return out
    }

    // MARK: Books

    /// A new book with one empty page. Returns the book and page ids.
    func newBook() -> (book: String, page: String)? {
        guard let store else { return nil }
        let color = BookRecord.colors[books.count % BookRecord.colors.count]
        var book = BookRecord(bookID: BookStore.newBookID(), color: color)
        let page = BookPageRecord(pageID: BookStore.newPageID(), bookID: book.bookID)
        book.pages = [page.pageID]
        do {
            try store.save(page)
            try store.save(book)
        } catch {
            return nil
        }
        reload()
        return (book.bookID, page.pageID)
    }

    func rename(_ bookID: String, to title: String) {
        guard var book = book(bookID) else { return }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        book.title = trimmed.isEmpty ? nil : String(trimmed.prefix(40))
        save(book)
    }

    func setColor(_ bookID: String, to color: String) {
        guard var book = book(bookID), BookRecord.colors.contains(color) else { return }
        book.color = color
        save(book)
    }

    private func save(_ book: BookRecord) {
        var book = book
        book.updatedAt = BookRecord.now()
        try? store?.save(book)
        reload()
    }

    /// Removes a book for good, with every page and every coloring of them.
    func deleteBook(_ bookID: String, artworks: ArtworkStore?) async {
        guard let book = book(bookID) else { return }
        for page in book.pages {
            try? await artworks?.deleteAll(for: page)
        }
        try? store?.deleteBook(bookID)
        reload()
        for page in book.pages { onPageChanged?(page) }
    }

    // MARK: Pages

    /// A new empty page at the end of a book. Nil when the book is full.
    func addPage(to bookID: String) -> String? {
        guard let store, var book = book(bookID), book.pages.count < BookRecord.maxPages else { return nil }
        let page = BookPageRecord(pageID: BookStore.newPageID(), bookID: bookID)
        book.pages.append(page.pageID)
        book.updatedAt = BookRecord.now()
        do {
            try store.save(page)
            try store.save(book)
        } catch {
            return nil
        }
        reload()
        return page.pageID
    }

    func page(_ pageID: String) -> BookPageRecord? {
        pages[pageID] ?? store?.page(pageID)
    }

    func savePieces(_ pageID: String, _ pieces: [Placement]) {
        guard let store, var page = page(pageID) else { return }
        page.pieces = pieces
        page.updatedAt = BookRecord.now()
        try? store.save(page)
        pages[pageID] = page
    }

    /// Removes one page of a book, with its coloring.
    func deletePage(_ pageID: String, artworks: ArtworkStore?) async {
        guard let page = page(pageID) else { return }
        try? await artworks?.deleteAll(for: pageID)
        try? store?.deletePage(pageID)
        if var book = book(page.bookID) {
            book.pages.removeAll { $0 == pageID }
            book.updatedAt = BookRecord.now()
            try? store?.save(book)
        }
        reload()
        onPageChanged?(pageID)
    }

    enum BuildError: Error {
        case noStore
        case build(DrawnPageError)
        case save(String)
    }

    /// Color it! (spec §5): builds the page from its pictures, moves any
    /// saved coloring onto the new shapes, and stores both.
    func colorIt(_ pageID: String, artworks: ArtworkStore?) async -> Result<Void, BuildError> {
        guard let store, let page = page(pageID) else { return .failure(.noStore) }
        if page.pageVersion > 0, page.builtPieces == page.pieces, store.isBuilt(pageID) {
            return .success(())
        }
        let library = pieces
        let built: BuiltDrawnPage
        do {
            built = try await Task.detached(priority: .userInitiated) {
                try BookPageBuilder.build(pageID: page.pageID, version: page.pageVersion + 1, pieces: page.pieces, library: library)
            }.value
        } catch let error as DrawnPageError {
            return .failure(.build(error))
        } catch {
            return .failure(.save(String(describing: error)))
        }
        if let artworks, page.pageVersion > 0, let saved = await artworks.latest(for: pageID) {
            let now = Timestamp.string(from: Date())
            let old = page.builtPieces ?? []
            let artwork = saved.artwork
            let moved = await Task.detached(priority: .userInitiated) {
                BookPageBuilder.remap(artwork, oldPieces: old, newPieces: page.pieces, library: library, cell: built.cell, newVersion: built.version, now: now)
            }.value
            do {
                try await artworks.save(moved)
            } catch {
                return .failure(.save(String(describing: error)))
            }
        }
        var record = page
        record.pageVersion = built.version
        record.builtPieces = page.pieces
        record.updatedAt = BookRecord.now()
        do {
            try store.save(record, page: built)
        } catch {
            return .failure(.save(String(describing: error)))
        }
        pages[pageID] = record
        onPageChanged?(pageID)
        return .success(())
    }
}
