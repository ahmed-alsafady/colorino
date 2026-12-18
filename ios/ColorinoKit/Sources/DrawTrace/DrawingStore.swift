import Foundation

/// Drawn pages on disk: one folder per page under `root` holding
/// drawing.json and, once built, the page's SVG and manifest
/// (spec/drawn-pages-v1.md §2). Folders are written atomically.
public struct DrawingStore: Sendable {
    public let root: URL

    public init(root: URL) {
        self.root = root
    }

    /// Application Support/DrawnPages, backed up like the child's artwork.
    public static func defaultRoot() throws -> URL {
        try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("DrawnPages", isDirectory: true)
    }

    /// `drawn_` and 12 random lower-case hex digits.
    public static func newPageID() -> String {
        var generator = SystemRandomNumberGenerator()
        let digits = (0 ..< 12).map { _ in String(Int.random(in: 0 ..< 16, using: &generator), radix: 16) }
        return "drawn_" + digits.joined()
    }

    public func folder(for pageID: String) -> URL {
        root.appendingPathComponent(pageID, isDirectory: true)
    }

    public func record(_ pageID: String) -> DrawingRecord? {
        guard let data = try? Data(contentsOf: folder(for: pageID).appendingPathComponent("drawing.json")) else { return nil }
        return try? DrawingRecord.decode(data)
    }

    /// True once the page has been built (it can be colored).
    public func isBuilt(_ pageID: String) -> Bool {
        FileManager.default.fileExists(atPath: folder(for: pageID).appendingPathComponent("manifest.json").path)
    }

    /// Saves the drawing, and the built page when given. Without a page, an
    /// existing built page is kept as it is.
    public func save(_ record: DrawingRecord, page: BuiltDrawnPage? = nil) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        let destination = folder(for: record.pageID)
        let incoming = root.appendingPathComponent(".incoming-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: incoming, withIntermediateDirectories: true)
        do {
            try record.encode().write(to: incoming.appendingPathComponent("drawing.json"))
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

    /// Every drawing, newest change first. Unreadable folders are skipped.
    public func records() -> [DrawingRecord] {
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) else { return [] }
        return entries
            .filter { !$0.lastPathComponent.hasPrefix(".") }
            .compactMap { record($0.lastPathComponent) }
            .sorted { ($0.updatedAt, $0.pageID) > ($1.updatedAt, $1.pageID) }
    }

    public func delete(_ pageID: String) throws {
        try FileManager.default.removeItem(at: folder(for: pageID))
    }
}
