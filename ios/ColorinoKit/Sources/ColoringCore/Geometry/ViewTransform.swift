import Foundation

/// Zoom and pan of the canvas (spec/svg-profile-v1.md §7).
public struct ViewState: Equatable, Sendable {
    public var zoom: Double
    public var panX: Double
    public var panY: Double

    public init(zoom: Double = 1, panX: Double = 0, panY: Double = 0) {
        self.zoom = zoom
        self.panX = panX
        self.panY = panY
    }

    public static let reset = ViewState()
}

/// Affine matrix: x' = a·x + c·y + tx, y' = b·x + d·y + ty.
public struct AffineMatrix: Equatable, Sendable {
    public var a, b, c, d, tx, ty: Double

    public init(a: Double, b: Double, c: Double, d: Double, tx: Double, ty: Double) {
        self.a = a
        self.b = b
        self.c = c
        self.d = d
        self.tx = tx
        self.ty = ty
    }

    public func apply(_ p: Point) -> Point {
        Point(x: a * p.x + c * p.y + tx, y: b * p.x + d * p.y + ty)
    }

    public var inverted: AffineMatrix {
        let det = a * d - b * c
        precondition(det != 0, "Matrix is not invertible.")
        return AffineMatrix(a: d / det, b: -b / det, c: -c / det, d: a / det, tx: (c * ty - d * tx) / det, ty: (b * tx - a * ty) / det)
    }

    public var values: [Double] { [a, b, c, d, tx, ty] }
}

/// screen = T(pan) · S(zoom) · F(fit) · svg
public struct ViewTransform: Sendable {
    public static let zoomRange: ClosedRange<Double> = 1 ... 6
    public static let minVisibleFraction = 0.25
    /// Tap tolerance for the nearest-edge fallback, in canvas points.
    public static let tapTolerancePoints = 12.0

    public let canvas: Size
    public let viewBox: Size

    public init(canvas: Size, viewBox: Size) {
        self.canvas = canvas
        self.viewBox = viewBox
    }

    public var fitScale: Double { min(canvas.width / viewBox.width, canvas.height / viewBox.height) }
    public var fitOffsetX: Double { (canvas.width - viewBox.width * fitScale) / 2 }
    public var fitOffsetY: Double { (canvas.height - viewBox.height * fitScale) / 2 }

    public func matrix(_ view: ViewState) -> AffineMatrix {
        let k = view.zoom * fitScale
        return AffineMatrix(a: k, b: 0, c: 0, d: k, tx: view.zoom * fitOffsetX + view.panX, ty: view.zoom * fitOffsetY + view.panY)
    }

    public func svgPoint(fromCanvas p: Point, view: ViewState) -> Point {
        matrix(view).inverted.apply(p)
    }

    public func canvasPoint(fromSVG p: Point, view: ViewState) -> Point {
        matrix(view).apply(p)
    }

    /// The 12 pt tap tolerance in SVG units for this view.
    public func tapTolerance(_ view: ViewState) -> Double {
        Self.tapTolerancePoints / (fitScale * view.zoom)
    }

    /// Converts a size chosen on screen (brush width) to SVG units.
    public func svgLength(fromCanvas length: Double, view: ViewState) -> Double {
        length / (fitScale * view.zoom)
    }

    public func clampPan(_ view: ViewState) -> ViewState {
        func clamp(_ pan: Double, canvasSize: Double, offset: Double, size: Double) -> Double {
            let shown = view.zoom * size * fitScale
            let base = view.zoom * offset
            let lower = Self.minVisibleFraction * shown - shown - base
            let upper = canvasSize - Self.minVisibleFraction * shown - base
            return min(upper, max(lower, pan))
        }
        return ViewState(
            zoom: view.zoom,
            panX: clamp(view.panX, canvasSize: canvas.width, offset: fitOffsetX, size: viewBox.width),
            panY: clamp(view.panY, canvasSize: canvas.height, offset: fitOffsetY, size: viewBox.height)
        )
    }

    /// A pinch by `factor` anchored at canvas point `anchor`; zoom then pan are clamped.
    public func pinch(_ view: ViewState, factor: Double, anchor: Point) -> ViewState {
        let zoom = min(Self.zoomRange.upperBound, max(Self.zoomRange.lowerBound, view.zoom * factor))
        let r = zoom / view.zoom
        return clampPan(ViewState(zoom: zoom, panX: anchor.x - r * (anchor.x - view.panX), panY: anchor.y - r * (anchor.y - view.panY)))
    }

    /// A one-finger-pair drag by (dx, dy) canvas points, clamped.
    public func pan(_ view: ViewState, dx: Double, dy: Double) -> ViewState {
        clampPan(ViewState(zoom: view.zoom, panX: view.panX + dx, panY: view.panY + dy))
    }
}
