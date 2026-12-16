import Foundation

/// A point in SVG units or canvas points. Plain Doubles keep this module
/// free of CoreGraphics so the rules are identical to the reference code.
public struct Point: Equatable, Hashable, Sendable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public struct Size: Equatable, Sendable {
    public var width: Double
    public var height: Double

    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }
}

public struct Rect: Equatable, Sendable {
    public var minX: Double
    public var minY: Double
    public var maxX: Double
    public var maxY: Double

    public func contains(_ p: Point) -> Bool {
        p.x >= minX && p.x <= maxX && p.y >= minY && p.y <= maxY
    }

    public func insetBy(_ d: Double) -> Rect {
        Rect(minX: minX + d, minY: minY + d, maxX: maxX - d, maxY: maxY - d)
    }
}

public enum FillRule: String, Sendable {
    case nonzero
    case evenodd
}

public enum PathSegment: Equatable, Sendable {
    case line(to: Point)
    case quad(control: Point, to: Point)
    case cubic(control1: Point, control2: Point, to: Point)

    public var end: Point {
        switch self {
        case let .line(to), let .quad(_, to), let .cubic(_, _, to): to
        }
    }
}

/// A closed subpath of the profile (every subpath ends with Z).
public struct Subpath: Equatable, Sendable {
    public var start: Point
    public var segments: [PathSegment]

    public init(start: Point, segments: [PathSegment]) {
        self.start = start
        self.segments = segments
    }
}
