import Foundation

/// The script of a checked name.
public enum NameScript: String, Codable, Sendable {
    case latin
    case arabic
}

/// Why a name was refused (spec/name-pages-v1.md §2.2, §4). Raw values are
/// the spec's stable codes.
public enum NameError: String, Error, Sendable {
    case empty = "name.empty"
    case invalidCharacter = "name.invalid_character"
    case mixedScript = "name.mixed_script"
    case badSeparator = "name.bad_separator"
    case tooLong = "name.too_long"
    case blocked = "name.blocked"
}

/// A name ready to draw: normalized, with its script and letter count.
public struct CheckedName: Equatable, Sendable {
    public let name: String
    public let script: NameScript
    public let letters: Int
}

/// Whole words a name page refuses, in match form (spec/name-pages-v1.md §2.3).
public struct NameBlocklist: Sendable {
    public let words: Set<String>

    public init(words: Set<String>) {
        self.words = words
    }

    /// Reads content/names/blocklist.json.
    public static func decode(_ data: Data) throws -> NameBlocklist {
        struct File: Decodable { let words: [String] }
        return NameBlocklist(words: Set(try JSONDecoder().decode(File.self, from: data).words))
    }

    public static let empty = NameBlocklist(words: [])
}

/// Normalizing and checking names (spec/name-pages-v1.md §2), identical to
/// the reference in tools/content-pipeline/src/names/name-rules.ts.
public enum NameRules {
    /// Most letters per name, by how many names the page holds.
    public static func maxLetters(names: Int) -> Int { names >= 2 ? 12 : 20 }

    static let separators: Set<Unicode.Scalar> = [" ", "-", "'"]
    private static let extraArabic: Set<UInt32> = [0x0671, 0x067E, 0x0686, 0x0698, 0x06A4, 0x06A9, 0x06AF, 0x06CC]
    private static let apostrophes: Set<UInt32> = [0x2019, 0x2018, 0x02BC, 0x02B9]
    private static let dashes: Set<UInt32> = [0x2010, 0x2011, 0x2012, 0x2013, 0x2014]
    /// The characters JavaScript's `\s` matches, so both platforms collapse the same white space.
    private static let whiteSpace: Set<UInt32> = [
        0x09, 0x0A, 0x0B, 0x0C, 0x0D, 0x20, 0xA0, 0x1680, 0x2000, 0x2001, 0x2002, 0x2003, 0x2004, 0x2005,
        0x2006, 0x2007, 0x2008, 0x2009, 0x200A, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000, 0xFEFF,
    ]

    public static func isLatinLetter(_ s: Unicode.Scalar) -> Bool {
        let v = s.value
        if (0x41 ... 0x5A).contains(v) || (0x61 ... 0x7A).contains(v) { return true }
        return (0xC0 ... 0x24F).contains(v) && v != 0xD7 && v != 0xF7
    }

    public static func isArabicLetter(_ s: Unicode.Scalar) -> Bool {
        let v = s.value
        return (0x0621 ... 0x063A).contains(v) || (0x0641 ... 0x064A).contains(v) || extraArabic.contains(v)
    }

    private static func isRemovedMark(_ v: UInt32) -> Bool {
        v == 0x0640 || (0x064B ... 0x065F).contains(v) || v == 0x0670
    }

    /// §2.1 steps 1–4: NFC, look-alikes, Arabic marks, white space.
    static func clean(_ input: String) -> [Unicode.Scalar] {
        var out: [Unicode.Scalar] = []
        var pendingSpace = false
        for s in input.precomposedStringWithCanonicalMapping.unicodeScalars {
            let v = s.value
            if whiteSpace.contains(v) {
                pendingSpace = true
                continue
            }
            if isRemovedMark(v) { continue }
            let mapped: Unicode.Scalar = apostrophes.contains(v) ? "'" : dashes.contains(v) ? "-" : s
            if pendingSpace, !out.isEmpty { out.append(" ") }
            pendingSpace = false
            out.append(mapped)
        }
        return out
    }

    /// §2.1 step 5: upper-case the first letter of each word of a Latin name.
    static func capitalise(_ scalars: [Unicode.Scalar]) -> String {
        var out = ""
        var start = true
        for s in scalars {
            if start, isLatinLetter(s) {
                out += String(s).uppercased()
            } else {
                out.unicodeScalars.append(s)
            }
            start = s == " " || s == "-"
        }
        return out
    }

    /// The match form of a word or name (§2.3).
    public static func matchForm(_ text: String) -> String {
        var scalars = String.UnicodeScalarView()
        for s in text.decomposedStringWithCanonicalMapping.unicodeScalars {
            switch s.properties.generalCategory {
            case .nonspacingMark, .spacingMark, .enclosingMark: continue
            default: scalars.append(s)
            }
        }
        var out = String.UnicodeScalarView()
        for s in String(scalars).lowercased().unicodeScalars {
            switch s.value {
            case 0x0623, 0x0625, 0x0622, 0x0671: out.append("\u{0627}")
            case 0x0629: out.append("\u{0647}")
            case 0x0649: out.append("\u{064A}")
            default: out.append(s)
            }
        }
        return String(out).precomposedStringWithCanonicalMapping
    }

    /// True when the name, or any word of it, is on the blocklist (§2.3).
    public static func isBlocked(_ name: String, blocklist: NameBlocklist) -> Bool {
        let words = name.split(whereSeparator: { $0 == " " || $0 == "-" || $0 == "'" }).map(String.init)
        let whole = words.joined()
        return ([whole] + words).contains { blocklist.words.contains(matchForm($0)) }
    }

    /// Normalizes and checks one name for a page holding `names` names.
    public static func check(_ input: String, names: Int, blocklist: NameBlocklist) -> Result<CheckedName, NameError> {
        let scalars = clean(input)
        guard !scalars.isEmpty else { return .failure(.empty) }

        var latin = 0
        var arabic = 0
        for s in scalars {
            if isLatinLetter(s) {
                latin += 1
            } else if isArabicLetter(s) {
                arabic += 1
            } else if !separators.contains(s) {
                return .failure(.invalidCharacter)
            }
        }
        if latin > 0, arabic > 0 { return .failure(.mixedScript) }

        for (i, s) in scalars.enumerated() where separators.contains(s) {
            if i == 0 || i == scalars.count - 1 || separators.contains(scalars[i + 1]) { return .failure(.badSeparator) }
        }

        let letters = latin + arabic
        if letters > maxLetters(names: names) { return .failure(.tooLong) }

        let script: NameScript = arabic > 0 ? .arabic : .latin
        var name = ""
        if script == .latin {
            name = capitalise(scalars)
        } else {
            name.unicodeScalars.append(contentsOf: scalars)
        }
        if isBlocked(name, blocklist: blocklist) { return .failure(.blocked) }
        return .success(CheckedName(name: name, script: script, letters: letters))
    }

    /// The layout candidates (§4): the whole name, then one two-line split per
    /// space (dropped) or hyphen (kept on the first line), in reading order.
    public static func lineCandidates(_ name: String) -> [[String]] {
        var out: [[String]] = [[name]]
        let scalars = Array(name.unicodeScalars)
        func text(_ slice: ArraySlice<Unicode.Scalar>) -> String {
            var s = ""
            s.unicodeScalars.append(contentsOf: slice)
            return s
        }
        for (i, s) in scalars.enumerated() {
            if s == " " {
                out.append([text(scalars[..<i]), text(scalars[(i + 1)...])])
            } else if s == "-" {
                out.append([text(scalars[...i]), text(scalars[(i + 1)...])])
            }
        }
        return out
    }
}
