import ColoringCore
import Foundation

/// drawing.json beside a drawn page (spec/drawn-pages-v1.md §3). Unknown
/// top-level fields are kept when the record is written back.
public struct DrawingRecord: Sendable, Equatable {
    public static let thinWidth = 12.0
    public static let thickWidth = 24.0
    public static let maxLines = 500
    public static let maxPoints = 2000

    public var pageID: String
    /// Version of the built page; 0 before the first build.
    public var pageVersion: Int
    public var lines: [PenLine]
    /// The lines the built page was made from, to move the coloring when
    /// the child draws more (spec §6). Nil before the first build.
    public var builtLines: [PenLine]?
    public var createdAt: String
    public var updatedAt: String
    var extra: [String: JSONValue] = [:]

    public init(pageID: String, pageVersion: Int = 0, lines: [PenLine] = [], createdAt: Date = Date()) {
        self.pageID = pageID
        self.pageVersion = pageVersion
        self.lines = lines
        let now = Self.timestamp(createdAt)
        self.createdAt = now
        updatedAt = now
    }

    public static func timestamp(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }

    public enum DecodeError: Error {
        case invalid(String)
        case unsupportedVersion(Int)
    }

    public static func decode(_ data: Data) throws -> DrawingRecord {
        guard case let .object(object) = try JSONValue.parse(data) else { throw DecodeError.invalid("not an object") }
        guard case let .number(version)? = object["drawing_version"] else { throw DecodeError.invalid("drawing_version") }
        guard version == 1 else { throw DecodeError.unsupportedVersion(Int(version)) }
        guard case let .string(pageID)? = object["page_id"], pageID.hasPrefix("drawn_") else { throw DecodeError.invalid("page_id") }
        guard case let .number(pageVersion)? = object["page_version"] else { throw DecodeError.invalid("page_version") }
        guard case let .array(rawLines)? = object["lines"] else { throw DecodeError.invalid("lines") }
        guard case let .string(created)? = object["created_at"], case let .string(updated)? = object["updated_at"] else {
            throw DecodeError.invalid("dates")
        }
        let lines = try decodeLines(rawLines)
        var builtLines: [PenLine]?
        if case let .array(rawBuilt)? = object["built_lines"] { builtLines = try decodeLines(rawBuilt) }
        var record = DrawingRecord(pageID: pageID, pageVersion: Int(pageVersion), lines: lines)
        record.builtLines = builtLines
        record.createdAt = created
        record.updatedAt = updated
        var extra = object
        for key in ["drawing_version", "page_id", "page_version", "lines", "built_lines", "created_at", "updated_at"] { extra[key] = nil }
        record.extra = extra
        return record
    }

    private static func decodeLines(_ rawLines: [JSONValue]) throws -> [PenLine] {
        var lines: [PenLine] = []
        for raw in rawLines {
            guard case let .object(line) = raw, case let .number(width)? = line["width"], case let .array(points)? = line["points"] else {
                throw DecodeError.invalid("line")
            }
            var pts: [Point] = []
            for p in points {
                guard case let .array(pair) = p, pair.count == 2, case let .number(x) = pair[0], case let .number(y) = pair[1] else {
                    throw DecodeError.invalid("point")
                }
                pts.append(Point(x: x, y: y))
            }
            guard !pts.isEmpty else { throw DecodeError.invalid("empty line") }
            lines.append(PenLine(width: width, points: pts))
        }
        return lines
    }

    private static func encodeLines(_ lines: [PenLine]) -> JSONValue {
        .array(lines.map { line in
            .object([
                "width": .number(line.width),
                "points": .array(line.points.map { .array([.number($0.x), .number($0.y)]) }),
            ])
        })
    }

    public func encode() throws -> Data {
        var object = extra
        object["drawing_version"] = .number(1)
        object["page_id"] = .string(pageID)
        object["page_version"] = .number(Double(pageVersion))
        object["lines"] = Self.encodeLines(lines)
        if let builtLines { object["built_lines"] = Self.encodeLines(builtLines) }
        object["created_at"] = .string(createdAt)
        object["updated_at"] = .string(updatedAt)
        return try JSONValue.object(object).serialized(pretty: false)
    }

    /// A point as stored: rounded to 1 decimal (spec §1).
    public static func stored(_ p: Point) -> Point {
        Point(x: (p.x * 10).rounded() / 10, y: (p.y * 10).rounded() / 10)
    }
}
