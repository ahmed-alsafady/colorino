import ArtworkStorage
import SwiftUI

/// Composition root. Milestone 01a grows this into the engine demo screen;
/// the real app structure (navigation, catalog, parent area) arrives in Phase 2.
@main
struct ColorinoApp: App {
    private let store: ArtworkStore?
    @State private var language: LanguageService

    init() {
        let root = try? ArtworkStore.defaultRoot()
        #if DEBUG
        // UI tests start from an empty shelf.
        if ProcessInfo.processInfo.arguments.contains("--reset-artworks"), let root {
            try? FileManager.default.removeItem(at: root)
        }
        #endif
        store = root.map { ArtworkStore(root: $0) }

        var override: LanguageService.Language?
        #if DEBUG
        // UI tests pick a language: --language ar
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "--language"), i + 1 < args.count {
            override = LanguageService.Language(rawValue: args[i + 1])
        }
        #endif
        _language = State(initialValue: LanguageService(override: override))
    }

    var body: some Scene {
        WindowGroup {
            ColoringScreen(store: store)
                .environment(language)
                .environment(\.locale, language.locale)
                .environment(\.layoutDirection, language.layoutDirection)
        }
    }
}
