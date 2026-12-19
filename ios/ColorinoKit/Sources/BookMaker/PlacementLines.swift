import ColoringCore
import DrawTrace
import Foundation

/// A picture on a book page (spec/book-pages-v1.md §3).
public struct Placement: Sendable, Equatable, Hashable {
    public static let minSize = 300
    public static let maxSize = 1100
    public static let defaultSize = 450
    public static let maxPerPage = 40

    public var piece: String
    /// Centre on the page, whole units.
    public var x: Int
    public var y: Int
    /// Side of the picture's box on the page, whole units.
    public var size: Int
    /// Turns of 45° clockwise, 0–7.
    public var turn: Int
    public var flip: Bool

    public init(piece: String, x: Int, y: Int, size: Int = Placement.defaultSize, turn: Int = 0, flip: Bool = false) {
        self.piece = piece
        self.x = x
        self.y = y
        self.size = size
        self.turn = turn
        self.flip = flip
    }

    /// Size clamped and the centre moved so the whole box is on the page (§3).
    public func kept() -> Placement {
        var p = self
        p.size = min(max(size, Self.minSize), Self.maxSize)
        p.turn = ((turn % 8) + 8) % 8
        let w = Int(DrawnRegions.viewBox.width), h = Int(DrawnRegions.viewBox.height)
        let lo = (p.size + 1) / 2
        p.x = min(max(x, lo), w - lo)
        p.y = min(max(y, lo), h - lo)
        return p
    }

    /// Bigger and Smaller: 20% around the same centre (§3).
    public func resized(bigger: Bool) -> Placement {
        var p = self
        let factor = bigger ? 1.2 : 1 / 1.2
        p.size = Int((Double(size) * factor).rounded())
        return p.kept()
    }
}

/// From placed pictures to pen lines (spec/book-pages-v1.md §4). Every
/// operation follows the spec's order so iOS and Android agree exactly
/// (fixtures: spec/fixtures/book/lines.json).
public enum PlacementLines {
    public static let lineWidth = 12.0
    /// Extra closing radius for the region finder (§5).
    public static let gap = 4.0
    public static let maxStep = 8.0
    public static let bisectSteps = 12
    public static let maxLines = 500
    public static let maxPoints = 2000

    static let h = 0.7071067811865476
    /// cos and sin of each turn (§4.2).
    static let turns: [(Double, Double)] = [(1, 0), (h, h), (0, 1), (-h, h), (-1, 0), (-h, -h), (0, -1), (h, -h)]

    /// floor(v · 10 + 0.5) / 10 (§4).
    @inline(never)
    public static func r1(_ v: Double) -> Double {
        let scaled = v * 10
        let shifted = scaled + 0.5
        return shifted.rounded(.down) / 10
    }

    /// A point of the 100 box on the page (§4.2).
    @inline(never)
    static func place(_ p: Point, _ pl: Placement) -> Point {
        let (c, s) = turns[((pl.turn % 8) + 8) % 8]
        let dx = pl.flip ? 50 - p.x : p.x - 50
        let dy = p.y - 50
        let dxc = dx * c, dys = dy * s, dxs = dx * s, dyc = dy * c
        let rx = dxc - dys
        let ry = dxs + dyc
        let k = Double(pl.size) / 100
        let rxk = rx * k, ryk = ry * k
        return Point(x: r1(Double(pl.x) + rxk), y: r1(Double(pl.y) + ryk))
    }

    static func dedupe(_ points: [Point]) -> [Point] {
        var out: [Point] = []
        out.reserveCapacity(points.count)
        for p in points where out.last != p { out.append(p) }
        return out
    }

    /// No step longer than 8 units (§4.3).
    static func resample(_ points: [Point]) -> [Point] {
        guard let first = points.first else { return [] }
        var out = [first]
        for k in 1 ..< max(1, points.count) where k < points.count {
            let a = points[k - 1], b = points[k]
            let dx = b.x - a.x, dy = b.y - a.y
            let dx2 = dx * dx, dy2 = dy * dy
            let n = Int(((dx2 + dy2).squareRoot() / maxStep).rounded(.up))
            if n > 1 {
                for m in 1 ..< n {
                    let fm = Double(m), fn = Double(n)
                    let ox = (dx * fm) / fn, oy = (dy * fm) / fn
                    out.append(Point(x: r1(a.x + ox), y: r1(a.y + oy)))
                }
            }
            out.append(b)
        }
        return dedupe(out)
    }

    struct Polygon {
        let points: [Point]
        let minX: Double, minY: Double, maxX: Double, maxY: Double

        init(_ points: [Point]) {
            self.points = points
            var a = Double.infinity, b = Double.infinity, c = -Double.infinity, d = -Double.infinity
            for p in points {
                a = min(a, p.x)
                b = min(b, p.y)
                c = max(c, p.x)
                d = max(d, p.y)
            }
            minX = a
            minY = b
            maxX = c
            maxY = d
        }

        /// Even-odd crossing test (§4.4).
        @inline(never)
        func contains(_ p: Point) -> Bool {
            if p.x < minX || p.x > maxX || p.y < minY || p.y > maxY { return false }
            var inside = false
            var m = points.count - 1
            for j in 0 ..< points.count {
                let a = points[j], b = points[m]
                if (a.y > p.y) != (b.y > p.y) {
                    let num = (b.x - a.x) * (p.y - a.y)
                    let edge = num / (b.y - a.y) + a.x
                    if p.x < edge { inside.toggle() }
                }
                m = j
            }
            return inside
        }
    }

    struct Placed {
        var subpaths: [(points: [Point], closed: Bool)]
    }

    /// The pen lines of a page (§4).
    public static func lines(_ placements: [Placement], library: PieceLibrary) -> [PenLine] {
        let placed: [Placed] = placements.prefix(Placement.maxPerPage).map { pl in
            guard let piece = library.pieces[pl.piece] else { return Placed(subpaths: []) }
            return Placed(subpaths: piece.subpaths.map { sub in
                (dedupe(sub.points.map { place($0, pl) }), sub.closed)
            })
        }
        let silhouettes: [[Polygon]] = placed.map { p in
            p.subpaths.filter { $0.closed && $0.points.count >= 3 }.map { Polygon($0.points) }
        }
        var lines: [PenLine] = []
        for (index, p) in placed.enumerated() {
            let front = silhouettes.suffix(from: index + 1).flatMap { $0 }
            func hidden(_ q: Point) -> Bool { front.contains { $0.contains(q) } }
            func boundary(visible: Point, covered: Point) -> Point {
                var lo = visible, hi = covered
                for _ in 0 ..< bisectSteps {
                    let mid = Point(x: (lo.x + hi.x) / 2, y: (lo.y + hi.y) / 2)
                    if hidden(mid) { hi = mid } else { lo = mid }
                }
                return Point(x: r1(lo.x), y: r1(lo.y))
            }
            for sub in p.subpaths {
                let pts = resample(sub.points)
                let shown = pts.map { !hidden($0) }
                var current: [Point] = []
                func finish() {
                    let kept = dedupe(current)
                    if kept.count >= 2 {
                        for chunk in capped(kept) { lines.append(PenLine(width: lineWidth, points: chunk)) }
                    }
                    current = []
                }
                for k in 0 ..< pts.count {
                    if shown[k] {
                        if k > 0, !shown[k - 1] { current.append(boundary(visible: pts[k], covered: pts[k - 1])) }
                        current.append(pts[k])
                    } else if k > 0, shown[k - 1] {
                        current.append(boundary(visible: pts[k - 1], covered: pts[k]))
                        finish()
                    }
                }
                finish()
            }
        }
        return Array(lines.prefix(maxLines))
    }

    /// Lines of at most 2,000 points (§4.5).
    static func capped(_ points: [Point]) -> [[Point]] {
        var out: [[Point]] = []
        var start = 0
        while points.count - start > maxPoints {
            out.append(Array(points[start ..< start + maxPoints]))
            start += maxPoints - 1
        }
        out.append(Array(points[start...]))
        return out
    }
}
