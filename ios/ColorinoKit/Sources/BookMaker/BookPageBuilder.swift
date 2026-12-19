import ColoringCore
import DrawTrace
import Foundation

/// Builds a book page into a profile page (spec/book-pages-v1.md §5), using
/// the drawn-page builder with the book's gap and text.
public enum BookPageBuilder {
    public static let text = DrawnPageBuilder.PageText(
        titleEN: "My book page",
        titleAR: "صفحة من كتابي",
        notes: "Book page built on the device (spec/book-pages-v1.md).",
        terms: "Made by a child on this device."
    )

    public static func build(pageID: String, version: Int, pieces: [Placement], library: PieceLibrary) throws(DrawnPageError) -> BuiltDrawnPage {
        let lines = PlacementLines.lines(pieces, library: library)
        guard !lines.isEmpty else { throw .noShapes }
        return try DrawnPageBuilder.build(pageID: pageID, version: version, lines: lines, gap: PlacementLines.gap, text: text)
    }

    /// The coloring moved onto a rebuilt page (spec §5, drawn pages §6).
    public static func remap(_ artwork: Artwork, oldPieces: [Placement], newPieces: [Placement], library: PieceLibrary, cell: Int, newVersion: Int, now: String) -> Artwork {
        DrawnArtworkRemap.remap(
            artwork,
            oldLines: PlacementLines.lines(oldPieces, library: library),
            newLines: PlacementLines.lines(newPieces, library: library),
            cell: cell,
            newVersion: newVersion,
            now: now,
            gap: PlacementLines.gap
        )
    }
}
