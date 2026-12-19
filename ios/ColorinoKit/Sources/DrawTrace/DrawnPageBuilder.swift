import ColoringCore
import CoreGraphics
import Foundation
import NamePages
import SVGProfile

/// A built drawn page: its profile SVG and manifest, ready to store.
public struct BuiltDrawnPage: Sendable {
    public let pageID: String
    public let version: Int
    public let svg: Data
    public let manifest: Data
    /// Region ids in paint order.
    public let regionIDs: [String]
    /// The cell size used to find the shapes (spec §4.5).
    public let cell: Int
}

public enum DrawnPageError: Error, Equatable {
    /// No line closes a shape, so there is nothing to color (spec §5).
    case noShapes
    case invalidOutput([String])
}

/// Builds a profile page from a drawing (spec/drawn-pages-v1.md §5).
public enum DrawnPageBuilder {
    public static let lineColor = RGBColor(red: 0x3E, green: 0x36, blue: 0x54)

    /// What a built page is called and where it came from. Book pages
    /// (spec/book-pages-v1.md §5) use their own.
    public struct PageText: Sendable {
        public var titleEN: String
        public var titleAR: String
        public var notes: String
        public var terms: String

        public init(titleEN: String, titleAR: String, notes: String, terms: String) {
            self.titleEN = titleEN
            self.titleAR = titleAR
            self.notes = notes
            self.terms = terms
        }

        public static let drawing = PageText(
            titleEN: "My drawing",
            titleAR: "رسمتي",
            notes: "Drawn page built on the device (spec/drawn-pages-v1.md).",
            terms: "Drawn by a child on this device."
        )
    }

    public static func build(
        pageID: String,
        version: Int,
        lines: [PenLine],
        gap: Double = DrawnRegions.gap,
        text: PageText = .drawing
    ) throws(DrawnPageError) -> BuiltDrawnPage {
        let viewBox = DrawnRegions.viewBox
        let found = DrawnRegions.find(lines, gap: gap)
        // The profile needs at least one region (svg-profile-v1 §10).
        guard !found.regions.isEmpty else { throw .noShapes }
        let regions = found.regions.map { ProfileWriter.RegionPath(id: $0.id, fillRule: .nonzero, subpaths: $0.subpaths) }
        let lineArt = lines.map { line in
            ProfileWriter.LineArtPath(fill: lineColor, fillRule: .nonzero, subpaths: ProfileWriter.subpaths(of: outline(of: line), viewBox: viewBox))
        }
        let svgText = ProfileWriter.svg(id: pageID, version: version, viewBox: viewBox, regions: regions, lineArt: lineArt)
        let svg = Data(svgText.utf8)
        do {
            _ = try ProfileReader.read(svg)
        } catch {
            throw .invalidOutput(error.issues.map(\.code))
        }
        let manifest = NamePageManifest(
            pageID: pageID,
            version: version,
            viewBox: viewBox,
            svgSHA256: ProfileWriter.sha256(svg),
            title: .init(en: text.titleEN, ar: text.titleAR),
            regions: found.regions.enumerated().map { index, region in
                .init(id: region.id, defaultColor: RGBColor.white.hex, label: .init(en: "Shape \(index + 1)", ar: "شكل \(index + 1)"))
            },
            notes: text.notes,
            terms: text.terms
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        guard let manifestData = try? encoder.encode(manifest) else { throw .invalidOutput(["manifest.encode"]) }
        return BuiltDrawnPage(pageID: pageID, version: version, svg: svg, manifest: manifestData, regionIDs: found.regions.map(\.id), cell: found.cell)
    }

    /// The pen line as a filled shape: stroked with round caps and joins, or
    /// a circle for a one-point line (spec §5).
    public static func outline(of line: PenLine) -> CGPath {
        let r = line.width / 2
        guard line.points.count > 1 else {
            let p = line.points.first ?? Point(x: 0, y: 0)
            return CGPath(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: line.width, height: line.width), transform: nil)
        }
        let path = CGMutablePath()
        path.addLines(between: line.points.map { CGPoint(x: $0.x, y: $0.y) })
        return path.copy(strokingWithWidth: line.width, lineCap: .round, lineJoin: .round, miterLimit: 10)
    }
}
