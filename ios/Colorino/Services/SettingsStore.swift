import ColoringCore
import Foundation
import Observation

/// Parent preferences that are not the language (docs/BRAND.md §9–10,
/// `preferences` tokens), and the child's recent colors. Saved on the device
/// and restored on every launch.
@MainActor
@Observable
final class SettingsStore {
    static let soundKey = "colorino.soundEffects"
    static let hapticsKey = "colorino.haptics"
    static let openingAnimationKey = "colorino.openingAnimation"
    static let recentColorsKey = "colorino.recentColors"
    static let colorIdeasKey = "colorino.colorIdeas"
    /// How many recent colors the palette keeps.
    static let recentColorLimit = 4

    var soundEffects: Bool {
        didSet { defaults.set(soundEffects, forKey: Self.soundKey) }
    }

    var haptics: Bool {
        didSet { defaults.set(haptics, forKey: Self.hapticsKey) }
    }

    /// The Rino splash on launch (ADR 012). Off goes straight to Home.
    var openingAnimation: Bool {
        didSet { defaults.set(openingAnimation, forKey: Self.openingAnimationKey) }
    }

    /// A colored example and page colors on pages that have color ideas
    /// (spec/svg-profile-v1.md §13.1). On until a parent turns it off.
    var colorIdeas: Bool {
        didSet { defaults.set(colorIdeas, forKey: Self.colorIdeasKey) }
    }

    /// The colors last put on a page, newest first, without repeats. Shared
    /// by every page so a mixed custom color is not lost.
    private(set) var recentColors: [RGBColor] {
        didSet { defaults.set(recentColors.map(\.hex), forKey: Self.recentColorsKey) }
    }

    /// Moves a color to the front of the recent colors.
    func rememberColor(_ color: RGBColor) {
        let updated = Self.recent(adding: color, to: recentColors)
        if updated != recentColors { recentColors = updated }
    }

    static func recent(adding color: RGBColor, to list: [RGBColor]) -> [RGBColor] {
        Array(([color] + list.filter { $0 != color }).prefix(recentColorLimit))
    }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // Gentle sound and haptics are on until a parent turns them off.
        // `bool(forKey:)` also reads "YES"/"NO" given as launch arguments
        // (`-colorino.openingAnimation NO`), which arrive as strings.
        func flag(_ key: String) -> Bool { defaults.object(forKey: key) == nil ? true : defaults.bool(forKey: key) }
        soundEffects = flag(Self.soundKey)
        haptics = flag(Self.hapticsKey)
        openingAnimation = flag(Self.openingAnimationKey)
        colorIdeas = flag(Self.colorIdeasKey)
        let saved = defaults.stringArray(forKey: Self.recentColorsKey) ?? []
        recentColors = Array(saved.compactMap(RGBColor.init(hex:)).prefix(Self.recentColorLimit))
    }
}
