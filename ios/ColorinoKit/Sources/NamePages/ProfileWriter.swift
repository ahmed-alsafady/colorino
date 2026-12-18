import ColoringCore
import CoreGraphics
import CryptoKit
import Foundation

/// Writes Colorino SVG Profile v1 files (spec/svg-profile-v1.md §2–§3) from
/// native paths: absolute M, L, Q, C, Z only, at most 3 decimals, every
/// subpath closed, nothing outside the viewBox, no sliver under 1 square unit.
package enum ProfileWriter {
    package struct RegionPath {
        package let id: String
        package let fillRule: FillRule
        package let subpaths: [Subpath]

        package init(id: String, fillRule: FillRule, subpaths: [Subpath]) {
            self.id = id
            self.fillRule = fillRule
            self.subpaths = subpaths
        }
    }

    package struct LineArtPath {
        package let fill: RGBColor
        package let fillRule: FillRule
        package let subpaths: [Subpath]

        package init(fill: RGBColor, fillRule: FillRule, subpaths: [Subpath]) {
            self.fill = fill
            self.fillRule = fillRule
            self.subpaths = subpaths
        }
    }

    package static let minSubpathArea = 1.0

    /// A number with at most 3 decimals and no trailing zeros ("12.5", "0", "-3.125").
    package static func number(_ value: Double) -> String {
        let rounded = (value * 1000).rounded() / 1000
        if rounded == 0 { return "0" }
        var text = String(format: "%.3f", rounded)
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return text
    }

    /// Path data for closed subpaths, single spaces between tokens.
    package static func pathData(_ subpaths: [Subpath]) -> String {
        var parts: [String] = []
        func p(_ point: Point) -> String { "\(number(point.x)) \(number(point.y))" }
        for sp in subpaths {
            parts.append("M \(p(sp.start))")
            for segment in sp.segments {
                switch segment {
                case let .line(to): parts.append("L \(p(to))")
                case let .quad(c, to): parts.append("Q \(p(c)) \(p(to))")
                case let .cubic(c1, c2, to): parts.append("C \(p(c1)) \(p(c2)) \(p(to))")
                }
            }
            parts.append("Z")
        }
        return parts.joined(separator: " ")
    }

    /// The closed subpaths of a native path, every coordinate rounded to 3
    /// decimals and clamped to the viewBox; slivers under 1 square unit and
    /// subpaths without segments are dropped.
    package static func subpaths(of path: CGPath, viewBox: Size) -> [Subpath] {
        func pt(_ p: CGPoint) -> Point {
            let x = min(max(Double(p.x), 0), viewBox.width)
            let y = min(max(Double(p.y), 0), viewBox.height)
            return Point(x: (x * 1000).rounded() / 1000, y: (y * 1000).rounded() / 1000)
        }
        var out: [Subpath] = []
        var current: Subpath?
        var lastStart = Point(x: 0, y: 0)
        func finish() {
            if let sp = current, !sp.segments.isEmpty { out.append(sp) }
            current = nil
        }
        func ensureOpen() {
            if current == nil { current = Subpath(start: lastStart, segments: []) }
        }
        path.applyWithBlock { element in
            let e = element.pointee
            switch e.type {
            case .moveToPoint:
                finish()
                lastStart = pt(e.points[0])
                current = Subpath(start: lastStart, segments: [])
            case .addLineToPoint:
                ensureOpen()
                current?.segments.append(.line(to: pt(e.points[0])))
            case .addQuadCurveToPoint:
                ensureOpen()
                current?.segments.append(.quad(control: pt(e.points[0]), to: pt(e.points[1])))
            case .addCurveToPoint:
                ensureOpen()
                current?.segments.append(.cubic(control1: pt(e.points[0]), control2: pt(e.points[1]), to: pt(e.points[2])))
            case .closeSubpath:
                finish()
            @unknown default:
                break
            }
        }
        finish()
        return out.filter { abs(signedArea(Flattener.polygon($0))) >= minSubpathArea }
    }

    package static func signedArea(_ polygon: [Point]) -> Double {
        guard polygon.count > 2 else { return 0 }
        var a = 0.0
        for i in polygon.indices {
            let p = polygon[i]
            let q = polygon[(i + 1) % polygon.count]
            a += p.x * q.y - q.x * p.y
        }
        return a / 2
    }

    /// The whole profile SVG document.
    package static func svg(id: String, version: Int = 1, viewBox: Size, regions: [RegionPath], lineArt: [LineArtPath]) -> String {
        var lines = [
            "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 \(number(viewBox.width)) \(number(viewBox.height))\" data-colorino-id=\"\(id)\" data-colorino-version=\"\(version)\">",
            "  <g id=\"regions\">",
        ]
        for r in regions {
            lines.append("    <path id=\"\(r.id)\" fill-rule=\"\(r.fillRule.rawValue)\" d=\"\(pathData(r.subpaths))\"/>")
        }
        lines.append("  </g>")
        lines.append("  <g id=\"lineart\">")
        for l in lineArt where !l.subpaths.isEmpty {
            lines.append("    <path fill=\"\(l.fill.hex)\" fill-rule=\"\(l.fillRule.rawValue)\" d=\"\(pathData(l.subpaths))\"/>")
        }
        lines.append("  </g>")
        lines.append("</svg>")
        return lines.joined(separator: "\n") + "\n"
    }

    package static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
