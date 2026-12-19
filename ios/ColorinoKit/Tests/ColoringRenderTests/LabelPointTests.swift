#if canImport(CoreGraphics)
import ColoringCore
import Foundation
import Testing

@Suite("Label points")
struct LabelPointTests {
    /// The plain search `HitTester.labelPoint` must agree with: every lattice
    /// point that shows the region, scored by its distance to the nearest edge.
    static func plainSearch(_ tester: HitTester, _ id: String, grid: Int = 32) -> Point? {
        guard let index = tester.regions.firstIndex(where: { $0.id == id }) else { return nil }
        let region = tester.regions[index], b = region.bounds
        var best: Point?
        var bestScore = -Double.infinity
        for i in 0 ... grid {
            for j in 0 ... grid {
                let p = Point(
                    x: b.minX + (b.maxX - b.minX) * (Double(i) + 0.5) / Double(grid + 1),
                    y: b.minY + (b.maxY - b.minY) * (Double(j) + 0.5) / Double(grid + 1)
                )
                guard tester.exactRegion(at: p) == id else { continue }
                let score = tester.regions[index...].map { Polygons.boundaryDistance($0.polygons, p) }.min()!
                if score > bestScore {
                    bestScore = score
                    best = p
                }
            }
        }
        return best
    }

    @Test(arguments: ["penguin_001", "dinosaur_001"])
    func skippingWorkDoesNotChangeTheResult(_ page: String) throws {
        let tester = try Loaded(page).tester
        for region in tester.regions {
            #expect(tester.labelPoint(for: region.id) == Self.plainSearch(tester, region.id), "\(region.id)")
        }
    }
}
#endif
