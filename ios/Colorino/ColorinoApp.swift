import SwiftUI

/// Composition root. Milestone 01a grows this into the engine demo screen;
/// the real app structure (navigation, catalog, parent area) arrives in Phase 2.
@main
struct ColorinoApp: App {
    var body: some Scene {
        WindowGroup {
            ColoringScreen()
        }
    }
}
