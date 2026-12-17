import Foundation
import Observation
import SwiftUI

/// The app's language, chosen by parents inside the app (ADR 005).
/// Applied immediately: SwiftUI gets the locale and layout direction at the
/// root, and strings come from the chosen language's bundle, so nothing
/// needs a restart. The choice is saved and also written to AppleLanguages
/// so system-owned screens follow it from the next launch.
@MainActor
@Observable
final class LanguageService {
    enum Language: String, CaseIterable, Identifiable {
        case en, ar
        var id: String { rawValue }
        /// Each language's name in itself, as shown in the switch.
        var nativeName: String { self == .en ? "English" : "العربية" }
    }

    static let storageKey = "colorino.language"

    private(set) var language: Language
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var bundles: [Language: Bundle] = [:]

    init(defaults: UserDefaults = .standard, override: Language? = nil) {
        self.defaults = defaults
        if let override {
            language = override
        } else if let saved = defaults.string(forKey: Self.storageKey).flatMap(Language.init(rawValue:)) {
            language = saved
        } else {
            // First launch: the device language when it is English or Arabic, else English.
            let preferred = Locale.preferredLanguages.first.map { Locale(identifier: $0).language.languageCode?.identifier ?? "" } ?? ""
            language = preferred == "ar" ? .ar : .en
        }
    }

    func select(_ new: Language) {
        guard new != language else { return }
        language = new
        defaults.set(new.rawValue, forKey: Self.storageKey)
        defaults.set([new.rawValue], forKey: "AppleLanguages")
    }

    var code: String { language.rawValue }
    var locale: Locale { Locale(identifier: language == .ar ? "ar" : "en") }
    var layoutDirection: LayoutDirection { language == .ar ? .rightToLeft : .leftToRight }

    /// A UI string in the chosen language (Localizable.strings in xx.lproj).
    func text(_ key: String) -> String {
        bundle.localizedString(forKey: key, value: key, table: nil)
    }

    private var bundle: Bundle {
        if let cached = bundles[language] { return cached }
        let found = Bundle.main.path(forResource: language.rawValue, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
        bundles[language] = found
        return found
    }
}
