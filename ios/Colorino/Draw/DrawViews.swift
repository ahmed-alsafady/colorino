import ColoringCore
import DrawTrace
import SwiftUI

/// Fits a page's viewBox into a view, centred, and converts between the
/// view's points and page units.
struct PageFit {
    let scale: CGFloat
    let origin: CGPoint

    init(size: CGSize, viewBox: Size = DrawnRegions.viewBox) {
        let w = CGFloat(viewBox.width), h = CGFloat(viewBox.height)
        let scale = max(0.0001, min(size.width / w, size.height / h))
        self.scale = scale
        origin = CGPoint(x: (size.width - w * scale) / 2, y: (size.height - h * scale) / 2)
    }

    func view(_ p: Point) -> CGPoint {
        CGPoint(x: origin.x + CGFloat(p.x) * scale, y: origin.y + CGFloat(p.y) * scale)
    }

    func page(_ p: CGPoint) -> Point {
        Point(x: Double((p.x - origin.x) / scale), y: Double((p.y - origin.y) / scale))
    }

    /// The page's rectangle in the view.
    var pageRect: CGRect {
        let box = DrawnRegions.viewBox
        return CGRect(x: origin.x, y: origin.y, width: CGFloat(box.width) * scale, height: CGFloat(box.height) * scale)
    }

    /// A round-capped polyline through page points (one point = a dot).
    func path(_ points: [Point], closed: Bool = false) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: view(first))
        if points.count == 1 {
            path.addLine(to: view(first))
        } else {
            for p in points.dropFirst() { path.addLine(to: view(p)) }
        }
        if closed { path.closeSubpath() }
        return path
    }
}

/// Pen lines drawn the way the built page will draw them: plum, round
/// caps and joins (spec/drawn-pages-v1.md §5).
struct PenLinesLayer: View {
    let lines: [PenLine]
    var live: PenLine?

    var body: some View {
        Canvas { context, size in
            let fit = PageFit(size: size)
            for line in lines + (live.map { [$0] } ?? []) {
                let style = StrokeStyle(lineWidth: CGFloat(line.width) * fit.scale, lineCap: .round, lineJoin: .round)
                context.stroke(fit.path(line.points), with: .color(Brand.plum), style: style)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A drawing on the shelf: its built page with its coloring once it has
/// one, else just its lines.
struct DrawingThumbnail: View {
    let record: DrawingRecord

    var body: some View {
        if record.pageVersion > 0 {
            PageThumbnail(pageID: record.pageID)
        } else {
            PenLinesLayer(lines: record.lines)
                .padding(6)
                .background(StickerBackground(fill: .white, edge: Brand.neutralEdge, radius: Brand.Radius.small))
        }
    }
}

/// A trace page's guide (spec/trace-pages-v1.md §4) and the child's ink.
/// Lines before `current` are traced and drawn solid.
struct TraceGuideLayer: View {
    let page: TracePage
    var current = 0
    var ink: [[Point]] = []
    var liveInk: [Point] = []
    /// Fades the guide when the page's own line art takes over.
    var guideOpacity: Double = 1

    static let dotColor = Brand.plumSoft
    static let startColor = Brand.teal
    static let inkColor = Brand.grape

    var body: some View {
        Canvas { context, size in
            let fit = PageFit(size: size)
            var guide = context
            guide.opacity = guideOpacity
            switch page.level {
            case .dots: drawDots(&guide, fit)
            case .numbers: drawNumbers(&guide, fit)
            }
            let style = StrokeStyle(lineWidth: CGFloat(TraceRules.inkWidth) * fit.scale, lineCap: .round, lineJoin: .round)
            for stroke in ink + [liveInk] where !stroke.isEmpty {
                context.stroke(fit.path(stroke), with: .color(Self.inkColor.opacity(0.85)), style: style)
            }
        }
        .accessibilityHidden(true)
    }

    private func solid(_ line: GuideLine, _ context: inout GraphicsContext, _ fit: PageFit) {
        let style = StrokeStyle(lineWidth: 12 * fit.scale, lineCap: .round, lineJoin: .round)
        context.stroke(fit.path(line.points, closed: line.closed), with: .color(Brand.plum), style: style)
    }

    private func dot(_ p: Point, radius: Double, _ color: Color, _ context: inout GraphicsContext, _ fit: PageFit) {
        let c = fit.view(p)
        let r = CGFloat(radius) * fit.scale
        context.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: .color(color))
    }

    private func drawDots(_ context: inout GraphicsContext, _ fit: PageFit) {
        for (index, line) in page.lines.enumerated() {
            if index < current {
                solid(line, &context, fit)
                continue
            }
            let color = Self.dotColor.opacity(index == current ? 1 : 0.35)
            for p in line.dots { dot(p, radius: TraceRules.dotRadius, color, &context, fit) }
        }
        if current < page.lines.count {
            start(page.lines[current], &context, fit)
        }
    }

    private func drawNumbers(_ context: inout GraphicsContext, _ fit: PageFit) {
        let positions = TraceRules.numberPositions(page.lines)
        var number = 0
        for (index, line) in page.lines.enumerated() {
            if index < current { solid(line, &context, fit) }
            let faded = index > current
            for (i, p) in line.points.enumerated() {
                let isStart = index == current && i == 0
                let color = isStart ? Self.startColor : Self.dotColor.opacity(faded ? 0.5 : 1)
                dot(p, radius: isStart ? TraceRules.startRadius : TraceRules.stopRadius, color, &context, fit)
                if number < positions.count {
                    let label = Text(verbatim: String(number + 1))
                        .font(.custom("Nunito-ExtraBold", fixedSize: CGFloat(TraceRules.numberSize) * fit.scale))
                        .foregroundStyle(Brand.plum.opacity(faded ? 0.5 : 1))
                    context.draw(label, at: fit.view(positions[number]))
                }
                number += 1
            }
        }
    }

    /// The green start dot and an arrow along the line.
    private func start(_ line: GuideLine, _ context: inout GraphicsContext, _ fit: PageFit) {
        let a = line.point(at: 0)
        dot(a, radius: TraceRules.startRadius, Self.startColor, &context, fit)
        let b = line.point(at: min(40, line.length))
        let dx = b.x - a.x, dy = b.y - a.y
        let d = (dx * dx + dy * dy).squareRoot()
        guard d > 0 else { return }
        let ux = dx / d, uy = dy / d
        // A small triangle just past the start dot, pointing the way to go.
        let tip = Point(x: a.x + ux * 62, y: a.y + uy * 62)
        let base = Point(x: a.x + ux * 34, y: a.y + uy * 34)
        let left = Point(x: base.x - uy * 16, y: base.y + ux * 16)
        let right = Point(x: base.x + uy * 16, y: base.y - ux * 16)
        var arrow = Path()
        arrow.move(to: fit.view(tip))
        arrow.addLine(to: fit.view(left))
        arrow.addLine(to: fit.view(right))
        arrow.closeSubpath()
        context.fill(arrow, with: .color(Self.startColor))
    }
}
