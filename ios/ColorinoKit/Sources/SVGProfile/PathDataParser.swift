import ColoringCore

/// Strict reader for profile path data (spec/svg-profile-v1.md §3): absolute
/// M, L, Q, C, Z; one command letter per segment; plain decimals with at most
/// three decimal places; every subpath closed.
public enum PathDataParser {
    public struct Result: Sendable {
        public var subpaths: [Subpath] = []
        public var issues: [ProfileIssue] = []
        /// Coordinate pairs, for the file-wide point limit.
        public var pointCount = 0
    }

    private enum Token {
        case command(Character)
        case number(Double)
    }

    public static let maxDecimals = 3

    public static func parse(_ d: String, where location: String? = nil) -> Result {
        var result = Result()
        func fail(_ code: String, _ message: String) -> Result {
            result.issues.append(ProfileIssue(code: code, message: message, where: location))
            return result
        }

        // Tokenize.
        var tokens: [Token] = []
        let chars = Array(d.unicodeScalars)
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if c == " " || c == "," || c == "\n" || c == "\t" || c == "\r" {
                i += 1
            } else if isLetter(c) {
                tokens.append(.command(Character(c)))
                i += 1
            } else if c == "+" || c == "-" || c == "." || isDigit(c) {
                var j = i
                if chars[j] == "+" || chars[j] == "-" { j += 1 }
                var digitsBefore = 0, digitsAfter = 0, sawDot = false
                while j < chars.count {
                    let ch = chars[j]
                    if isDigit(ch) {
                        if sawDot { digitsAfter += 1 } else { digitsBefore += 1 }
                    } else if ch == ".", !sawDot {
                        sawDot = true
                    } else {
                        break
                    }
                    j += 1
                }
                if j < chars.count, chars[j] == "e" || chars[j] == "E" {
                    return fail("path.exponent", "Numbers must be plain decimals without exponents.")
                }
                guard digitsBefore + digitsAfter > 0, let value = Double(String(String.UnicodeScalarView(chars[i ..< j]))) else {
                    return fail("path.syntax", "Invalid number in path data.")
                }
                if digitsAfter > maxDecimals {
                    return fail("path.precision", "A number has more than \(maxDecimals) decimals.")
                }
                tokens.append(.number(value))
                i = j
            } else {
                return fail("path.syntax", "Unexpected character \"\(c)\" in path data.")
            }
        }
        if tokens.isEmpty { return fail("path.empty", "Path data is empty.") }

        // Parse.
        let arity: [Character: Int] = ["M": 2, "L": 2, "Q": 4, "C": 6, "Z": 0]
        var current: Subpath?
        var closed = false
        var t = 0
        func finishCurrent() {
            if let current { result.subpaths.append(current) }
        }
        while t < tokens.count {
            guard case let .command(cmd) = tokens[t] else {
                return fail("path.implicit_command", "Every segment must start with its own command letter.")
            }
            guard let n = arity[cmd] else {
                return fail("path.command_not_allowed", "Path command \"\(cmd)\" is not allowed; only absolute M, L, Q, C and Z are.")
            }
            var nums: [Double] = []
            for k in stride(from: 1, through: n, by: 1) {
                guard t + k < tokens.count, case let .number(v) = tokens[t + k] else {
                    return fail("path.syntax", "Command \"\(cmd)\" needs \(n) numbers.")
                }
                nums.append(v)
            }
            t += n + 1
            func pt(_ k: Int) -> Point { Point(x: nums[k], y: nums[k + 1]) }

            if cmd == "M" {
                if current != nil, !closed {
                    result.issues.append(ProfileIssue(code: "path.unclosed_subpath", message: "Every subpath must be closed with Z before the next M.", where: location))
                }
                if let current, current.segments.isEmpty {
                    result.issues.append(ProfileIssue(code: "path.empty_subpath", message: "A subpath has no segments.", where: location))
                }
                finishCurrent()
                current = Subpath(start: pt(0), segments: [])
                closed = false
                result.pointCount += 1
                continue
            }
            guard current != nil else { return fail("path.must_start_with_move", "Path data must start with M.") }
            if closed { return fail("path.must_start_with_move", "A command after Z must be M.") }
            switch cmd {
            case "Z":
                if current!.segments.isEmpty {
                    result.issues.append(ProfileIssue(code: "path.empty_subpath", message: "A subpath has no segments.", where: location))
                }
                closed = true
            case "L":
                current!.segments.append(.line(to: pt(0)))
            case "Q":
                current!.segments.append(.quad(control: pt(0), to: pt(2)))
            default:
                current!.segments.append(.cubic(control1: pt(0), control2: pt(2), to: pt(4)))
            }
            result.pointCount += n / 2
        }
        finishCurrent()
        if current != nil, !closed {
            result.issues.append(ProfileIssue(code: "path.unclosed_subpath", message: "Every subpath must be closed with Z.", where: location))
        }
        return result
    }

    private static func isDigit(_ c: Unicode.Scalar) -> Bool {
        c.value >= 0x30 && c.value <= 0x39
    }

    private static func isLetter(_ c: Unicode.Scalar) -> Bool {
        (c.value >= 0x41 && c.value <= 0x5A) || (c.value >= 0x61 && c.value <= 0x7A)
    }
}
