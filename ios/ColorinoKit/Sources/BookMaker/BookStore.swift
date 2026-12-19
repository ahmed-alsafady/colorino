import DrawTrace
import Foundation

/// Books and their pages on disk (spec/book-pages-v1.md §6):
/// `books/<book_id>.json` and `pages/<page_id>/`. Every write is atomic.
public struct BookStore: Sendable {
    public let root: URL

    public init(root: URL) {
        self.root = root
    }

    /// Application Support/MyBooks, backed up like the child's artwork.
    public static func defaultRoot() throws -> URL {
        try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("MyBooks", isDirectory: true)
    }

    static func randomID(_ prefix: String) -> String {
        var generator = SystemRandomNumberGenerator()
        return prefix + (0 ..< 12).map { _ in String(Int.random(in: 0 ..< 16, using: &generator), radix: 16) }.joined()
    }

    public static func newBookID() -> String { randomID("book_") }
    public static func newPageID() -> String { randomID("bookpage_") }

    var booksFolder: URL { root.appendingPathComponent("books", isDirectory: true) }
    var pagesFolder: URL { root.appendingPathComponent("pages", isDirectory: true) }

    public func pageFolder(for pageID: String) -> URL {
        pagesFolder.appendingPathComponent(pageID, isDirectory: true)
    }

    // MARK: Books

    public func book(_ bookID: String) -> BookRecord? {
        guard let data = try? Data(contentsOf: booksFolder.appendingPathComponent("\(bookID).json")) else { return nil }
        return try? BookRecord.decode(data)
    }

    /// Every book, oldest first (their place on the shelf). Unreadable files are skipped.
    public func books() -> [BookRecord] {
        guard let entries = try? FileManager.default.contentsOfDirectory(at: booksFolder, includingPropertiesForKeys: nil) else { return [] }
        return entries
            .filter { $0.pathExtension == "json" && !$0.lastPathComponent.hasPrefix(".") }
            .compactMap { book($0.deletingPathExtension().lastPathComponent) }
            .sorted { ($0.createdAt, $0.bookID) < ($1.createdAt, $1.bookID) }
    }

    public func save(_ book: BookRecord) throws {
        try FileManager.default.createDirectory(at: booksFolder, withIntermediateDirectories: true)
        try book.encode().write(to: booksFolder.appendingPathComponent("\(book.bookID).json"), options: .atomic)
    }

    /// Removes a book and all its pages. The caller removes their colorings.
    public func deleteBook(_ bookID: String) throws {
        if let book = book(bookID) {
            for page in book.pages { try? FileManager.default.removeItem(at: pageFolder(for: page)) }
        }
        try FileManager.default.removeItem(at: booksFolder.appendingPathComponent("\(bookID).json"))
    }

    // MARK: Pages

    public func page(_ pageID: String) -> BookPageRecord? {
        guard let data = try? Data(contentsOf: pageFolder(for: pageID).appendingPathComponent("page.json")) else { return nil }
        return try? BookPageRecord.decode(data)
    }

    public func isBuilt(_ pageID: String) -> Bool {
        FileManager.default.fileExists(atPath: pageFolder(for: pageID).appendingPathComponent("manifest.json").path)
    }

    /// Saves the placements, and the built page when given. Without a page,
    /// an existing built page is kept.
    public func save(_ record: BookPageRecord, page: BuiltDrawnPage? = nil) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: pagesFolder, withIntermediateDirectories: true)
        let destination = pageFolder(for: record.pageID)
        let incoming = pagesFolder.appendingPathComponent(".incoming-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: incoming, withIntermediateDirectories: true)
        do {
            try record.encode().write(to: incoming.appendingPathComponent("page.json"))
            if let page {
                try page.svg.write(to: incoming.appendingPathComponent("\(page.pageID).svg"))
                try page.manifest.write(to: incoming.appendingPathComponent("manifest.json"))
            } else if fm.fileExists(atPath: destination.path) {
                for name in ["\(record.pageID).svg", "manifest.json"] {
                    let old = destination.appendingPathComponent(name)
                    if fm.fileExists(atPath: old.path) { try fm.copyItem(at: old, to: incoming.appendingPathComponent(name)) }
                }
            }
            if fm.fileExists(atPath: destination.path) {
                _ = try fm.replaceItemAt(destination, withItemAt: incoming)
            } else {
                try fm.moveItem(at: incoming, to: destination)
            }
        } catch {
            try? fm.removeItem(at: incoming)
            throw error
        }
    }

    public func deletePage(_ pageID: String) throws {
        try FileManager.default.removeItem(at: pageFolder(for: pageID))
    }
}
