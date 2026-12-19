#if canImport(CoreGraphics)
import ColoringCore
import CoreGraphics
import Foundation

/// Vector PDF export (spec/artwork-format-v1.md §7): the screen's own draw
/// function, straight into a PDF page, so fills, strokes and lines stay
/// paths. Nothing is rasterized.
public enum PDFExporter {
    /// A4 portrait in points.
    public static let pageSize = CGSize(width: 595.28, height: 841.89)
    public static let margin: CGFloat = 36

    public enum Mode: String, Sendable {
        /// Every region in its default color, then line art: the page to color by hand.
        case blank
        /// The child's coloring in full paint order.
        case colored
    }

    /// Where the artwork sits on the page, in top-left page coordinates:
    /// aspect-fitted into the margins and centred.
    public static func artworkRect(viewBox: Size) -> CGRect {
        let box = CGRect(origin: .zero, size: pageSize).insetBy(dx: margin, dy: margin)
        let s = min(box.width / viewBox.width, box.height / viewBox.height)
        let w = viewBox.width * s, h = viewBox.height * s
        return CGRect(x: box.midX - w / 2, y: box.midY - h / 2, width: w, height: h)
    }

    public static func data(_ scene: RenderScene, state: ArtworkState, mode: Mode, title: String) -> Data? {
        book([(scene, state)], mode: mode, title: title)
    }

    /// Several pages in one PDF, one artwork per A4 page, in order: a whole
    /// book of the child's own pages (spec/book-pages-v1.md §7).
    public static func book(_ pages: [(scene: RenderScene, state: ArtworkState)], mode: Mode, title: String) -> Data? {
        let output = NSMutableData()
        guard let consumer = CGDataConsumer(data: output as CFMutableData) else { return nil }
        var mediaBox = CGRect(origin: .zero, size: pageSize)
        let info: [CFString: Any] = [kCGPDFContextTitle: title, kCGPDFContextCreator: "Colorino"]
        guard let context = CGContext(consumer: consumer, mediaBox: &mediaBox, info as CFDictionary) else { return nil }

        for (scene, state) in pages {
            context.beginPDFPage(nil)
            context.saveGState()
            // PDF pages have a bottom-left origin; the renderer draws top-down.
            context.translateBy(x: 0, y: pageSize.height)
            context.scaleBy(x: 1, y: -1)
            let rect = artworkRect(viewBox: scene.viewBox)
            context.translateBy(x: rect.minX, y: rect.minY)
            context.scaleBy(x: rect.width / scene.viewBox.width, y: rect.height / scene.viewBox.height)
            ColoringRenderer.draw(scene, state: mode == .blank ? .empty : state, in: context)
            context.restoreGState()
            context.endPDFPage()
        }
        context.closePDF()
        return output as Data
    }
}
#endif
