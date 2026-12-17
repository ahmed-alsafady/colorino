import Foundation

/// Stroke finishing rules (spec/artwork-format-v1.md §3.2–3.3), matching the
/// reference in tools/content-pipeline/src/geometry/stroke.ts exactly.
/// Points are flat arrays [x0, y0, x1, y1, ...] in SVG units.
public enum StrokeFinishing {
    public static let tolerance = 0.5

    /// Distance from p to the segment a–b (to a when they coincide). Uses
    /// sqrt, which IEEE 754 rounds the same on every platform.
    static func segmentDistance(_ px: Double, _ py: Double, _ ax: Double, _ ay: Double, _ bx: Double, _ by: Double) -> Double {
        let dx = bx - ax
        let dy = by - ay
        let len2 = dx * dx + dy * dy
        if len2 == 0 { return ((px - ax) * (px - ax) + (py - ay) * (py - ay)).squareRoot() }
        let t = max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / len2))
        let ex = px - (ax + t * dx)
        let ey = py - (ay + t * dy)
        return (ex * ex + ey * ey).squareRoot()
    }

    /// Ramer–Douglas–Peucker with segment distance; a point is kept only when
    /// strictly farther than `tolerance`; ties keep the lowest index.
    public static func simplify(_ points: [Double], tolerance: Double = tolerance) -> [Double] {
        let n = points.count / 2
        if n <= 2 { return points }
        var keep = [Bool](repeating: false, count: n)
        keep[0] = true
        keep[n - 1] = true
        var stack = [(0, n - 1)]
        while let range = stack.popLast() {
            let (first, last) = range
            var index = -1
            var maxDistance = tolerance
            var i = first + 1
            while i < last {
                let d = segmentDistance(
                    points[2 * i], points[2 * i + 1],
                    points[2 * first], points[2 * first + 1],
                    points[2 * last], points[2 * last + 1]
                )
                if d > maxDistance {
                    maxDistance = d
                    index = i
                }
                i += 1
            }
            if index >= 0 {
                keep[index] = true
                stack.append((first, index))
                stack.append((index, last))
            }
        }
        var out: [Double] = []
        out.reserveCapacity(points.count)
        for i in 0 ..< n where keep[i] {
            out.append(points[2 * i])
            out.append(points[2 * i + 1])
        }
        return out
    }

    /// Rounds to 2 decimals, halves away from zero; never returns -0.
    public static func round2(_ v: Double) -> Double {
        let magnitude = (abs(v) * 100).rounded(.toNearestOrAwayFromZero) / 100
        if magnitude == 0 { return 0 }
        return v < 0 ? -magnitude : magnitude
    }

    /// Finger-up: simplify, then round.
    public static func finish(_ raw: [Double]) -> [Double] {
        simplify(raw).map(round2)
    }
}

/// Collects one finger drag for the brush or eraser. The region is fixed at
/// touch-down; drawing clips to it (spec §3.1).
public struct StrokeCapture: Sendable {
    public let tool: Stroke.Tool
    public let regionID: String
    public let color: RGBColor?
    public let width: Double
    public private(set) var raw: [Double]

    public init(tool: Stroke.Tool, regionID: String, color: RGBColor?, width: Double, start: Point) {
        self.tool = tool
        self.regionID = regionID
        self.color = tool == .eraser ? nil : color
        self.width = width
        raw = [start.x, start.y]
    }

    public var pointCount: Int { raw.count / 2 }

    /// Adds a point. When the stroke reaches `Stroke.maxPoints` raw points it
    /// is returned finished and capture continues from its last point.
    public mutating func append(_ p: Point) -> Stroke? {
        raw.append(p.x)
        raw.append(p.y)
        guard pointCount >= Stroke.maxPoints else { return nil }
        let finished = finish()
        raw = [p.x, p.y]
        return finished
    }

    /// The stroke as drawn while the finger is still down (raw points).
    public var live: Stroke {
        Stroke(id: "live", tool: tool, regionID: regionID, color: color, width: width, points: raw)
    }

    /// The stroke to store on finger-up: simplified and rounded.
    public func finish() -> Stroke {
        Stroke(tool: tool, regionID: regionID, color: color, width: width, points: StrokeFinishing.finish(raw))
    }
}
