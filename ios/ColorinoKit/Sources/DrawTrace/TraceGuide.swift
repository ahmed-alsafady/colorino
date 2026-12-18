import ColoringCore
import Foundation

/// A trace page's level (spec/trace-pages-v1.md).
public enum TraceLevel: String, Codable, Sendable {
    /// Dotted lines, for little ones.
    case dots
    /// 1-2-3 numbered stops joined by straight lines.
    case numbers
}

/// One guide line: a polyline in SVG units, closed or open (spec §3).
/// Which Draw-tab shelf a trace page sits on (spec §2).
public enum TraceShelf: String, Codable, Sendable {
    case pictures, abc, arabic
}

public struct GuideLine: Equatable, Sendable {
    public let points: [Point]
    public let closed: Bool

    public init(points: [Point], closed: Bool) {
        self.points = points
        self.closed = closed
    }

    /// The straight pieces, the closing piece included.
    public var pieces: [(Point, Point)] {
        var out: [(Point, Point)] = []
        for k in points.indices.dropFirst() { out.append((points[k - 1], points[k])) }
        if closed, points.count > 2, let last = points.last { out.append((last, points[0])) }
        return out
    }

    public var length: Double {
        pieces.reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) }
    }

    /// The point at arc length `s` from the first point.
    public func point(at s: Double) -> Point {
        var rest = s
        let all = pieces
        for (a, b) in all {
            let l = hypot(b.x - a.x, b.y - a.y)
            if rest <= l && l > 0 {
                let t = rest / l
                return Point(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
            }
            rest -= l
        }
        return all.last?.1 ?? points[0]
    }

    /// Points every `spacing` along the line (spec §4.1).
    public func spacedPoints(_ spacing: Double) -> [Point] {
        let total = length
        let n = Int((total / spacing).rounded(.down))
        var out: [Point] = []
        for k in 0 ... max(0, n) {
            let s = Double(k) * spacing
            if closed && k > 0 && total - s < spacing / 2 { break }
            out.append(point(at: s))
        }
        if !closed, total - Double(n) * spacing >= spacing / 2, let end = points.last {
            out.append(end)
        }
        return out
    }

    /// The dots a child follows on a `dots` page.
    public var dots: [Point] { spacedPoints(TraceRules.dotSpacing) }
    /// The hidden checkpoints (spec §5).
    public var checkpoints: [Point] { spacedPoints(TraceRules.sampleSpacing) }

    /// How many checkpoints the child's ink covers (spec §5).
    public func coverage(of strokes: [[Point]], tolerance: Double = TraceRules.tolerance) -> (covered: Int, total: Int) {
        let samples = checkpoints
        let t2 = tolerance * tolerance
        var covered = 0
        for p in samples where strokes.contains(where: { Self.distance2(p, to: $0) <= t2 }) {
            covered += 1
        }
        return (covered, samples.count)
    }

    public func isTraced(by strokes: [[Point]], tolerance: Double = TraceRules.tolerance) -> Bool {
        let (covered, total) = coverage(of: strokes, tolerance: tolerance)
        return total > 0 && covered * 100 >= TraceRules.donePercent * total
    }

    static func distance2(_ p: Point, to stroke: [Point]) -> Double {
        guard let first = stroke.first else { return .infinity }
        if stroke.count == 1 {
            let ex = p.x - first.x
            let ey = p.y - first.y
            return ex * ex + ey * ey
        }
        var best = Double.infinity
        for k in stroke.indices.dropFirst() {
            let a = stroke[k - 1]
            let b = stroke[k]
            let dx = b.x - a.x
            let dy = b.y - a.y
            let len2 = dx * dx + dy * dy
            best = min(best, DrawnRegions.distance2(p.x, p.y, a, dx, dy, len2))
        }
        return best
    }
}

/// The numbers of spec/trace-pages-v1.md §4–§5.
public enum TraceRules {
    public static let dotSpacing = 40.0
    public static let dotRadius = 10.0
    public static let startRadius = 20.0
    public static let stopRadius = 14.0
    public static let numberOffset = 44.0
    public static let numberSize = 52.0
    public static let sampleSpacing = 12.0
    public static let tolerance = 40.0
    public static let donePercent = 85
    public static let inkWidth = 24.0

    /// Where each stop's number goes on a `numbers` page (spec §4.2).
    public static func numberPositions(_ lines: [GuideLine]) -> [Point] {
        let stops = lines.flatMap(\.points)
        guard !stops.isEmpty else { return [] }
        let cx = stops.reduce(0) { $0 + $1.x } / Double(stops.count)
        let cy = stops.reduce(0) { $0 + $1.y } / Double(stops.count)
        return stops.map { p in
            let dx = p.x - cx
            let dy = p.y - cy
            let d = hypot(dx, dy)
            if d < 1e-9 { return Point(x: p.x, y: p.y - numberOffset) }
            return Point(x: p.x + numberOffset * dx / d, y: p.y + numberOffset * dy / d)
        }
    }
}

/// trace.json beside a trace page (spec/trace-pages-v1.md §3).
public struct TracePage: Equatable, Sendable {
    public let pageID: String
    public let version: Int
    public let level: TraceLevel
    public let lines: [GuideLine]

    public init(pageID: String, version: Int, level: TraceLevel, lines: [GuideLine]) {
        self.pageID = pageID
        self.version = version
        self.level = level
        self.lines = lines
    }

    private struct File: Decodable {
        struct Line: Decodable {
            let closed: Bool
            let points: [[Double]]
        }

        let traceVersion: Int
        let pageID: String
        let version: Int
        let level: TraceLevel
        let lines: [Line]

        enum CodingKeys: String, CodingKey {
            case version, level, lines
            case traceVersion = "trace_version"
            case pageID = "page_id"
        }
    }

    public enum DecodeError: Error {
        case unsupportedVersion(Int)
        case invalid
    }

    public static func decode(_ data: Data) throws -> TracePage {
        let file = try JSONDecoder().decode(File.self, from: data)
        guard file.traceVersion == 1 else { throw DecodeError.unsupportedVersion(file.traceVersion) }
        let lines = try file.lines.map { line -> GuideLine in
            let points = try line.points.map { pair -> Point in
                guard pair.count == 2 else { throw DecodeError.invalid }
                return Point(x: pair[0], y: pair[1])
            }
            guard points.count >= 2 else { throw DecodeError.invalid }
            return GuideLine(points: points, closed: line.closed)
        }
        guard !lines.isEmpty else { throw DecodeError.invalid }
        return TracePage(pageID: file.pageID, version: file.version, level: file.level, lines: lines)
    }

    /// The pages in shelf order, from trace-pages.json (spec §2).
    public static func decodeList(_ data: Data) throws -> [(pageID: String, level: TraceLevel, shelf: TraceShelf)] {
        struct List: Decodable {
            struct Entry: Decodable {
                let pageID: String
                let level: TraceLevel
                let shelf: TraceShelf?
                enum CodingKeys: String, CodingKey {
                    case level, shelf
                    case pageID = "page_id"
                }
            }

            let tracePagesVersion: Int
            let pages: [Entry]
            enum CodingKeys: String, CodingKey {
                case pages
                case tracePagesVersion = "trace_pages_version"
            }
        }
        let list = try JSONDecoder().decode(List.self, from: data)
        guard list.tracePagesVersion == 1 else { throw DecodeError.unsupportedVersion(list.tracePagesVersion) }
        return list.pages.map { ($0.pageID, $0.level, $0.shelf ?? .pictures) }
    }
}

/// Tracing one page: which line is current, the child's ink per line, and
/// when the page is finished (spec §5). Pure state; the screen draws it.
public struct TraceSession: Sendable {
    public let page: TracePage
    /// Index of the line being traced; equal to the line count when finished.
    public private(set) var current = 0
    /// Ink strokes per line, in SVG units.
    public private(set) var ink: [[[Point]]]

    public init(page: TracePage) {
        self.page = page
        ink = Array(repeating: [], count: page.lines.count)
    }

    public var isFinished: Bool { current >= page.lines.count }

    public var currentLine: GuideLine? { isFinished ? nil : page.lines[current] }

    /// Adds a finished ink stroke to the current line and checks it.
    /// Returns true when this stroke finished the line.
    @discardableResult
    public mutating func add(_ stroke: [Point]) -> Bool {
        guard !isFinished, !stroke.isEmpty else { return false }
        ink[current].append(stroke)
        if page.lines[current].isTraced(by: ink[current]) {
            current += 1
            return true
        }
        return false
    }

    /// Removes the current line's last stroke. False when there was none.
    @discardableResult
    public mutating func undo() -> Bool {
        guard !isFinished, !ink[current].isEmpty else { return false }
        ink[current].removeLast()
        return true
    }

    /// Every ink stroke, for drawing.
    public var allInk: [[Point]] { ink.flatMap { $0 } }
}
