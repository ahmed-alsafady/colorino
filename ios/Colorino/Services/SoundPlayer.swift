import AVFoundation
import Foundation
import Observation

/// Short, soft sound effects (docs/BRAND.md §9). The `.ambient` session lets
/// the silent switch mute the app and other audio keep playing. Sounds play
/// only while sound is on: after a tap by the child, and the splash's own
/// short cues (ADR 012).
@MainActor
@Observable
final class SoundPlayer {
    enum Effect: String, CaseIterable {
        /// A region filled.
        case fill
        /// A tool, size or color chosen.
        case tick
        /// Undo or redo.
        case swoosh
        /// A page started over, a print or share ready.
        case chime
        /// Splash: Rino scribbling the colors in.
        case scribble
        /// Splash: the logo landing.
        case boing
        /// Splash: the sparkle.
        case twinkle
    }

    @ObservationIgnored private let settings: SettingsStore
    /// UI tests run without a sound on the developer's machine (`--mute`).
    @ObservationIgnored private let muted: Bool
    @ObservationIgnored private var players: [Effect: AVAudioPlayer] = [:]
    @ObservationIgnored private var sessionReady = false

    init(settings: SettingsStore, muted: Bool = false) {
        self.settings = settings
        self.muted = muted
    }

    /// Plays an effect. `volume` is relative to the effect's normal level.
    func play(_ effect: Effect, volume: Float = 1) {
        guard settings.soundEffects, !muted else { return }
        prepareSession()
        guard let player = player(for: effect) else { return }
        player.volume = 0.8 * volume
        player.currentTime = 0
        player.play()
    }

    /// Stops the given effects at once, e.g. when the splash is skipped.
    func stop(_ effects: [Effect]) {
        for effect in effects { players[effect]?.stop() }
    }

    private func prepareSession() {
        guard !sessionReady else { return }
        sessionReady = true
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
    }

    private func player(for effect: Effect) -> AVAudioPlayer? {
        if let cached = players[effect] { return cached }
        guard let url = Bundle.main.url(forResource: effect.rawValue, withExtension: "wav"),
              let player = try? AVAudioPlayer(contentsOf: url)
        else { return nil }
        player.volume = 0.8
        player.prepareToPlay()
        players[effect] = player
        return player
    }
}
