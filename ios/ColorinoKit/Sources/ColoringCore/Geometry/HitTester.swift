import Foundation

/// A fillable region prepared for hit-testing.
public struct HitRegion: Sendable {
    public let id: String
    public let fillRule: FillRule
    public let polygons: [[Point]]
    public let bounds: Rect

    public init(id: String, fillRule: FillRule, subpaths: [Subpath]) {
        self.id = id
        self.fillRule = fillRule
        polygons = subpaths.map { Flattener.polygon($0) }
        bounds = Polygons.bounds(polygons)
    }
}

/// Region picking (spec/svg-profile-v1.md §8). Regions are in file (paint) order.
public struct HitTester: Sendable {
    public let regions: [HitRegion]

    public init(regions: [HitRegion]) {
        self.regions = regions
    }

    /// The top-most region containing `p` (SVG units), or nil.
    public func exactRegion(at p: Point) -> String? {
        for region in regions.reversed() where region.bounds.contains(p) {
            if Polygons.contains(region.polygons, rule: region.fillRule, p) { return region.id }
        }
        return nil
    }

    /// Exact hit, else the region with the nearest edge within `tolerance` SVG units (ties: top-most).
    public func region(at p: Point, tolerance: Double) -> String? {
        if let exact = exactRegion(at: p) { return exact }
        var best: String?
        var bestDistance = Double.infinity
        for region in regions.reversed() where region.bounds.insetBy(-tolerance).contains(p) {
            let d = Polygons.boundaryDistance(region.polygons, p)
            if d <= tolerance, d < bestDistance {
                best = region.id
                bestDistance = d
            }
        }
        return best
    }

    /// The full touch target (spec/svg-profile-v1.md §8 step 5): a region as
    /// `region(at:tolerance:)` picks it, else the page background when `p`
    /// lies inside the viewBox, else nil.
    public func target(at p: Point, tolerance: Double, viewBox: Size) -> String? {
        if let region = region(at: p, tolerance: tolerance) { return region }
        let inside = p.x >= 0 && p.y >= 0 && p.x <= viewBox.width && p.y <= viewBox.height
        return inside ? Identifier.background : nil
    }

    /// A point of the page background as far as possible from every region:
    /// where VoiceOver and UI tests touch the background. Nil when regions
    /// cover the whole page.
    public func backgroundLabelPoint(viewBox: Size, grid: Int = 32) -> Point? {
        var best: Point?
        var bestScore = -Double.infinity
        for i in 0 ... grid {
            for j in 0 ... grid {
                let p = Point(
                    x: viewBox.width * (Double(i) + 0.5) / Double(grid + 1),
                    y: viewBox.height * (Double(j) + 0.5) / Double(grid + 1)
                )
                guard exactRegion(at: p) == nil else { continue }
                var score = min(p.x, p.y, viewBox.width - p.x, viewBox.height - p.y)
                for region in regions where region.bounds.insetBy(-score).contains(p) {
                    score = min(score, Polygons.boundaryDistance(region.polygons, p))
                }
                if score > bestScore {
                    bestScore = score
                    best = p
                }
            }
        }
        return best
    }

    /// A visible point well inside the region, away from its edges and from
    /// any region drawn over it: where VoiceOver and UI tests touch it.
    /// Searches a `grid`×`grid` lattice over the region's bounds; nil when no
    /// lattice point shows the region.
    public func labelPoint(for id: String, grid: Int = 32) -> Point? {
        guard let index = regions.firstIndex(where: { $0.id == id }) else { return nil }
        let region = regions[index]
        let above = regions[(index + 1)...]
        let b = region.bounds
        var best: Point?
        var bestScore = -Double.infinity
        for i in 0 ... grid {
            for j in 0 ... grid {
                let p = Point(
                    x: b.minX + (b.maxX - b.minX) * (Double(i) + 0.5) / Double(grid + 1),
                    y: b.minY + (b.maxY - b.minY) * (Double(j) + 0.5) / Double(grid + 1)
                )
                // The region's own shape first: most lattice points miss it, so
                // the regions above are looked at only where it matters.
                guard Polygons.contains(region.polygons, rule: region.fillRule, p) else { continue }
                var score = Polygons.boundaryDistance(region.polygons, p)
                // The regions above can only lower the score.
                guard score > bestScore else { continue }
                guard !above.contains(where: {
                    $0.bounds.contains(p) && Polygons.contains($0.polygons, rule: $0.fillRule, p)
                }) else { continue }
                for other in above where other.bounds.insetBy(-score).contains(p) {
                    score = min(score, Polygons.boundaryDistance(other.polygons, p))
                }
                if score > bestScore {
                    bestScore = score
                    best = p
                }
            }
        }
        return best
    }
}
