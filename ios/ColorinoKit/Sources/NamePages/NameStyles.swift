import ColoringCore
import CoreGraphics
import Foundation

/// Geometry for the name page styles (spec/name-pages-v1.md §4.1–§4.3):
/// bending a path onto an arch, balloon shapes and letter patterns.
enum NameStyles {
    // MARK: Arc (§4.1)

    private static func lerp(_ a: CGPoint, _ b: CGPoint, _ t: Double) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }

    /// The blossom of a Bézier with control points `p` at parameters `us`
    /// (one per de Casteljau level). Equal parameters give a point on the curve;
    /// mixed ones give the control points of a piece of it.
    private static func blossom(_ p: [CGPoint], _ us: [Double]) -> CGPoint {
        var level = p
        for u in us {
            level = zip(level, level.dropFirst()).map { lerp($0, $1, u) }
        }
        return level[0]
    }

    /// Bends every point of `path` onto the arch of `box`, first splitting each
    /// segment into `k = min(8, max(1, ceil(chord / 40)))` pieces.
    static func bent(_ path: CGPath, box: NameLayout.Box, radius: Double) -> CGPath {
        let out = CGMutablePath()
        func b(_ p: CGPoint) -> CGPoint {
            let q = NameLayout.bend((Double(p.x), Double(p.y)), box: box, radius: radius)
            return CGPoint(x: q.x, y: q.y)
        }
        func pieces(_ from: CGPoint, _ to: CGPoint) -> Int {
            let chord = hypot(Double(to.x - from.x), Double(to.y - from.y))
            return min(8, max(1, Int((chord / 40).rounded(.up))))
        }
        var current = CGPoint.zero
        var start = CGPoint.zero
        var open = false
        func line(to q: CGPoint) {
            let k = pieces(current, q)
            for i in 1 ... k {
                out.addLine(to: b(lerp(current, q, Double(i) / Double(k))))
            }
            current = q
        }
        path.applyWithBlock { element in
            let e = element.pointee
            switch e.type {
            case .moveToPoint:
                current = e.points[0]
                start = current
                open = true
                out.move(to: b(current))
            case .addLineToPoint:
                line(to: e.points[0])
            case .addQuadCurveToPoint:
                let p = [current, e.points[0], e.points[1]]
                let k = pieces(current, e.points[1])
                for i in 0 ..< k {
                    let t0 = Double(i) / Double(k)
                    let t1 = Double(i + 1) / Double(k)
                    out.addQuadCurve(to: b(blossom(p, [t1, t1])), control: b(blossom(p, [t0, t1])))
                }
                current = e.points[1]
            case .addCurveToPoint:
                let p = [current, e.points[0], e.points[1], e.points[2]]
                let k = pieces(current, e.points[2])
                for i in 0 ..< k {
                    let t0 = Double(i) / Double(k)
                    let t1 = Double(i + 1) / Double(k)
                    out.addCurve(
                        to: b(blossom(p, [t1, t1, t1])),
                        control1: b(blossom(p, [t0, t0, t1])),
                        control2: b(blossom(p, [t0, t1, t1]))
                    )
                }
                current = e.points[2]
            case .closeSubpath:
                if open, current != start { line(to: start) }
                out.closeSubpath()
                current = start
                open = false
            @unknown default:
                break
            }
        }
        return out
    }

    // MARK: Balloons (§4.2)

    static let kappa = 0.5522847498

    /// Body (ellipse) and knot (triangle), both clockwise on screen.
    static func balloon(_ b: NameLayout.Balloon, rx: Double, ry: Double) -> CGPath {
        let (x, y, k) = (b.centerX, b.centerY, kappa)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: x, y: y - ry))
        path.addCurve(to: CGPoint(x: x + rx, y: y), control1: CGPoint(x: x + k * rx, y: y - ry), control2: CGPoint(x: x + rx, y: y - k * ry))
        path.addCurve(to: CGPoint(x: x, y: y + ry), control1: CGPoint(x: x + rx, y: y + k * ry), control2: CGPoint(x: x + k * rx, y: y + ry))
        path.addCurve(to: CGPoint(x: x - rx, y: y), control1: CGPoint(x: x - k * rx, y: y + ry), control2: CGPoint(x: x - rx, y: y + k * ry))
        path.addCurve(to: CGPoint(x: x, y: y - ry), control1: CGPoint(x: x - rx, y: y - k * ry), control2: CGPoint(x: x - k * rx, y: y - ry))
        path.closeSubpath()
        path.move(to: CGPoint(x: x, y: y + 0.96 * ry))
        path.addLine(to: CGPoint(x: x + 0.14 * rx, y: y + ry + 0.18 * rx))
        path.addLine(to: CGPoint(x: x - 0.14 * rx, y: y + ry + 0.18 * rx))
        path.closeSubpath()
        return path
    }

    /// The balloon's string, an open cubic.
    static func string(_ b: NameLayout.Balloon, rx: Double, ry: Double, cellWidth cw: Double) -> CGPath {
        let s = CGPoint(x: b.centerX, y: b.centerY + ry + 0.18 * rx)
        let e = CGPoint(x: b.centerX, y: b.stringEnd)
        let dy = e.y - s.y
        let path = CGMutablePath()
        path.move(to: s)
        path.addCurve(to: e, control1: CGPoint(x: b.centerX + 0.18 * cw, y: s.y + dy / 3), control2: CGPoint(x: b.centerX - 0.18 * cw, y: s.y + 2 * dy / 3))
        return path
    }

    // MARK: Patterns (§4.3)

    enum Pattern: Int, CaseIterable {
        case stripes, dots, zigzag
    }

    /// The pattern's shapes covering `area`, anchored at `(ax, ay)` with unit `u`.
    static func pattern(_ kind: Pattern, covering area: CGRect, anchorX ax: Double, anchorY ay: Double, unit u: Double) -> CGPath {
        let path = CGMutablePath()
        let r = area.insetBy(dx: -2 * u, dy: -2 * u)
        switch kind {
        case .stripes:
            let s2 = 2.0.squareRoot()
            let corners = [CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY)]
            let ts = corners.map { ((Double($0.x) - ax) + (Double($0.y) - ay)) / s2 }
            let vs = corners.map { ((Double($0.x) - ax) - (Double($0.y) - ay)) / s2 }
            let (vMin, vMax) = (vs.min()!, vs.max()!)
            func at(_ t: Double, _ v: Double) -> CGPoint {
                CGPoint(x: ax + (t + v) / s2, y: ay + (t - v) / s2)
            }
            let first = Int((ts.min()! / (2 * u)).rounded(.down)) - 1
            let last = Int((ts.max()! / (2 * u)).rounded(.up)) + 1
            for m in first ... last {
                let t0 = 2 * Double(m) * u
                let t1 = t0 + u
                // Clockwise on screen.
                path.addLines(between: [at(t0, vMax), at(t1, vMax), at(t1, vMin), at(t0, vMin)])
                path.closeSubpath()
            }
        case .dots:
            let radius = 0.42 * u
            let rows = Int(((Double(r.minY) - ay) / (1.56 * u)).rounded(.down)) ... Int(((Double(r.maxY) - ay) / (1.56 * u)).rounded(.up))
            for b in rows {
                let shift = b % 2 != 0 ? 0.9 * u : 0
                let cols = Int(((Double(r.minX) - ax - shift) / (1.8 * u)).rounded(.down)) ... Int(((Double(r.maxX) - ax - shift) / (1.8 * u)).rounded(.up))
                for a in cols {
                    let cx = ax + Double(a) * 1.8 * u + shift
                    let cy = ay + Double(b) * 1.56 * u
                    path.addEllipse(in: CGRect(x: cx - radius, y: cy - radius, width: 2 * radius, height: 2 * radius))
                }
            }
        case .zigzag:
            let cols = Int(((Double(r.minX) - ax) / u).rounded(.down)) ... Int(((Double(r.maxX) - ax) / u).rounded(.up))
            let rows = Int(((Double(r.minY) - ay) / (2 * u)).rounded(.down)) ... Int(((Double(r.maxY) - ay) / (2 * u)).rounded(.up))
            for b in rows {
                let top = cols.map { a in
                    CGPoint(x: ax + Double(a) * u, y: ay + 2 * Double(b) * u + (a % 2 == 0 ? -0.4 * u : 0.4 * u))
                }
                let bottom = top.reversed().map { CGPoint(x: $0.x, y: $0.y + u) }
                path.addLines(between: top + bottom)
                path.closeSubpath()
            }
        }
        return path
    }

    /// Area enclosed by a path (non-zero), from its flattened outline.
    static func area(_ path: CGPath, viewBox: Size) -> Double {
        abs(ProfileWriter.subpaths(of: path, viewBox: viewBox).reduce(0) { $0 + ProfileWriter.signedArea(Flattener.polygon($1)) })
    }
}
