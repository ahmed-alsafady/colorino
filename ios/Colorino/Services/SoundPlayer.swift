import AVFoundation
import Foundation
import Observation

/// Short, soft sound effects (docs/BRAND.md §9). The `.ambient` session lets
/// the silent switch mute the app and other audio keep playing. Sounds play
/// only after a tap by the child and only while sound is on.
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
    }

    @ObservationIgnored private let settings: SettingsStore
    @ObservationIgnored private var players: [Effect: AVAudioPlayer] = [:]
    @ObservationIgnored private var sessionReady = false

    init(settings: SettingsStore) {
        self.settings = settings
    }

    func play(_ effect: Effect) {
        guard settings.soundEffects else { return }
        prepareSession()
        guard let player = player(for: effect) else { return }
        player.currentTime = 0
        player.play()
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
