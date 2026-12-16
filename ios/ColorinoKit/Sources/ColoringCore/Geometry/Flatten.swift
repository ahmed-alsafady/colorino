import Foundation

/// Curve flattening with Wang's formula (spec/svg-profile-v1.md §8).
public enum Flattener {
    public static let tolerance = 0.25

    /// Uniform parameter steps that keep a Bezier within `tolerance` of its chords.
    public static func steps(_ points: [Point], tolerance: Double = Flattener.tolerance) -> Int {
        let degree = Double(points.count - 1)
        var m = 0.0
        if points.count >= 3 {
            for i in 0 ..< (points.count - 2) {
                let a = points[i], b = points[i + 1], c = points[i + 2]
                m = max(m, hypot(a.x - 2 * b.x + c.x, a.y - 2 * b.y + c.y))
            }
        }
        if m == 0 { return 1 }
        return max(1, Int((((degree * (degree - 1)) / 8) * (m / tolerance)).squareRoot().rounded(.up)))
    }

    /// The subpath as a polygon; the closing edge back to the first point is implicit.
    public static func polygon(_ subpath: Subpath, tolerance: Double = Flattener.tolerance) -> [Point] {
        var out = [subpath.start]
        var current = subpath.start
        for segment in subpath.segments {
            switch segment {
            case let .line(to):
                out.append(to)
            case let .quad(c, to):
                let n = steps([current, c, to], tolerance: tolerance)
                for i in 1 ... n {
                    let t = Double(i) / Double(n), u = 1 - t
                    out.append(Point(
                        x: u * u * current.x + 2 * u * t * c.x + t * t * to.x,
                        y: u * u * current.y + 2 * u * t * c.y + t * t * to.y
                    ))
                }
            case let .cubic(c1, c2, to):
                let n = steps([current, c1, c2, to], tolerance: tolerance)
                for i in 1 ... n {
                    let t = Double(i) / Double(n), u = 1 - t
                    let a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t
                    out.append(Point(
                        x: a * current.x + b * c1.x + c * c2.x + d * to.x,
                        y: a * current.y + b * c1.y + c * c2.y + d * to.y
                    ))
                }
            }
            current = segment.end
        }
        if out.count > 1, let last = out.last, hypot(last.x - subpath.start.x, last.y - subpath.start.y) < 1e-9 {
            out.removeLast()
        }
        return out
    }
}

public enum Polygons {
    public static func bounds(_ polygons: [[Point]]) -> Rect {
        var r = Rect(minX: .infinity, minY: .infinity, maxX: -.infinity, maxY: -.infinity)
        for polygon in polygons {
            for p in polygon {
                r.minX = min(r.minX, p.x)
                r.minY = min(r.minY, p.y)
                r.maxX = max(r.maxX, p.x)
                r.maxY = max(r.maxY, p.y)
            }
        }
        return r
    }

    /// Winding number of `p` over all polygons (Sunday's algorithm).
    public static func windingNumber(_ polygons: [[Point]], _ p: Point) -> Int {
        var wn = 0
        for polygon in polygons {
            let count = polygon.count
            for i in 0 ..< count {
                let a = polygon[i], b = polygon[(i + 1) % count]
                let cross = (b.x - a.x) * (p.y - a.y) - (p.x - a.x) * (b.y - a.y)
                if a.y <= p.y {
                    if b.y > p.y, cross > 0 { wn += 1 }
                } else if b.y <= p.y, cross < 0 {
                    wn -= 1
                }
            }
        }
        return wn
    }

    public static func contains(_ polygons: [[Point]], rule: FillRule, _ p: Point) -> Bool {
        let wn = windingNumber(polygons, p)
        return rule == .nonzero ? wn != 0 : abs(wn) % 2 == 1
    }

    /// Shortest distance from `p` to any polygon edge.
    public static func boundaryDistance(_ polygons: [[Point]], _ p: Point) -> Double {
        var best = Double.infinity
        for polygon in polygons {
            let count = polygon.count
            for i in 0 ..< count {
                let a = polygon[i], b = polygon[(i + 1) % count]
                let dx = b.x - a.x, dy = b.y - a.y
                let len2 = dx * dx + dy * dy
                var t = len2 == 0 ? 0 : ((p.x - a.x) * dx + (p.y - a.y) * dy) / len2
                t = max(0, min(1, t))
                best = min(best, hypot(p.x - (a.x + t * dx), p.y - (a.y + t * dy)))
            }
        }
        return best
    }
}
