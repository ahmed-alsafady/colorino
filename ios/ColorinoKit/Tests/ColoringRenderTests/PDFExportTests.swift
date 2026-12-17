#if canImport(CoreGraphics)
import ColoringCore
import ColoringRender
import CoreGraphics
import Foundation
import SVGProfile
import Testing

@Suite("Vector PDF export (spec/artwork-format-v1.md §7)")
struct PDFExportTests {
    static func document(_ data: Data) throws -> CGPDFDocument {
        try #require(CGDataProvider(data: data as CFData).flatMap { CGPDFDocument($0) })
    }

    /// Counts image XObjects reachable from the page's resources, including
    /// inside form XObjects.
    static func imageCount(_ page: CGPDFPage) -> Int {
        guard let resources = page.dictionary.flatMap({ dict -> CGPDFDictionaryRef? in
            var r: CGPDFDictionaryRef?
            return CGPDFDictionaryGetDictionary(dict, "Resources", &r) ? r : nil
        }) else { return 0 }
        return images(in: resources, depth: 0)
    }

    static func images(in resources: CGPDFDictionaryRef, depth: Int) -> Int {
        var xobjects: CGPDFDictionaryRef?
        guard depth < 8, CGPDFDictionaryGetDictionary(resources, "XObject", &xobjects), let xobjects else { return 0 }
        final class Box { var count = 0; var depth = 0 }
        let box = Box()
        box.depth = depth
        CGPDFDictionaryApplyBlock(xobjects, { _, object, info in
            let box = Unmanaged<Box>.fromOpaque(info!).takeUnretainedValue()
            var stream: CGPDFStreamRef?
            guard CGPDFObjectGetValue(object, .stream, &stream), let stream, let dict = CGPDFStreamGetDictionary(stream) else { return true }
            var subtype: UnsafePointer<CChar>?
            if CGPDFDictionaryGetName(dict, "Subtype", &subtype), let subtype {
                let name = String(cString: subtype)
                if name == "Image" { box.count += 1 }
                var inner: CGPDFDictionaryRef?
                if name == "Form", CGPDFDictionaryGetDictionary(dict, "Resources", &inner), let inner {
                    box.count += PDFExportTests.images(in: inner, depth: box.depth + 1)
                }
            }
            return true
        }, Unmanaged.passUnretained(box).toOpaque())
        return box.count
    }

    static func painted(_ art: Loaded) -> ArtworkState {
        let stroke = Stroke(tool: .brush, regionID: "body", color: berry, width: 60, points: [600, 950, 20, 950])
        return ArtworkState(fills: ["body": mint, "head": lavender], strokes: [stroke])
    }

    @Test(arguments: [PDFExporter.Mode.blank, .colored])
    func pageIsA4WithNoRasterImages(_ mode: PDFExporter.Mode) throws {
        let art = try Loaded("dinosaur_001")
        let data = try #require(PDFExporter.data(art.scene, state: Self.painted(art), mode: mode, title: "Friendly Dinosaur"))
        let pdf = try Self.document(data)
        #expect(pdf.numberOfPages == 1)
        let page = try #require(pdf.page(at: 1))
        let box = page.getBoxRect(.mediaBox)
        #expect(abs(box.width - 595.28) < 0.01 && abs(box.height - 841.89) < 0.01)
        #expect(Self.imageCount(page) == 0)
        #expect(!data.isEmpty)
    }

    @Test func artworkIsFittedInsideTheMarginsWithoutStretching() {
        let rect = PDFExporter.artworkRect(viewBox: Size(width: 1200, height: 1600))
        #expect(rect.minX >= 36 - 1e-9 && rect.minY >= 36 - 1e-9)
        #expect(rect.maxX <= 595.28 - 36 + 1e-9 && rect.maxY <= 841.89 - 36 + 1e-9)
        #expect(abs(rect.width / rect.height - 1200.0 / 1600.0) < 1e-9)
        #expect(abs((rect.minX - 36) - (595.28 - 36 - rect.maxX)) < 1e-9)
    }

    /// Rasterizes the PDF page and probes colors at region label points:
    /// colored export shows the fills and clipped stroke, blank shows defaults.
    @Test(arguments: [PDFExporter.Mode.blank, .colored])
    func pageShowsTheRightColors(_ mode: PDFExporter.Mode) throws {
        let art = try Loaded("dinosaur_001")
        let state = Self.painted(art)
        let data = try #require(PDFExporter.data(art.scene, state: state, mode: mode, title: "t"))
        let page = try #require(Self.document(data).page(at: 1))
        let scale: CGFloat = 2
        let w = Int(PDFExporter.pageSize.width * scale), h = Int(PDFExporter.pageSize.height * scale)
        let context = try #require(CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: BitmapRenderer.colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(RGBColor.white.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: w, height: h))
        context.scaleBy(x: scale, y: scale)
        context.drawPDFPage(page)
        let pixels = try #require(PixelReader(context.makeImage()!))

        let rect = PDFExporter.artworkRect(viewBox: art.document.viewBox)
        let k = rect.width / art.document.viewBox.width
        var checked = 0
        for id in ["head", "tail", "belly", "feet"] {
            let p = try #require(art.tester.labelPoint(for: id))
            // Skip a label point that happens to sit on or near line art.
            guard !art.inLineArt(p), art.edgeDistance(p) * k * scale >= 3 else { continue }
            checked += 1
            let x = Int(((rect.minX + p.x * k) * scale).rounded()), y = Int(((rect.minY + p.y * k) * scale).rounded())
            let expected = mode == .blank ? art.manifest.defaultColors[id]! : (state.fills[id] ?? art.manifest.defaultColors[id]!)
            let got = try #require(pixels.color(x: x, y: y))
            #expect(close(got, expected, tolerance: 3), "\(mode) \(id): got \(got), want \(expected)")
        }
        #expect(checked >= 3)
    }
}
#endif
