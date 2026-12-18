import Foundation

/// Name layout (spec/name-pages-v1.md §4): picks one or two lines and the
/// scale that fits a name in its box. Pure arithmetic on ink boxes, identical
/// to tools/content-pipeline/src/names/layout.ts.
public enum NameLayout {
    /// `[minX, minY, maxX, maxY]` in font units at an em of 1000, baseline at y = 0, y down.
    public struct InkBox: Equatable, Sendable {
        public var minX: Double
        public var minY: Double
        public var maxX: Double
        public var maxY: Double

        public init(minX: Double, minY: Double, maxX: Double, maxY: Double) {
            self.minX = minX
            self.minY = minY
            self.maxX = maxX
            self.maxY = maxY
        }
    }

    /// `[x, y, w, h]` in SVG units.
    public struct Box: Equatable, Sendable {
        public var x: Double
        public var y: Double
        public var w: Double
        public var h: Double

        public init(x: Double, y: Double, w: Double, h: Double) {
            self.x = x
            self.y = y
            self.w = w
            self.h = h
        }
    }

    public struct Params: Equatable, Sendable {
        public var lineWidth: Double
        public var maxEm: Double
        public var minEm: Double
        public var linePitch: Double

        public init(lineWidth: Double, maxEm: Double, minEm: Double, linePitch: Double) {
            self.lineWidth = lineWidth
            self.maxEm = maxEm
            self.minEm = minEm
            self.linePitch = linePitch
        }
    }

    public struct Line: Equatable, Sendable {
        public var text: String
        public var ink: InkBox

        public init(text: String, ink: InkBox) {
            self.text = text
            self.ink = ink
        }
    }

    public struct Placement: Equatable, Sendable {
        /// Index of the winning candidate.
        public let candidate: Int
        public let lines: [String]
        public let scale: Double
        /// Where each line's origin (baseline start) goes, in SVG units.
        public let origins: [(x: Double, y: Double)]

        public static func == (a: Placement, b: Placement) -> Bool {
            a.candidate == b.candidate && a.lines == b.lines && a.scale == b.scale
                && a.origins.elementsEqual(b.origins) { $0.x == $1.x && $0.y == $1.y }
        }
    }

    static let em = 1000.0
    static let tie = 1e-9

    private static func fit(_ lines: [Line], box: Box, params p: Params) -> (scale: Double, top: Double, bottom: Double) {
        let pitch = p.linePitch * em
        let width = lines.map { $0.ink.maxX - $0.ink.minX }.max() ?? 0
        let top = lines.enumerated().map { $1.ink.minY + Double($0) * pitch }.min() ?? 0
        let bottom = lines.enumerated().map { $1.ink.maxY + Double($0) * pitch }.max() ?? 0
        let scale = min((box.w - p.lineWidth) / width, (box.h - p.lineWidth) / (bottom - top), p.maxEm / em)
        return (scale, top, bottom)
    }

    /// Lays out one name. `candidates[0]` is the one-line candidate (see `NameRules.lineCandidates`).
    public static func layout(_ candidates: [[Line]], box: Box, params p: Params) -> Result<Placement, NameError> {
        var best = -1
        var bestFit = (scale: -Double.infinity, top: 0.0, bottom: 0.0)
        for (i, lines) in candidates.enumerated() {
            let f = fit(lines, box: box, params: p)
            if f.scale > bestFit.scale + tie {
                best = i
                bestFit = f
            }
        }
        guard best >= 0, bestFit.scale * em >= p.minEm else { return .failure(.tooLong) }

        let lines = candidates[best]
        let s = bestFit.scale
        let pitch = p.linePitch * em
        let origins = lines.enumerated().map { i, line in
            (
                x: box.x + box.w / 2 - s * (line.ink.minX + line.ink.maxX) / 2,
                y: box.y + box.h / 2 - s * (bestFit.top + bestFit.bottom) / 2 + s * Double(i) * pitch
            )
        }
        return .success(Placement(candidate: best, lines: lines.map(\.text), scale: s, origins: origins))
    }

    // MARK: Arc (spec §4.1)

    /// Bends a placed point onto the arch of an `arc` template's box.
    public static func bend(_ p: (x: Double, y: Double), box: Box, radius: Double) -> (x: Double, y: Double) {
        let cx = box.x + box.w / 2
        let oy = box.y + box.h / 2 + radius
        let theta = (p.x - cx) / radius
        let rho = oy - p.y
        return (cx + rho * sin(theta), oy - rho * cos(theta))
    }

    // MARK: Letter balloons (spec §4.2)

    public struct Balloon: Equatable, Sendable {
        public let centerX: Double
        public let centerY: Double
        public let row: Int
        /// Where the letter's origin goes.
        public let originX: Double
        public let originY: Double
        /// y where the string ends.
        public let stringEnd: Double
    }

    public struct Balloons: Equatable, Sendable {
        public let rows: Int
        public let perRow: Int
        public let cellWidth: Double
        public let cellHeight: Double
        public let rx: Double
        public let ry: Double
        public let scale: Double
        public let balloons: [Balloon]
    }

    /// One balloon per letter. `inks` are the letters' ink boxes in reading order.
    public static func balloons(_ inks: [InkBox], box: Box, lineWidth lw: Double, maxEm: Double, minEm: Double, rightToLeft: Bool) -> Result<Balloons, NameError> {
        let n = inks.count
        guard n > 0 else { return .failure(.tooLong) }
        var best: (r: Int, c: Int, cw: Double, ch: Double, rx: Double)?
        for r in 1 ... min(4, n) {
            let c = (n + r - 1) / r
            let cw = box.w / Double(c)
            let ch = box.h / Double(r)
            let rx = min(0.42 * cw, 0.3 * ch)
            if best == nil || rx > best!.rx + tie { best = (r, c, cw, ch, rx) }
        }
        let (r, c, cw, ch, rx) = best!
        let ry = 1.2 * rx
        let l = 1.24 * rx
        let lh = 1.24 * ry
        var s = maxEm / em
        for b in inks {
            s = min(s, (l - lw) / (b.maxX - b.minX), (lh - lw) / (b.maxY - b.minY))
        }
        guard s * em >= minEm else { return .failure(.tooLong) }
        let balloons = inks.enumerated().map { j, b in
            let i = j / c
            let q = j - i * c
            let m = i == r - 1 ? n - i * c : c
            let rowStart = box.x + (box.w - Double(m) * cw) / 2
            let slot = rightToLeft ? m - 1 - q : q
            let bx = rowStart + (Double(slot) + 0.5) * cw
            let by = box.y + Double(i) * ch + lw / 2 + ry + (q % 2 == 1 ? 0.05 * ch : 0)
            return Balloon(
                centerX: bx, centerY: by, row: i,
                originX: bx - s * (b.minX + b.maxX) / 2,
                originY: by - s * (b.minY + b.maxY) / 2,
                stringEnd: box.y + Double(i + 1) * ch - lw / 2
            )
        }
        return .success(Balloons(rows: r, perRow: c, cellWidth: cw, cellHeight: ch, rx: rx, ry: ry, scale: s, balloons: balloons))
    }
}
