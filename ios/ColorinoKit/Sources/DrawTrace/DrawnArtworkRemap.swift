import ColoringCore
import Foundation

/// Moves a child's coloring onto a drawing that changed (spec/drawn-pages-v1.md §6).
public enum DrawnArtworkRemap {
    /// For each new region (index k ≥ 1), the old label sharing the most
    /// cells with it (ties: the lower label; 0 is the page background).
    /// For each old region, the new region (≥ 1) sharing the most cells, or
    /// nil when it shares none.
    public static func overlap(old: DrawnRegions.LabelGrid, new: DrawnRegions.LabelGrid) -> (newToOld: [Int: Int], oldToNew: [Int: Int]) {
        precondition(old.labels.count == new.labels.count)
        var counts: [Int: [Int: Int]] = [:] // new -> old -> cells
        for index in new.labels.indices {
            let n = Int(new.labels[index])
            let o = Int(old.labels[index])
            guard n >= 0, o >= 0 else { continue }
            counts[n, default: [:]][o, default: 0] += 1
        }
        var newToOld: [Int: Int] = [:]
        if new.regionCount > 0 {
            for n in 1 ... new.regionCount {
                guard let row = counts[n] else { continue }
                newToOld[n] = best(row)
            }
        }
        var oldToNew: [Int: Int] = [:]
        if old.regionCount > 0 {
            for o in 1 ... old.regionCount {
                var row: [Int: Int] = [:]
                for (n, olds) in counts where n >= 1 {
                    if let c = olds[o], c > 0 { row[n] = c }
                }
                if !row.isEmpty { oldToNew[o] = best(row) }
            }
        }
        return (newToOld, oldToNew)
    }

    private static func best(_ row: [Int: Int]) -> Int {
        row.max { a, b in a.value != b.value ? a.value < b.value : a.key > b.key }!.key
    }

    /// The artwork for the rebuilt page: fills and strokes moved to the new
    /// regions, the page background kept, and the new version recorded.
    public static func remap(_ artwork: Artwork, oldLines: [PenLine], newLines: [PenLine], cell: Int, newVersion: Int, now: String, gap: Double = DrawnRegions.gap) -> Artwork {
        let old = DrawnRegions.label(oldLines, cell: cell, gap: gap)
        let new = DrawnRegions.label(newLines, cell: cell, gap: gap)
        let (newToOld, oldToNew) = overlap(old: old, new: new)
        func number(_ id: String) -> Int? {
            guard id.hasPrefix("shape_") else { return nil }
            return Int(id.dropFirst("shape_".count))
        }
        var result = artwork
        var fills: [String: RGBColor] = [:]
        if let background = artwork.fills[Identifier.background] { fills[Identifier.background] = background }
        for (n, o) in newToOld where o >= 1 {
            if let color = artwork.fills[DrawnRegions.regionID(o)] { fills[DrawnRegions.regionID(n)] = color }
        }
        var strokes: [Stroke] = []
        var orphaned = artwork.orphaned
        for stroke in artwork.strokes {
            if stroke.regionID == Identifier.background {
                strokes.append(stroke)
            } else if let o = number(stroke.regionID), let n = oldToNew[o] {
                var moved = stroke
                moved.regionID = DrawnRegions.regionID(n)
                strokes.append(moved)
            } else {
                orphaned.strokes.append(stroke)
            }
        }
        result.fills = fills
        result.strokes = strokes
        result.orphaned = orphaned
        result.illustrationVersion = newVersion
        result.updatedAt = now
        return result
    }
}
