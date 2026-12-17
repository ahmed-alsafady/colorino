import ColoringCore

/// A validation finding. Codes are listed in spec/svg-profile-v1.md §12.
public struct ProfileIssue: Equatable, Sendable, CustomStringConvertible {
    public let code: String
    public let message: String
    public let `where`: String?

    public init(code: String, message: String, where location: String? = nil) {
        self.code = code
        self.message = message
        self.where = location
    }

    public var description: String { "\(code)\(self.where.map { " [\($0)]" } ?? ""): \(message)" }
}

public struct ProfileRegion: Equatable, Sendable {
    public let id: String
    public let fillRule: FillRule
    public let subpaths: [Subpath]
}

public struct ProfileLineArt: Equatable, Sendable {
    public let fill: RGBColor
    public let fillRule: FillRule
    public let subpaths: [Subpath]
}

/// A parsed, valid Colorino SVG Profile v1 illustration.
public struct ProfileDocument: Equatable, Sendable {
    public let illustrationID: String
    public let version: Int
    public let viewBox: Size
    /// Fillable regions in paint order (first is bottom-most).
    public let regions: [ProfileRegion]
    /// Outlines, painted on top of everything in file order.
    public let lineArt: [ProfileLineArt]

    public var regionIDs: [String] { regions.map(\.id) }

    /// Hit-tester over the regions (spec/svg-profile-v1.md §8).
    public func makeHitTester() -> HitTester {
        HitTester(regions: regions.map { HitRegion(id: $0.id, fillRule: $0.fillRule, subpaths: $0.subpaths) })
    }
}
