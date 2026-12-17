import Foundation
import Observation

/// Parent preferences that are not the language (docs/BRAND.md §9–10,
/// `preferences` tokens). Saved on the device and restored on every launch.
@MainActor
@Observable
final class SettingsStore {
    static let soundKey = "colorino.soundEffects"
    static let hapticsKey = "colorino.haptics"

    var soundEffects: Bool {
        didSet { defaults.set(soundEffects, forKey: Self.soundKey) }
    }

    var haptics: Bool {
        didSet { defaults.set(haptics, forKey: Self.hapticsKey) }
    }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // Gentle sound and haptics are on until a parent turns them off.
        soundEffects = defaults.object(forKey: Self.soundKey) as? Bool ?? true
        haptics = defaults.object(forKey: Self.hapticsKey) as? Bool ?? true
    }
}
