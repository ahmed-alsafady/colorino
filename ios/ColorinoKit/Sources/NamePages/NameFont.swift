import Foundation

/// A font a name page can be drawn with (spec/name-pages-v1.md §5.5). The
/// font files ship in the app; their licenses are shown in its credits.
public struct NameFont: Equatable, Sendable, Identifiable {
    /// Stored in `name-page.json`; never changes once shipped.
    public let id: String
    /// The font file's name without `.ttf`, as bundled.
    public let file: String
    /// PostScript name, to show the font in the picker.
    public let postScriptName: String
    public let titleEN: String
    public let titleAR: String
    /// Scripts the font can draw.
    public let scripts: Set<NameScript>

    /// The default, used by the free pages and by records written before fonts could be chosen.
    public static let defaultID = "baloo"

    /// In picker order.
    public static let all: [NameFont] = [
        NameFont(id: "baloo", file: "BalooBhaijaan2-ExtraBold", postScriptName: "BalooBhaijaan2-ExtraBold", titleEN: "Bubbly", titleAR: "منفوخ", scripts: [.latin, .arabic]),
        NameFont(id: "lemonada", file: "Lemonada-Bold", postScriptName: "Lemonada-Bold", titleEN: "Lemonade", titleAR: "ليمونادة", scripts: [.latin, .arabic]),
        NameFont(id: "marhey", file: "Marhey-Bold", postScriptName: "Marhey-Bold", titleEN: "Playful", titleAR: "مرح", scripts: [.latin, .arabic]),
        NameFont(id: "sniglet", file: "Sniglet-ExtraBold", postScriptName: "Sniglet-ExtraBold", titleEN: "Round", titleAR: "مستدير", scripts: [.latin]),
        NameFont(id: "luckiest", file: "LuckiestGuy-Regular", postScriptName: "LuckiestGuy-Regular", titleEN: "Comic", titleAR: "كوميكس", scripts: [.latin]),
    ]

    public static func font(_ id: String) -> NameFont? { all.first { $0.id == id } }
}
