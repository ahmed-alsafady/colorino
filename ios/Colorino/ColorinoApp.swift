import ArtworkStorage
import SwiftUI

/// Composition root: builds the services once and hands them to the views.
@main
struct ColorinoApp: App {
    @State private var language: LanguageService
    @State private var settings: SettingsStore
    @State private var sound: SoundPlayer
    @State private var library: PageLibrary
    @State private var gate: ParentGate
    private let catalog: Catalog
    private let launch: LaunchOptions

    init() {
        FontRegistry.registerAll()
        let launch = LaunchOptions(arguments: ProcessInfo.processInfo.arguments)
        self.launch = launch

        let root = try? ArtworkStore.defaultRoot()
        if launch.resetArtworks, let root {
            try? FileManager.default.removeItem(at: root)
        }
        let settings = SettingsStore()
        _settings = State(initialValue: settings)
        _sound = State(initialValue: SoundPlayer(settings: settings))
        _language = State(initialValue: LanguageService(override: launch.language))
        _library = State(initialValue: PageLibrary(store: root.map { ArtworkStore(root: $0) }))
        _gate = State(initialValue: ParentGate(alwaysOpen: launch.skipParentalGate))
        catalog = Catalog.loadBundled()
    }

    var body: some Scene {
        WindowGroup {
            RootView(catalog: catalog, launch: launch)
                .environment(language)
                .environment(settings)
                .environment(sound)
                .environment(library)
                .environment(gate)
                .environment(\.locale, language.locale)
                .environment(\.layoutDirection, language.layoutDirection)
                .preferredColorScheme(.light)
                .tint(Brand.grape)
        }
    }
}

/// Launch arguments. Only DEBUG builds read them (UI tests).
struct LaunchOptions {
    var resetArtworks = false
    var language: LanguageService.Language?
    var skipSplash = false
    var splashVariant: SplashVariant?
    var splashHold = false
    var skipParentalGate = false
    var openPage: String?

    init(arguments: [String]) {
        #if DEBUG
        func value(after flag: String) -> String? {
            guard let i = arguments.firstIndex(of: flag), i + 1 < arguments.count else { return nil }
            return arguments[i + 1]
        }
        // Start with no saved artwork.
        resetArtworks = arguments.contains("--reset-artworks")
        // Force a language: --language ar
        language = value(after: "--language").flatMap(LanguageService.Language.init(rawValue:))
        skipSplash = arguments.contains("--no-splash")
        // Force a splash version: --splash full | short | still
        splashVariant = value(after: "--splash").flatMap(SplashVariant.init(rawValue:))
        // Keep the splash up until it is tapped (UI tests).
        splashHold = arguments.contains("--splash-hold")
        skipParentalGate = arguments.contains("--skip-parental-gate")
        // Open straight onto a page: --open-page dinosaur_001
        openPage = value(after: "--open-page")
        #endif
    }
}

struct RootView: View {
    let catalog: Catalog
    let launch: LaunchOptions
    @Environment(ParentGate.self) private var gate
    @State private var path: [Route] = []
    @State private var showingSplash = true

    var body: some View {
        @Bindable var gate = gate
        ZStack {
            NavigationStack(path: $path) {
                HomeScreen(catalog: catalog)
                    .navigationDestination(for: Route.self) { route in
                        switch route {
                        case let .book(id):
                            if let book = catalog.book(id) {
                                BookScreen(book: book, catalog: catalog)
                            }
                        case let .page(id):
                            ColoringScreen(pageID: id)
                        }
                    }
            }
            if showingSplash {
                SplashView(forced: launch.splashVariant, hold: launch.splashHold) {
                    withAnimation(.easeInOut(duration: 0.3)) { showingSplash = false }
                }
                .transition(.opacity)
                .zIndex(1)
            }
        }
        .sheet(isPresented: $gate.isPresented, onDismiss: { gate.sheetDismissed() }) {
            ParentGateView(gate: gate)
        }
        .onAppear {
            if launch.skipSplash { showingSplash = false }
            if let page = launch.openPage, path.isEmpty {
                if let book = catalog.book(containing: page) { path = [.book(book.id), .page(page)] } else { path = [.page(page)] }
            }
        }
    }
}
