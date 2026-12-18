import Foundation

/// `name-page.json`, kept beside a stored name page (spec/name-pages-v1.md §8).
public struct NamePageRecord: Codable, Equatable, Sendable {
    public enum Source: String, Codable, Sendable {
        case free
        case purchase
    }

    public var namePageVersion = 1
    public let pageID: String
    public let template: String
    public let templateVersion: Int
    public let names: [String]
    public let script: NameScript
    public let source: Source
    public let createdAt: String
    public var transactionID: String?
    /// `NameFont.id`; records from before fonts could be chosen read as the default.
    public let font: String

    enum CodingKeys: String, CodingKey {
        case template, names, script, source, font
        case namePageVersion = "name_page_version"
        case pageID = "page_id"
        case templateVersion = "template_version"
        case createdAt = "created_at"
        case transactionID = "transaction_id"
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        namePageVersion = try c.decode(Int.self, forKey: .namePageVersion)
        pageID = try c.decode(String.self, forKey: .pageID)
        template = try c.decode(String.self, forKey: .template)
        templateVersion = try c.decode(Int.self, forKey: .templateVersion)
        names = try c.decode([String].self, forKey: .names)
        script = try c.decode(NameScript.self, forKey: .script)
        source = try c.decode(Source.self, forKey: .source)
        createdAt = try c.decode(String.self, forKey: .createdAt)
        transactionID = try c.decodeIfPresent(String.self, forKey: .transactionID)
        font = try c.decodeIfPresent(String.self, forKey: .font) ?? NameFont.defaultID
    }

    public init(pageID: String, template: String, templateVersion: Int, names: [String], script: NameScript, source: Source, createdAt: Date, transactionID: String? = nil, font: String = NameFont.defaultID) {
        self.pageID = pageID
        self.template = template
        self.templateVersion = templateVersion
        self.names = names
        self.script = script
        self.source = source
        self.createdAt = ISO8601DateFormatter().string(from: createdAt)
        self.transactionID = transactionID
        self.font = font
    }
}

/// Generated name pages on disk: one folder per page under `root`, holding
/// the profile SVG, its manifest and `name-page.json`. Folders are named by
/// page id, never by the name (spec/name-pages-v1.md §7–§8).
public struct NamePageStore: Sendable {
    public let root: URL

    public init(root: URL) {
        self.root = root
    }

    /// Application Support/NamePages, backed up like the child's artwork.
    public static func defaultRoot() throws -> URL {
        try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("NamePages", isDirectory: true)
    }

    /// A page id for a custom page: `name_u_` and 12 random hex digits.
    public static func newPageID() -> String {
        var generator = SystemRandomNumberGenerator()
        let digits = (0 ..< 12).map { _ in String(Int.random(in: 0 ..< 16, using: &generator), radix: 16) }
        return "name_u_" + digits.joined()
    }

    public func folder(for pageID: String) -> URL {
        root.appendingPathComponent(pageID, isDirectory: true)
    }

    public func exists(_ pageID: String) -> Bool {
        FileManager.default.fileExists(atPath: folder(for: pageID).appendingPathComponent("manifest.json").path)
    }

    /// Writes the page into a temporary folder, then moves it into place, so
    /// a page is either complete or absent.
    public func save(_ page: GeneratedNamePage, record: NamePageRecord) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        let incoming = root.appendingPathComponent(".incoming-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: incoming, withIntermediateDirectories: true)
        do {
            try page.svg.write(to: incoming.appendingPathComponent("\(page.pageID).svg"))
            try page.manifest.write(to: incoming.appendingPathComponent("manifest.json"))
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            try encoder.encode(record).write(to: incoming.appendingPathComponent("name-page.json"))
            let destination = folder(for: page.pageID)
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

    /// Every stored page's record, oldest first. Unreadable folders are skipped.
    public func records() -> [NamePageRecord] {
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) else { return [] }
        return entries
            .filter { !$0.lastPathComponent.hasPrefix(".") }
            .compactMap { url in
                guard let data = try? Data(contentsOf: url.appendingPathComponent("name-page.json")) else { return nil }
                return try? JSONDecoder().decode(NamePageRecord.self, from: data)
            }
            .sorted { ($0.createdAt, $0.pageID) < ($1.createdAt, $1.pageID) }
    }

    public func delete(_ pageID: String) throws {
        try FileManager.default.removeItem(at: folder(for: pageID))
    }
}
