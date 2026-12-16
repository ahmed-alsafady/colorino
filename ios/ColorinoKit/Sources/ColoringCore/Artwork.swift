import Foundation

/// A saved coloring of one illustration (spec/artwork-format-v1.md §1).
/// Reading and writing go through `ArtworkCodec`, which validates and keeps
/// unknown fields.
public struct Artwork: Equatable, Sendable {
    public static let schemaVersion = 1

    public var artworkID: String
    public var illustrationID: String
    public var illustrationVersion: Int
    /// `[0, 0, W, H]` of the illustration version the strokes were drawn on.
    public var viewBox: [Double]
    /// UTC ISO-8601 strings, kept verbatim so a round trip changes nothing.
    public var createdAt: String
    public var updatedAt: String
    public var fills: [String: RGBColor]
    public var strokes: [Stroke]
    public var orphaned: Orphaned
    public var strokesNeedReview: Bool?
    public var extra: [String: JSONValue]

    public struct Orphaned: Equatable, Sendable {
        public var fills: [String: RGBColor]
        public var strokes: [Stroke]
        public var extra: [String: JSONValue]

        public init(fills: [String: RGBColor] = [:], strokes: [Stroke] = [], extra: [String: JSONValue] = [:]) {
            self.fills = fills
            self.strokes = strokes
            self.extra = extra
        }
    }

    public init(
        artworkID: String = UUID().uuidString.lowercased(),
        illustrationID: String,
        illustrationVersion: Int,
        viewBox: [Double],
        createdAt: String,
        updatedAt: String,
        fills: [String: RGBColor] = [:],
        strokes: [Stroke] = [],
        orphaned: Orphaned = Orphaned(),
        strokesNeedReview: Bool? = nil,
        extra: [String: JSONValue] = [:]
    ) {
        self.artworkID = artworkID
        self.illustrationID = illustrationID
        self.illustrationVersion = illustrationVersion
        self.viewBox = viewBox
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.fills = fills
        self.strokes = strokes
        self.orphaned = orphaned
        self.strokesNeedReview = strokesNeedReview
        self.extra = extra
    }

    static let knownKeys: Set<String> = [
        "schema_version", "artwork_id", "illustration_id", "illustration_version", "view_box",
        "created_at", "updated_at", "fills", "strokes", "orphaned", "strokes_need_review",
    ]

    public func toJSON() -> JSONValue {
        var object = extra
        object["schema_version"] = .number(Double(Artwork.schemaVersion))
        object["artwork_id"] = .string(artworkID)
        object["illustration_id"] = .string(illustrationID)
        object["illustration_version"] = .number(Double(illustrationVersion))
        object["view_box"] = .array(viewBox.map { .number($0) })
        object["created_at"] = .string(createdAt)
        object["updated_at"] = .string(updatedAt)
        object["fills"] = Self.fillsJSON(fills)
        object["strokes"] = .array(strokes.map { $0.toJSON() })
        var orphanedObject = orphaned.extra
        orphanedObject["fills"] = Self.fillsJSON(orphaned.fills)
        orphanedObject["strokes"] = .array(orphaned.strokes.map { $0.toJSON() })
        object["orphaned"] = .object(orphanedObject)
        if let strokesNeedReview { object["strokes_need_review"] = .bool(strokesNeedReview) }
        return .object(object)
    }

    static func fillsJSON(_ fills: [String: RGBColor]) -> JSONValue {
        .object(fills.mapValues { .string($0.hex) })
    }
}
