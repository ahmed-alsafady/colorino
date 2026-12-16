/// Identifier rules from spec/svg-profile-v1.md §2.5.
public enum Identifier {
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
        guard let first = scalars.first, scalars.count <= maxLength, ("a"..."z").contains(first) else { return false }
        return scalars.dropFirst().allSatisfy { ("a"..."z").contains($0) || ("0"..."9").contains($0) || $0 == "_" }
    }
}
