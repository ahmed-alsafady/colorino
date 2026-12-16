import Foundation

/// A finding while reading artwork. Codes match spec/fixtures/artwork/expectations.json.
public struct ArtworkIssue: Equatable, Sendable, CustomStringConvertible {
    public let code: String
    public let message: String

    public var description: String { "\(code): \(message)" }
}

public enum ArtworkReadError: Error, Equatable, Sendable {
    /// Not parseable JSON (corrupt or truncated): fall back to artwork.prev.json.
    case unreadable
    /// Written by a newer app (`artwork.newer_schema`): do not open or overwrite.
    case newerSchema(Int)
    /// Readable JSON that breaks the format.
    case invalid([ArtworkIssue])
}

/// Reads and writes artwork JSON with the same rules as the JSON Schema and
/// the reference implementation in tools/content-pipeline/src/artwork.ts.
public enum ArtworkCodec {

    public static func decode(_ data: Data) throws(ArtworkReadError) -> Artwork {
        let json: JSONValue
        do {
            json = try JSONValue.parse(data)
        } catch {
            throw .unreadable
        }
        return try decode(json)
    }

    public static func decode(_ json: JSONValue) throws(ArtworkReadError) -> Artwork {
        if let version = json.objectValue?["schema_version"]?.intValue, version > Artwork.schemaVersion {
            throw .newerSchema(version)
        }
        var reader = Reader()
        let artwork = reader.artwork(json)
        if let artwork, reader.issues.isEmpty { return artwork }
        throw .invalid(reader.issues)
    }

    public static func encode(_ artwork: Artwork) throws -> Data {
        try artwork.toJSON().serialized()
    }

    // MARK: - Validating reader

    private struct Reader {
        var issues: [ArtworkIssue] = []

        mutating func schema(_ message: String) {
            issues.append(ArtworkIssue(code: "artwork.schema", message: message))
        }

        mutating func artwork(_ json: JSONValue) -> Artwork? {
            guard let object = json.objectValue else {
                schema("Artwork must be a JSON object.")
                return nil
            }
            if object["schema_version"]?.intValue != Artwork.schemaVersion { schema("schema_version must be 1.") }
            let artworkID = uuid(object["artwork_id"], "artwork_id")
            let illustrationID = string(object["illustration_id"], "illustration_id", valid: Identifier.isIllustrationID)
            let illustrationVersion = positiveInt(object["illustration_version"], "illustration_version")
            let viewBox = viewBox(object["view_box"])
            let createdAt = timestamp(object["created_at"], "created_at")
            let updatedAt = timestamp(object["updated_at"], "updated_at")
            let fills = fills(object["fills"], "fills")
            let strokes = strokes(object["strokes"], "strokes")
            var orphaned: Artwork.Orphaned?
            if let orphanedObject = object["orphaned"]?.objectValue {
                let orphanFills = self.fills(orphanedObject["fills"], "orphaned.fills")
                let orphanStrokes = self.strokes(orphanedObject["strokes"], "orphaned.strokes")
                if let orphanFills, let orphanStrokes {
                    orphaned = Artwork.Orphaned(
                        fills: orphanFills,
                        strokes: orphanStrokes,
                        extra: orphanedObject.filter { $0.key != "fills" && $0.key != "strokes" }
                    )
                }
            } else {
                schema("orphaned must be an object.")
            }
            var strokesNeedReview: Bool?
            if let value = object["strokes_need_review"] {
                if let flag = value.boolValue { strokesNeedReview = flag } else { schema("strokes_need_review must be a boolean.") }
            }

            if let strokes, let orphaned {
                var seen = Set<String>()
                for stroke in strokes + orphaned.strokes {
                    if !seen.insert(stroke.id).inserted {
                        issues.append(ArtworkIssue(code: "artwork.duplicate_stroke_id", message: "Stroke id \(stroke.id) appears twice."))
                    }
                }
            }

            guard let artworkID, let illustrationID, let illustrationVersion, let viewBox, let createdAt, let updatedAt,
                  let fills, let strokes, let orphaned
            else { return nil }
            return Artwork(
                artworkID: artworkID,
                illustrationID: illustrationID,
                illustrationVersion: illustrationVersion,
                viewBox: viewBox,
                createdAt: createdAt,
                updatedAt: updatedAt,
                fills: fills,
                strokes: strokes,
                orphaned: orphaned,
                strokesNeedReview: strokesNeedReview,
                extra: object.filter { !Artwork.knownKeys.contains($0.key) }
            )
        }

        mutating func string(_ value: JSONValue?, _ name: String, valid: ((String) -> Bool)? = nil) -> String? {
            guard let text = value?.stringValue else {
                schema("\(name) must be a string.")
                return nil
            }
            if let valid, !valid(text) {
                schema("\(name) \"\(text)\" has the wrong format.")
                return nil
            }
            return text
        }

        mutating func uuid(_ value: JSONValue?, _ name: String) -> String? {
            guard let text = string(value, name) else { return nil }
            guard UUID(uuidString: text) != nil else {
                schema("\(name) must be a UUID.")
                return nil
            }
            return text
        }

        mutating func positiveInt(_ value: JSONValue?, _ name: String) -> Int? {
            guard let number = value?.intValue, number >= 1 else {
                schema("\(name) must be a positive integer.")
                return nil
            }
            return number
        }

        mutating func timestamp(_ value: JSONValue?, _ name: String) -> String? {
            guard let text = string(value, name) else { return nil }
            guard Timestamp.parse(text) != nil else {
                schema("\(name) must be an ISO-8601 date-time with a time zone.")
                return nil
            }
            return text
        }

        mutating func viewBox(_ value: JSONValue?) -> [Double]? {
            guard let items = value?.arrayValue, items.count == 4 else {
                schema("view_box must be [0, 0, W, H].")
                return nil
            }
            let numbers = items.compactMap(\.numberValue)
            guard numbers.count == 4, numbers[0] == 0, numbers[1] == 0, numbers[2] > 0, numbers[3] > 0 else {
                schema("view_box must be [0, 0, W, H] with positive W and H.")
                return nil
            }
            return numbers
        }

        mutating func fills(_ value: JSONValue?, _ name: String) -> [String: RGBColor]? {
            guard let object = value?.objectValue else {
                schema("\(name) must be an object.")
                return nil
            }
            var fills: [String: RGBColor] = [:]
            var ok = true
            for (region, colorValue) in object {
                if !Identifier.isRegionID(region) {
                    schema("\(name) key \"\(region)\" is not a valid region id.")
                    ok = false
                }
                guard let hex = colorValue.stringValue, let color = RGBColor(hex: hex) else {
                    schema("\(name).\(region) must be #RRGGBB.")
                    ok = false
                    continue
                }
                fills[region] = color
            }
            return ok ? fills : nil
        }

        mutating func strokes(_ value: JSONValue?, _ name: String) -> [Stroke]? {
            guard let items = value?.arrayValue else {
                schema("\(name) must be an array.")
                return nil
            }
            var strokes: [Stroke] = []
            var ok = true
            for (index, item) in items.enumerated() {
                if let stroke = stroke(item, "\(name)[\(index)]") { strokes.append(stroke) } else { ok = false }
            }
            return ok ? strokes : nil
        }

        mutating func stroke(_ value: JSONValue, _ name: String) -> Stroke? {
            guard let object = value.objectValue else {
                schema("\(name) must be an object.")
                return nil
            }
            let id = uuid(object["id"], "\(name).id")
            var tool: Stroke.Tool?
            if let raw = object["tool"]?.stringValue, let parsed = Stroke.Tool(rawValue: raw) { tool = parsed } else { schema("\(name).tool must be brush or eraser.") }
            let regionID = string(object["region_id"], "\(name).region_id", valid: Identifier.isRegionID)
            var color: RGBColor?
            var colorOK = true
            switch object["color"] {
            case .null?:
                if tool == .brush {
                    schema("\(name): a brush stroke needs a color.")
                    colorOK = false
                }
            case let .string(hex)?:
                if let parsed = RGBColor(hex: hex) { color = parsed } else {
                    schema("\(name).color must be #RRGGBB or null.")
                    colorOK = false
                }
                if tool == .eraser {
                    schema("\(name): an eraser stroke has color null.")
                    colorOK = false
                }
            default:
                schema("\(name).color is required (#RRGGBB, or null for the eraser).")
                colorOK = false
            }
            var width: Double?
            if let number = object["width"]?.numberValue, number > 0 { width = number } else { schema("\(name).width must be greater than 0.") }
            var points: [Double]?
            if let items = object["points"]?.arrayValue {
                let numbers = items.compactMap(\.numberValue)
                if numbers.count != items.count || items.count < 2 || items.count > 2 * Stroke.maxPoints {
                    schema("\(name).points must hold 2 to \(2 * Stroke.maxPoints) numbers.")
                } else if items.count % 2 != 0 {
                    issues.append(ArtworkIssue(code: "artwork.points_odd", message: "\(name).points must hold x,y pairs."))
                } else {
                    points = numbers
                }
            } else {
                schema("\(name).points must be an array.")
            }
            guard let id, let tool, let regionID, colorOK, let width, let points else { return nil }
            return Stroke(
                id: id, tool: tool, regionID: regionID, color: color, width: width, points: points,
                extra: object.filter { !Stroke.knownKeys.contains($0.key) }
            )
        }
    }
}

/// ISO-8601 timestamps as the spec uses them (UTC, `Z`, optional fractional seconds).
public enum Timestamp {
    public static func parse(_ text: String) -> Date? {
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        if let date = plain.date(from: text) { return date }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fractional.date(from: text)
    }

    public static func string(from date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        formatter.timeZone = TimeZone(identifier: "UTC")
        return formatter.string(from: date)
    }
}
