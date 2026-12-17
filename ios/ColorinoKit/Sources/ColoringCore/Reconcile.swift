/// The illustration version installed in the app, as far as reconciling needs it.
public struct InstalledIllustration: Equatable, Sendable {
    public var illustrationID: String
    public var version: Int
    public var viewBox: [Double]
    public var regionIDs: [String]
    public var geometryCompatibleWith: [Int]

    public init(illustrationID: String, version: Int, viewBox: [Double], regionIDs: [String], geometryCompatibleWith: [Int] = []) {
        self.illustrationID = illustrationID
        self.version = version
        self.viewBox = viewBox
        self.regionIDs = regionIDs
        self.geometryCompatibleWith = geometryCompatibleWith
    }
}

public enum ReconcileError: Error, Equatable, Sendable {
    case wrongIllustration(artwork: String, installed: String)
}

/// Load-time reconciling (spec/artwork-format-v1.md §5). Never deletes a fill or stroke.
public enum ArtworkReconciler {
    public static func reconcile(_ artwork: Artwork, with installed: InstalledIllustration) throws(ReconcileError) -> Artwork {
        guard artwork.illustrationID == installed.illustrationID else {
            throw .wrongIllustration(artwork: artwork.illustrationID, installed: installed.illustrationID)
        }
        // The page background always exists (spec/svg-profile-v1.md §8.1).
        let exists = Set(installed.regionIDs + [Identifier.background])

        // Live fills win over orphaned ones for the same region.
        let combinedFills = artwork.orphaned.fills.merging(artwork.fills) { _, live in live }
        var fills: [String: RGBColor] = [:]
        var orphanedFills: [String: RGBColor] = [:]
        for (region, color) in combinedFills {
            if exists.contains(region) { fills[region] = color } else { orphanedFills[region] = color }
        }

        // Orphaned strokes were drawn before the live ones, so they come first.
        var strokes: [Stroke] = []
        var orphanedStrokes: [Stroke] = []
        for stroke in artwork.orphaned.strokes + artwork.strokes {
            if exists.contains(stroke.regionID) { strokes.append(stroke) } else { orphanedStrokes.append(stroke) }
        }

        var result = artwork
        result.illustrationVersion = installed.version
        result.fills = fills
        result.strokes = strokes
        result.orphaned.fills = orphanedFills
        result.orphaned.strokes = orphanedStrokes
        if artwork.viewBox != installed.viewBox {
            if installed.geometryCompatibleWith.contains(artwork.illustrationVersion) {
                result.viewBox = installed.viewBox
                result.strokesNeedReview = false
            } else {
                result.strokesNeedReview = true
            }
        }
        return result
    }
}
