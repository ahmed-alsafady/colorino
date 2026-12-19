import ColoringCore
import Foundation

/// One pen line of a drawing, in SVG units of the fixed page
/// (spec/drawn-pages-v1.md §1).
public struct PenLine: Equatable, Sendable {
    public var width: Double
    public var points: [Point]

    public init(width: Double, points: [Point]) {
        self.width = width
        self.points = points
    }
}

/// Finding the shapes of a drawing (spec/drawn-pages-v1.md §4). After the
/// cells are blocked, everything is integer arithmetic, so both apps find
/// exactly the same regions (fixtures: spec/fixtures/drawn/regions.json).
public enum DrawnRegions {
    /// The drawing page's fixed viewBox (§1).
    public static let viewBox = Size(width: 1200, height: 1600)
    /// Extra closing radius around every line (§4.1).
    public static let gap = 16.0
    /// Smallest colorable area in square units: `ceil(2400 / c²)` cells (§4.2).
    public static let minArea = 2400
    public static let maxRegions = 300
    /// Cell sizes tried in order (§4.5).
    public static let cellSizes = [4, 8, 16]
    public static let maxRegionPoints = 30_000

    /// Every cell's label, row-major: 0 is the outside (page background),
    /// k ≥ 1 is region k.
    public struct LabelGrid: Sendable {
        public let cell: Int
        public let cols: Int
        public let rows: Int
        public let labels: [Int32]
        public let regionCount: Int
    }

    public struct Region: Equatable, Sendable {
        public let id: String
        /// Closed loops of corners in SVG units (whole numbers).
        public let loops: [[Point]]

        /// Profile path data, exactly as spec §4.4 writes it.
        public var pathData: String {
            loops.map { loop in
                var parts = ["M \(Int(loop[0].x)) \(Int(loop[0].y))"]
                for p in loop.dropFirst() { parts.append("L \(Int(p.x)) \(Int(p.y))") }
                parts.append("Z")
                return parts.joined(separator: " ")
            }.joined(separator: " ")
        }

        public var subpaths: [Subpath] {
            loops.map { loop in Subpath(start: loop[0], segments: loop.dropFirst().map { .line(to: $0) }) }
        }

        public var pointCount: Int { loops.reduce(0) { $0 + $1.count } }
    }

    public static func regionID(_ k: Int) -> String {
        String(format: "shape_%02d", k)
    }

    /// The whole of §4: regions of a drawing, with coarser cells while the paths are too big.
    /// `gap` is the extra closing radius (§4.1); book pages use a smaller
    /// one (spec/book-pages-v1.md §5).
    public static func find(_ lines: [PenLine], gap: Double = DrawnRegions.gap) -> (cell: Int, regions: [Region]) {
        var result: (cell: Int, regions: [Region]) = (cellSizes[0], [])
        for cell in cellSizes {
            let grid = label(lines, cell: cell, gap: gap)
            result = (cell, regions(of: grid))
            if result.regions.reduce(0, { $0 + $1.pointCount }) <= maxRegionPoints { break }
        }
        return result
    }

    // MARK: §4.1 Blocked cells

    static func blocked(_ lines: [PenLine], cell: Int, cols: Int, rows: Int, gap: Double = DrawnRegions.gap) -> [Bool] {
        var blocked = [Bool](repeating: false, count: cols * rows)
        let c = Double(cell)
        for line in lines where !line.points.isEmpty {
            let r = line.width / 2 + gap
            let r2 = r * r
            let pts = line.points
            let count = max(1, pts.count - 1)
            for k in 0 ..< count {
                let a = pts[k]
                let b = pts.count == 1 ? pts[0] : pts[k + 1]
                let i0 = clamp(floorInt((min(a.x, b.x) - r) / c), 0, cols - 1)
                let i1 = clamp(floorInt((max(a.x, b.x) + r) / c), 0, cols - 1)
                let j0 = clamp(floorInt((min(a.y, b.y) - r) / c), 0, rows - 1)
                let j1 = clamp(floorInt((max(a.y, b.y) + r) / c), 0, rows - 1)
                let dx = b.x - a.x
                let dy = b.y - a.y
                let len2 = dx * dx + dy * dy
                guard i0 <= i1, j0 <= j1 else { continue }
                for j in j0 ... j1 {
                    let py = (Double(j) + 0.5) * c
                    for i in i0 ... i1 {
                        let index = j * cols + i
                        if blocked[index] { continue }
                        let px = (Double(i) + 0.5) * c
                        if distance2(px, py, a, dx, dy, len2) <= r2 { blocked[index] = true }
                    }
                }
            }
        }
        return blocked
    }

    /// Squared distance from (px, py) to the segment from `a` by (dx, dy),
    /// in the spec's order of operations, without fused multiply-adds.
    @inline(never)
    static func distance2(_ px: Double, _ py: Double, _ a: Point, _ dx: Double, _ dy: Double, _ len2: Double) -> Double {
        var t = 0.0
        if len2 > 0 {
            let u = (px - a.x) * dx
            let v = (py - a.y) * dy
            t = (u + v) / len2
            if t < 0 { t = 0 } else if t > 1 { t = 1 }
        }
        let tx = t * dx
        let ty = t * dy
        let ex = px - (a.x + tx)
        let ey = py - (a.y + ty)
        let ex2 = ex * ex
        let ey2 = ey * ey
        return ex2 + ey2
    }

    private static func floorInt(_ v: Double) -> Int { Int(v.rounded(.down)) }

    private static func clamp(_ v: Int, _ lo: Int, _ hi: Int) -> Int { v < lo ? lo : (v > hi ? hi : v) }

    // MARK: §4.2–4.3 Labels

    public static func label(_ lines: [PenLine], cell: Int, gap: Double = DrawnRegions.gap) -> LabelGrid {
        let cols = Int((viewBox.width / Double(cell)).rounded(.up))
        let rows = Int((viewBox.height / Double(cell)).rounded(.up))
        let n = cols * rows
        let isBlocked = blocked(lines, cell: cell, cols: cols, rows: rows, gap: gap)
        let minCells = (minArea + cell * cell - 1) / (cell * cell)
        var labels = [Int32](repeating: -1, count: n)
        var seen = [Bool](repeating: false, count: n)
        var regionCount = 0
        var stack: [Int] = []
        var members: [Int] = []
        for start in 0 ..< n where !isBlocked[start] && !seen[start] {
            members.removeAll(keepingCapacity: true)
            var border = false
            stack.append(start)
            seen[start] = true
            while let k = stack.popLast() {
                members.append(k)
                let i = k % cols
                let j = k / cols
                if i == 0 || j == 0 || i == cols - 1 || j == rows - 1 { border = true }
                forEachNeighbour(i, j, cols, rows) { m in
                    if !isBlocked[m] && !seen[m] {
                        seen[m] = true
                        stack.append(m)
                    }
                }
            }
            var label: Int32 = -1
            if border {
                label = 0
            } else if members.count >= minCells && regionCount < maxRegions {
                regionCount += 1
                label = Int32(regionCount)
            }
            if label >= 0 { for m in members { labels[m] = label } }
        }
        var queue = [Int](repeating: 0, count: n)
        var head = 0
        var tail = 0
        for k in 0 ..< n where labels[k] >= 0 {
            queue[tail] = k
            tail += 1
        }
        while head < tail {
            let k = queue[head]
            head += 1
            let i = k % cols
            let j = k / cols
            let value = labels[k]
            forEachNeighbour(i, j, cols, rows) { m in
                if labels[m] == -1 {
                    labels[m] = value
                    queue[tail] = m
                    tail += 1
                }
            }
        }
        return LabelGrid(cell: cell, cols: cols, rows: rows, labels: labels, regionCount: regionCount)
    }

    /// Left, right, up, down: the order is part of the spec (§4.3).
    @inline(__always)
    private static func forEachNeighbour(_ i: Int, _ j: Int, _ cols: Int, _ rows: Int, _ body: (Int) -> Void) {
        if i > 0 { body(j * cols + i - 1) }
        if i < cols - 1 { body(j * cols + i + 1) }
        if j > 0 { body((j - 1) * cols + i) }
        if j < rows - 1 { body((j + 1) * cols + i) }
    }

    // MARK: §4.4 Outlines

    private struct Edge {
        let x: Int
        let y: Int
        let dir: Int
    }

    private static let stepX = [1, 0, -1, 0]
    private static let stepY = [0, 1, 0, -1]

    public static func regions(of grid: LabelGrid) -> [Region] {
        guard grid.regionCount > 0 else { return [] }
        let cols = grid.cols
        let rows = grid.rows
        let labels = grid.labels
        var edgesByLabel = [[Edge]](repeating: [], count: grid.regionCount + 1)
        func at(_ i: Int, _ j: Int, _ label: Int32) -> Bool {
            i >= 0 && j >= 0 && i < cols && j < rows && labels[j * cols + i] == label
        }
        for j in 0 ..< rows {
            for i in 0 ..< cols {
                let label = labels[j * cols + i]
                guard label >= 1 else { continue }
                let l = Int(label)
                if !at(i, j - 1, label) { edgesByLabel[l].append(Edge(x: i, y: j, dir: 0)) }
                if !at(i + 1, j, label) { edgesByLabel[l].append(Edge(x: i + 1, y: j, dir: 1)) }
                if !at(i, j + 1, label) { edgesByLabel[l].append(Edge(x: i + 1, y: j + 1, dir: 2)) }
                if !at(i - 1, j, label) { edgesByLabel[l].append(Edge(x: i, y: j + 1, dir: 3)) }
            }
        }
        let scale = Double(grid.cell)
        return (1 ... grid.regionCount).map { k in
            let loops = loopsOf(edgesByLabel[k], cols: cols).map { loop in
                loop.map { Point(x: Double($0.0) * scale, y: Double($0.1) * scale) }
            }
            return Region(id: regionID(k), loops: loops)
        }
    }

    private static func loopsOf(_ unsorted: [Edge], cols: Int) -> [[(Int, Int)]] {
        let edges = unsorted.sorted { ($0.y, $0.x, $0.dir) < ($1.y, $1.x, $1.dir) }
        var used = [Bool](repeating: false, count: edges.count)
        var outgoing: [Int: [Int]] = [:]
        for (index, e) in edges.enumerated() {
            outgoing[e.y * (cols + 1) + e.x, default: []].append(index)
        }
        var loops: [[(Int, Int)]] = []
        for first in edges.indices where !used[first] {
            used[first] = true
            let start = edges[first]
            var corners: [(Int, Int)] = [(start.x, start.y)]
            var x = start.x + stepX[start.dir]
            var y = start.y + stepY[start.dir]
            var dir = start.dir
            while true {
                let atStart = x == start.x && y == start.y
                let candidates = outgoing[y * (cols + 1) + x] ?? []
                var next: Int?
                var closes = false
                for turn in [1, 0, 3] {
                    let want = (dir + turn) % 4
                    if atStart && start.dir == want {
                        closes = true
                        break
                    }
                    if let found = candidates.first(where: { !used[$0] && edges[$0].dir == want }) {
                        next = found
                        break
                    }
                }
                guard !closes, let chosen = next else { break }
                used[chosen] = true
                let e = edges[chosen]
                if e.dir != dir { corners.append((x, y)) }
                dir = e.dir
                x += stepX[dir]
                y += stepY[dir]
            }
            loops.append(corners)
        }
        return loops
    }
}
