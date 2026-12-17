import CoreText
import Foundation

/// Registers the bundled brand fonts (docs/BRAND.md §6) for this process, so
/// no Info.plist list is needed. Font files: Resources/Fonts, SIL OFL 1.1.
@MainActor
enum FontRegistry {
    static let files = [
        "Nunito-Regular", "Nunito-Bold", "Nunito-ExtraBold",
        "BalooBhaijaan2-Bold", "BalooBhaijaan2-ExtraBold",
        "Tajawal-Regular", "Tajawal-Medium", "Tajawal-Bold",
    ]

    /// The OFL licence texts shown in the parent area's credits.
    static let licenceFiles = ["Nunito-OFL", "BalooBhaijaan2-OFL", "Tajawal-OFL"]

    private static var registered = false

    static func registerAll(bundle: Bundle = .main) {
        guard !registered else { return }
        registered = true
        for name in files {
            guard let url = bundle.url(forResource: name, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}
