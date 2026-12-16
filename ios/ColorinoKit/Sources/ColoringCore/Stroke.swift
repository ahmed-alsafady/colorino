import Foundation

/// One brush or eraser stroke (spec/schemas/stroke-v1.schema.json).
public struct Stroke: Equatable, Sendable {
    public enum Tool: String, Sendable {
        case brush
        case eraser
    }

    public static let maxPoints = 4_000

    public var id: String
    public var tool: Tool
    public var regionID: String
    /// Brush color; nil for the eraser, which paints the region's current fill.
    public var color: RGBColor?
    /// Width in SVG units.
    public var width: Double
    /// Flat `[x0, y0, x1, y1, ...]` in SVG units.
    public var points: [Double]
    /// Fields this app version does not know, kept so they survive a save.
    public var extra: [String: JSONValue]

    public init(
        id: String = UUID().uuidString.lowercased(),
        tool: Tool,
        regionID: String,
        color: RGBColor?,
        width: Double,
        points: [Double],
        extra: [String: JSONValue] = [:]
    ) {
        self.id = id
        self.tool = tool
        self.regionID = regionID
        self.color = color
        self.width = width
        self.points = points
        self.extra = extra
    }

    static let knownKeys: Set<String> = ["id", "tool", "region_id", "color", "width", "points"]

    public func toJSON() -> JSONValue {
        var object = extra
        object["id"] = .string(id)
        object["tool"] = .string(tool.rawValue)
        object["region_id"] = .string(regionID)
        object["color"] = color.map { .string($0.hex) } ?? .null
        object["width"] = .number(width)
        object["points"] = .array(points.map { .number($0) })
        return .object(object)
    }
}
