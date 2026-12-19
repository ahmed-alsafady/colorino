#if canImport(CoreGraphics)
import ColoringCore
import CoreGraphics
import SVGProfile

/// An illustration turned into native paths once, then drawn many times
/// (spec/svg-profile-v1.md §10). Paths are in SVG units. Nothing changes after
/// `init` and its CGPaths are immutable, so a scene can be drawn on any thread.
public final class RenderScene: @unchecked Sendable {
    public struct Region {
        public let id: String
        public let path: CGPath
        public let fillRule: CGPathFillRule
        public let defaultColor: RGBColor
    }

    public struct LineArt {
        public let path: CGPath
        public let fillRule: CGPathFillRule
        public let color: RGBColor
    }

    public let viewBox: Size
    /// The page background (spec/svg-profile-v1.md §8.1): the whole viewBox,
    /// drawn before every region, white unless the child colors it.
    public let background: Region
    public let regions: [Region]
    public let lineArt: [LineArt]
    private let regionIndex: [String: Int]

    /// - Parameter defaultColors: the manifest's default color per region; missing ones are white.
    public init(document: ProfileDocument, defaultColors: [String: RGBColor] = [:]) {
        viewBox = document.viewBox
        background = Region(
            id: Identifier.background,
            path: CGPath(rect: CGRect(x: 0, y: 0, width: document.viewBox.width, height: document.viewBox.height), transform: nil),
            fillRule: .winding,
            defaultColor: .white
        )
        regions = document.regions.map {
            Region(
                id: $0.id,
                path: Self.path($0.subpaths),
                fillRule: $0.fillRule.cgRule,
                defaultColor: defaultColors[$0.id] ?? .white
            )
        }
        lineArt = document.lineArt.map {
            LineArt(path: Self.path($0.subpaths), fillRule: $0.fillRule.cgRule, color: $0.fill)
        }
        regionIndex = Dictionary(uniqueKeysWithValues: regions.enumerated().map { ($1.id, $0) })
    }

    /// A region by id; `background` is the page background.
    public func region(_ id: String) -> Region? {
        if id == Identifier.background { return background }
        return regionIndex[id].map { regions[$0] }
    }

    public static func path(_ subpaths: [Subpath]) -> CGPath {
        let path = CGMutablePath()
        for subpath in subpaths {
            path.move(to: subpath.start.cg)
            for segment in subpath.segments {
                switch segment {
                case let .line(to):
                    path.addLine(to: to.cg)
                case let .quad(control, to):
                    path.addQuadCurve(to: to.cg, control: control.cg)
                case let .cubic(control1, control2, to):
                    path.addCurve(to: to.cg, control1: control1.cg, control2: control2.cg)
                }
            }
            path.closeSubpath()
        }
        return path
    }
}

extension FillRule {
    var cgRule: CGPathFillRule { self == .evenodd ? .evenOdd : .winding }
}

extension Point {
    var cg: CGPoint { CGPoint(x: x, y: y) }
}

extension RGBColor {
    /// The color in sRGB, the color space every Colorino surface draws in.
    public var cgColor: CGColor {
        CGColor(srgbRed: CGFloat(red) / 255, green: CGFloat(green) / 255, blue: CGFloat(blue) / 255, alpha: 1)
    }
}
#endif
