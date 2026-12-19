import ColoringCore
import Foundation

private func timestamp(_ date: Date) -> String {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime]
    return formatter.string(from: date)
}

/// A book of the child's own pages (spec/book-pages-v1.md §6.1). Unknown
/// fields are kept when it is written back.
public struct BookRecord: Sendable, Equatable, Identifiable {
    public static let maxPages = 30
    public static let colors = ["peach", "sky", "mint", "butter", "lavender"]

    public var bookID: String
    public var title: String?
    public var color: String
    public var pages: [String]
    public var createdAt: String
    public var updatedAt: String
    var extra: [String: JSONValue] = [:]

    public var id: String { bookID }

    public init(bookID: String, title: String? = nil, color: String, pages: [String] = [], now: Date = Date()) {
        self.bookID = bookID
        self.title = title
        self.color = color
        self.pages = pages
        createdAt = timestamp(now)
        updatedAt = createdAt
    }

    public static func now() -> String { timestamp(Date()) }

    public enum DecodeError: Error {
        case invalid(String)
        case unsupportedVersion(Int)
    }

    public static func decode(_ data: Data) throws -> BookRecord {
        guard case let .object(o) = try JSONValue.parse(data) else { throw DecodeError.invalid("not an object") }
        guard case let .number(version)? = o["book_version"] else { throw DecodeError.invalid("book_version") }
        guard version == 1 else { throw DecodeError.unsupportedVersion(Int(version)) }
        guard case let .string(id)? = o["book_id"], id.hasPrefix("book_") else { throw DecodeError.invalid("book_id") }
        guard case let .array(rawPages)? = o["pages"] else { throw DecodeError.invalid("pages") }
        guard case let .string(created)? = o["created_at"], case let .string(updated)? = o["updated_at"] else { throw DecodeError.invalid("dates") }
        var color = "peach"
        if case let .string(c)? = o["color"], colors.contains(c) { color = c }
        var record = BookRecord(bookID: id, color: color)
        if case let .string(t)? = o["title"], !t.isEmpty { record.title = t }
        record.pages = rawPages.compactMap { if case let .string(s) = $0, s.hasPrefix("bookpage_") { s } else { nil } }
        record.createdAt = created
        record.updatedAt = updated
        var extra = o
        for key in ["book_version", "book_id", "title", "color", "pages", "created_at", "updated_at"] { extra[key] = nil }
        record.extra = extra
        return record
    }

    public func encode() throws -> Data {
        var o = extra
        o["book_version"] = .number(1)
        o["book_id"] = .string(bookID)
        if let title, !title.isEmpty { o["title"] = .string(title) }
        o["color"] = .string(color)
        o["pages"] = .array(pages.map { .string($0) })
        o["created_at"] = .string(createdAt)
        o["updated_at"] = .string(updatedAt)
        return try JSONValue.object(o).serialized(pretty: false)
    }
}

/// One page of a book: the pictures on it (spec §6.2).
public struct BookPageRecord: Sendable, Equatable, Identifiable {
    public var pageID: String
    public var bookID: String
    /// Version of the built page; 0 before the first build.
    public var pageVersion: Int
    public var pieces: [Placement]
    /// The placements the built page was made from (nil before the first build).
    public var builtPieces: [Placement]?
    public var createdAt: String
    public var updatedAt: String
    var extra: [String: JSONValue] = [:]

    public var id: String { pageID }

    public init(pageID: String, bookID: String, pieces: [Placement] = [], now: Date = Date()) {
        self.pageID = pageID
        self.bookID = bookID
        pageVersion = 0
        self.pieces = pieces
        createdAt = timestamp(now)
        updatedAt = createdAt
    }

    public enum DecodeError: Error {
        case invalid(String)
        case unsupportedVersion(Int)
    }

    public static func decode(_ data: Data) throws -> BookPageRecord {
        guard case let .object(o) = try JSONValue.parse(data) else { throw DecodeError.invalid("not an object") }
        guard case let .number(version)? = o["book_page_version"] else { throw DecodeError.invalid("book_page_version") }
        guard version == 1 else { throw DecodeError.unsupportedVersion(Int(version)) }
        guard case let .string(id)? = o["page_id"], id.hasPrefix("bookpage_") else { throw DecodeError.invalid("page_id") }
        guard case let .string(book)? = o["book_id"] else { throw DecodeError.invalid("book_id") }
        guard case let .number(pageVersion)? = o["page_version"] else { throw DecodeError.invalid("page_version") }
        guard case let .array(raw)? = o["pieces"] else { throw DecodeError.invalid("pieces") }
        guard case let .string(created)? = o["created_at"], case let .string(updated)? = o["updated_at"] else { throw DecodeError.invalid("dates") }
        var record = BookPageRecord(pageID: id, bookID: book, pieces: try placements(raw))
        record.pageVersion = Int(pageVersion)
        if case let .array(built)? = o["built_pieces"] { record.builtPieces = try placements(built) }
        record.createdAt = created
        record.updatedAt = updated
        var extra = o
        for key in ["book_page_version", "page_id", "book_id", "page_version", "pieces", "built_pieces", "created_at", "updated_at"] { extra[key] = nil }
        record.extra = extra
        return record
    }

    static func placements(_ raw: [JSONValue]) throws -> [Placement] {
        try raw.map { value in
            guard case let .object(o) = value, case let .string(piece)? = o["piece"],
                  case let .number(x)? = o["x"], case let .number(y)? = o["y"], case let .number(size)? = o["size"]
            else { throw DecodeError.invalid("placement") }
            var turn = 0
            if case let .number(t)? = o["turn"] { turn = Int(t) }
            var flip = false
            if case let .bool(f)? = o["flip"] { flip = f }
            return Placement(piece: piece, x: Int(x), y: Int(y), size: Int(size), turn: turn, flip: flip)
        }
    }

    static func encode(_ placements: [Placement]) -> JSONValue {
        .array(placements.map { p in
            .object([
                "piece": .string(p.piece),
                "x": .number(Double(p.x)),
                "y": .number(Double(p.y)),
                "size": .number(Double(p.size)),
                "turn": .number(Double(p.turn)),
                "flip": .bool(p.flip),
            ])
        })
    }

    public func encode() throws -> Data {
        var o = extra
        o["book_page_version"] = .number(1)
        o["page_id"] = .string(pageID)
        o["book_id"] = .string(bookID)
        o["page_version"] = .number(Double(pageVersion))
        o["pieces"] = Self.encode(pieces)
        if let builtPieces { o["built_pieces"] = Self.encode(builtPieces) }
        o["created_at"] = .string(createdAt)
        o["updated_at"] = .string(updatedAt)
        return try JSONValue.object(o).serialized(pretty: false)
    }
}
