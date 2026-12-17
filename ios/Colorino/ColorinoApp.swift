import ArtworkStorage
import SwiftUI

/// Composition root. Milestone 01a grows this into the engine demo screen;
/// the real app structure (navigation, catalog, parent area) arrives in Phase 2.
@main
struct ColorinoApp: App {
    private let store: ArtworkStore?

    init() {
        let root = try? ArtworkStore.defaultRoot()
        #if DEBUG
        // UI tests start from an empty shelf.
        if ProcessInfo.processInfo.arguments.contains("--reset-artworks"), let root {
            try? FileManager.default.removeItem(at: root)
        }
        #endif
        store = root.map { ArtworkStore(root: $0) }
    }

    var body: some Scene {
        WindowGroup {
            ColoringScreen(store: store)
        }
    }
}
