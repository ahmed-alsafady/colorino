#if canImport(CoreGraphics)
import ColoringCore
import CoreGraphics

/// The single draw function for screen, thumbnails and PDF
/// (spec/svg-profile-v1.md §10, spec/artwork-format-v1.md §3.4–3.5).
/// It draws in SVG units: callers set the context's transform first.
public enum ColoringRenderer {
    /// Draws the page: white, the page background's fill and clipped strokes,
    /// each region's fill then its clipped strokes, then line art on top.
    public static func draw(_ scene: RenderScene, state: ArtworkState, liveStroke: Stroke? = nil, in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }

        context.setFillColor(RGBColor.white.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: scene.viewBox.width, height: scene.viewBox.height))

        var strokesByRegion: [String: [Stroke]] = [:]
        for stroke in state.strokes { strokesByRegion[stroke.regionID, default: []].append(stroke) }
        if let liveStroke { strokesByRegion[liveStroke.regionID, default: []].append(liveStroke) }

        for region in [scene.background] + scene.regions {
            drawRegion(region, fill: state.fills[region.id] ?? region.defaultColor, strokes: strokesByRegion[region.id] ?? [], in: context)
        }
        for line in scene.lineArt { drawLineArt(line, in: context) }
    }

    /// Draws a stroke in progress onto an image of the page that does not
    /// show it yet, repainting only inside `area` (SVG units; default: the
    /// whole stroke). Inside that rectangle everything near it is repainted
    /// from scratch in paint order, so the result equals a full render with
    /// the stroke added. Called once per touch move with the area around
    /// the newest points, it keeps each frame's work small.
    public static func drawLive(_ stroke: Stroke, scene: RenderScene, state: ArtworkState, area: CGRect? = nil, in context: CGContext) {
        guard scene.region(stroke.regionID) != nil else { return }
        let requested = area ?? strokeBounds(stroke)
        guard !requested.isNull, !requested.isEmpty else { return }
        // Grow the area to whole device pixels: a clip edge through a pixel
        // would blend new paint with old there, and those partial blends
        // pile up over many touch moves.
        let rect = context.convertToUserSpace(context.convertToDeviceSpace(requested).integral)
        context.saveGState()
        defer { context.restoreGState() }
        context.clip(to: rect)

        context.setFillColor(RGBColor.white.cgColor)
        context.fill(rect)
        for region in [scene.background] + scene.regions where region.path.boundingBoxOfPath.intersects(rect) {
            var strokes = state.strokes.filter { $0.regionID == region.id && strokeBounds($0).intersects(rect) }
            if region.id == stroke.regionID { strokes.append(stroke) }
            drawRegion(region, fill: state.fills[region.id] ?? region.defaultColor, strokes: strokes, in: context)
        }
        for line in scene.lineArt where line.path.boundingBoxOfPath.intersects(rect) {
            drawLineArt(line, in: context)
        }
    }

    /// The area a stroke's newest points can change: the bounds of its last
    /// `count` points (the curve through them moves as points arrive),
    /// grown by half the width plus a unit.
    public static func recentArea(of stroke: Stroke, lastPoints count: Int) -> CGRect {
        let n = stroke.points.count / 2
        let from = max(0, n - count)
        let tail = Stroke(id: stroke.id, tool: stroke.tool, regionID: stroke.regionID, color: stroke.color,
                          width: stroke.width, points: Array(stroke.points[(2 * from)...]))
        return strokeBounds(tail)
    }

    static func strokeBounds(_ stroke: Stroke) -> CGRect {
        var minX = Double.infinity, minY = Double.infinity, maxX = -Double.infinity, maxY = -Double.infinity
        var i = 0
        while i + 1 < stroke.points.count {
            minX = min(minX, stroke.points[i]); maxX = max(maxX, stroke.points[i])
            minY = min(minY, stroke.points[i + 1]); maxY = max(maxY, stroke.points[i + 1])
            i += 2
        }
        guard minX <= maxX else { return .null }
        let r = stroke.width / 2 + 1
        return CGRect(x: minX - r, y: minY - r, width: maxX - minX + 2 * r, height: maxY - minY + 2 * r)
    }

    static func drawRegion(_ region: RenderScene.Region, fill: RGBColor, strokes: [Stroke], in context: CGContext) {
        context.addPath(region.path)
        context.setFillColor(fill.cgColor)
        context.fillPath(using: region.fillRule)
        guard !strokes.isEmpty else { return }
        context.saveGState()
        context.addPath(region.path)
        context.clip(using: region.fillRule)
        for stroke in strokes {
            // An eraser stroke paints the region's current fill (spec §3.5).
            draw(stroke, color: stroke.color ?? fill, in: context)
        }
        context.restoreGState()
    }

    static func drawLineArt(_ line: RenderScene.LineArt, in context: CGContext) {
        context.addPath(line.path)
        context.setFillColor(line.color.cgColor)
        context.fillPath(using: line.fillRule)
    }

    /// The transform from SVG units to a canvas of `canvas` points, for the
    /// given view (same matrix as ViewTransform, with y pointing down).
    public static func transform(canvas: Size, viewBox: Size, view: ViewState = .reset) -> CGAffineTransform {
        let m = ViewTransform(canvas: canvas, viewBox: viewBox).matrix(view)
        return CGAffineTransform(a: m.a, b: m.b, c: m.c, d: m.d, tx: m.tx, ty: m.ty)
    }

    /// The path of a stroke's centre line (spec/artwork-format-v1.md §3.4).
    public static func centerline(_ stroke: Stroke) -> CGPath {
        let path = CGMutablePath()
        let n = stroke.points.count / 2
        guard n >= 2 else { return path }
        func p(_ i: Int) -> CGPoint { CGPoint(x: stroke.points[2 * i], y: stroke.points[2 * i + 1]) }
        path.move(to: p(0))
        if n == 2 {
            path.addLine(to: p(1))
            return path
        }
        for i in 1 ... n - 2 {
            let a = p(i), b = p(i + 1)
            path.addQuadCurve(to: CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), control: a)
        }
        path.addLine(to: p(n - 1))
        return path
    }

    static func draw(_ stroke: Stroke, color: RGBColor, in context: CGContext) {
        let n = stroke.points.count / 2
        guard n >= 1 else { return }
        context.setFillColor(color.cgColor)
        context.setStrokeColor(color.cgColor)
        if n == 1 {
            let r = stroke.width / 2
            context.fillEllipse(in: CGRect(x: stroke.points[0] - r, y: stroke.points[1] - r, width: 2 * r, height: 2 * r))
            return
        }
        context.setLineWidth(stroke.width)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.addPath(centerline(stroke))
        context.strokePath()
    }
}
#endif
