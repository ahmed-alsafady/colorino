import ColoringCore
import SwiftUI

/// Placeholder for the Milestone 01 demo screen (step 6 replaces it with the
/// coloring canvas). It links ColoringCore so the app build proves the
/// package wiring.
struct DemoView: View {
    private let session = ColoringSession()

    var body: some View {
        VStack(spacing: 16) {
            Text("Colorino")
                .font(.largeTitle.bold())
            Text("Coloring engine: undo history holds \(ColoringSession.historyLimit) steps")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Text(session.canUndo ? "" : "Ready")
                .font(.headline)
        }
        .padding()
    }
}

#Preview {
    DemoView()
}
