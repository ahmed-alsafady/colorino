/// Identifier rules from spec/svg-profile-v1.md §2.5.
public enum Identifier {
    /// The page background's target id (spec/svg-profile-v1.md §8.1). It is
    /// reserved: no region may use it.
    public static let background = "background"

    /// `^[a-z][a-z0-9_]{0,47}$`
    public static func isRegionID(_ text: String) -> Bool {
        matches(text, maxLength: 48)
    }

    /// `^[a-z][a-z0-9_]{0,63}$`
    public static func isIllustrationID(_ text: String) -> Bool {
        matches(text, maxLength: 64)
    }

    private static func matches(_ text: String, maxLength: Int) -> Bool {
        let scalars = Array(text.unicodeScalars)
        func lower(_ c: Unicode.Scalar) -> Bool { c.value >= 0x61 && c.value <= 0x7A }
        func digit(_ c: Unicode.Scalar) -> Bool { c.value >= 0x30 && c.value <= 0x39 }
        guard let first = scalars.first, scalars.count <= maxLength, lower(first) else { return false }
        return scalars.dropFirst().allSatisfy { lower($0) || digit($0) || $0 == "_" }
    }
}
