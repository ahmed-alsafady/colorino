import ColoringCore
import Foundation

/// The pictures a child places on book pages (spec/book-pages-v1.md §2),
/// read from `content/book-pieces/pieces.json`.
public struct PieceLibrary: Sendable {
    public struct Text: Sendable, Equatable {
        public let en: String
        public let ar: String

        public init(en: String, ar: String) {
            self.en = en
            self.ar = ar
        }

        public func text(for language: String) -> String { language == "ar" ? ar : en }
    }

    public struct Piece: Sendable, Identifiable {
        public let id: String
        public let title: Text
        /// One subpath each, as written in the file.
        public let paths: [String]
        /// The same subpaths flattened in the 100 box (§4.1).
        public let subpaths: [LocalSubpath]
    }

    public struct Category: Sendable, Identifiable {
        public let id: String
        public let title: Text
        public let pieces: [String]
    }

    public let categories: [Category]
    public let pieces: [String: Piece]

    public init(categories: [Category], pieces: [Piece]) {
        self.categories = categories
        var map: [String: Piece] = [:]
        for piece in pieces { map[piece.id] = piece }
        self.pieces = map
    }

    public enum DecodeError: Error, Equatable {
        case invalid(String)
        case unsupportedVersion(Int)
        case path(String)
    }

    public static func decode(_ data: Data) throws -> PieceLibrary {
        guard case let .object(root) = try JSONValue.parse(data) else { throw DecodeError.invalid("not an object") }
        guard case let .number(version)? = root["pieces_version"] else { throw DecodeError.invalid("pieces_version") }
        guard version == 1 else { throw DecodeError.unsupportedVersion(Int(version)) }
        guard case let .array(rawCategories)? = root["categories"], case let .array(rawPieces)? = root["pieces"] else {
            throw DecodeError.invalid("categories or pieces")
        }
        let categories = try rawCategories.map { raw -> Category in
            guard case let .object(o) = raw, case let .string(id)? = o["id"], case let .array(ids)? = o["pieces"] else {
                throw DecodeError.invalid("category")
            }
            return Category(id: id, title: try text(o["title"]), pieces: ids.compactMap { if case let .string(s) = $0 { s } else { nil } })
        }
        let pieces = try rawPieces.map { raw -> Piece in
            guard case let .object(o) = raw, case let .string(id)? = o["id"], case let .array(paths)? = o["paths"] else {
                throw DecodeError.invalid("piece")
            }
            let strings = paths.compactMap { if case let .string(s) = $0 { s } else { nil } }
            let subpaths = try strings.map { d in
                do {
                    return try PiecePath.flatten(d)
                } catch {
                    throw DecodeError.path("\(id): \(d)")
                }
            }
            return Piece(id: id, title: try text(o["title"]), paths: strings, subpaths: subpaths)
        }
        return PieceLibrary(categories: categories, pieces: pieces)
    }

    private static func text(_ value: JSONValue?) throws -> Text {
        guard case let .object(o)? = value, case let .string(en)? = o["en"], case let .string(ar)? = o["ar"] else {
            throw DecodeError.invalid("title")
        }
        return Text(en: en, ar: ar)
    }
}

/// A subpath of a picture, flattened to points in its 100 box.
public struct LocalSubpath: Sendable, Equatable {
    public let points: [Point]
    public let closed: Bool
}

/// Reading and flattening one subpath of a picture (spec §2, §4.1).
public enum PiecePath {
    public static let box = 100.0
    public static let curveSteps = 16

    public struct PathError: Error, Equatable {
        public let message: String
    }

    enum Token: Equatable {
        case command(Character)
        case number(Double)
    }

    static func tokens(_ d: String) throws(PathError) -> [Token] {
        var out: [Token] = []
        var number = ""
        func flush() throws(PathError) {
            guard !number.isEmpty else { return }
            guard let v = Double(number) else { throw PathError(message: "bad number \(number)") }
            out.append(.number(v))
            number = ""
        }
        for ch in d {
            if ch == "M" || ch == "L" || ch == "C" || ch == "Z" {
                try flush()
                out.append(.command(ch))
            } else if ch.isNumber || ch == "." || ch == "-" {
                if ch == "-", !number.isEmpty { try flush() }
                number.append(ch)
            } else if ch == " " || ch == "," || ch == "\n" || ch == "\t" {
                try flush()
            } else {
                throw PathError(message: "unexpected \(ch)")
            }
        }
        try flush()
        return out
    }

    public static func flatten(_ d: String) throws(PathError) -> LocalSubpath {
        let tokens = try tokens(d)
        var i = 0
        func num() throws(PathError) -> Double {
            guard i < tokens.count, case let .number(v) = tokens[i] else { throw PathError(message: "number expected") }
            i += 1
            guard v >= 0, v <= box else { throw PathError(message: "coordinate \(v) outside the box") }
            return v
        }
        guard tokens.first == .command("M") else { throw PathError(message: "must start with M") }
        i = 1
        var points = [Point(x: try num(), y: try num())]
        var closed = false
        while i < tokens.count {
            guard case let .command(cmd) = tokens[i] else { throw PathError(message: "command expected") }
            i += 1
            if closed { throw PathError(message: "Z must be last") }
            switch cmd {
            case "L":
                points.append(Point(x: try num(), y: try num()))
            case "C":
                let p0 = points[points.count - 1]
                let x1 = try num(), y1 = try num(), x2 = try num(), y2 = try num(), x3 = try num(), y3 = try num()
                for k in 1 ... curveSteps {
                    points.append(cubic(p0.x, p0.y, x1, y1, x2, y2, x3, y3, k))
                }
            case "Z":
                closed = true
                let first = points[0], last = points[points.count - 1]
                if first != last { points.append(first) }
            default:
                throw PathError(message: "unsupported command \(cmd)")
            }
        }
        guard points.count >= 2 else { throw PathError(message: "needs two points") }
        return LocalSubpath(points: points, closed: closed)
    }

    /// One point of a cubic at t = k / 16, in the spec's order (§4.1).
    @inline(never)
    static func cubic(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ x3: Double, _ y3: Double, _ k: Int) -> Point {
        let t = Double(k) / Double(curveSteps)
        let u = 1 - t
        let a = u * u * u
        let b = 3 * u * u * t
        let c = 3 * u * t * t
        let e = t * t * t
        let ax = a * x0, bx = b * x1, cx = c * x2, ex = e * x3
        let ay = a * y0, by = b * y1, cy = c * y2, ey = e * y3
        let x = ((ax + bx) + cx) + ex
        let y = ((ay + by) + cy) + ey
        return Point(x: x, y: y)
    }
}

/// A drawing step of a picture's outline, for showing it on screen.
public enum PieceCommand: Sendable, Equatable {
    case move(Point)
    case line(Point)
    case curve(Point, Point, Point)
    case close
}

public extension PiecePath {
    /// The subpath as drawing steps in its 100 box (same rules as `flatten`).
    static func commands(_ d: String) throws(PathError) -> [PieceCommand] {
        let tokens = try tokens(d)
        var i = 0
        func num() throws(PathError) -> Double {
            guard i < tokens.count, case let .number(v) = tokens[i] else { throw PathError(message: "number expected") }
            i += 1
            return v
        }
        var out: [PieceCommand] = []
        while i < tokens.count {
            guard case let .command(cmd) = tokens[i] else { throw PathError(message: "command expected") }
            i += 1
            switch cmd {
            case "M": out.append(.move(Point(x: try num(), y: try num())))
            case "L": out.append(.line(Point(x: try num(), y: try num())))
            case "C":
                let a = Point(x: try num(), y: try num()), b = Point(x: try num(), y: try num()), c = Point(x: try num(), y: try num())
                out.append(.curve(a, b, c))
            case "Z": out.append(.close)
            default: throw PathError(message: "unsupported command \(cmd)")
            }
        }
        return out
    }
}
