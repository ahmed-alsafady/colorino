import ArtworkStorage
import BookMaker
import ContentCatalog
import DrawTrace
import NamePages
import SwiftUI

/// Composition root: builds the services once and hands them to the views.
@main
struct ColorinoApp: App {
    @State private var language: LanguageService
    @State private var settings: SettingsStore
    @State private var sound: SoundPlayer
    @State private var library: PageLibrary
    @State private var names: NamePageLibrary
    @State private var draw: DrawLibrary
    @State private var books: BookLibrary
    @State private var gate: ParentGate
    @State private var shop: Shop
    @State private var navigator: AppNavigator
    private let catalog: Catalog
    private let launch: LaunchOptions

    init() {
        FontRegistry.registerAll()
        let launch = LaunchOptions(arguments: ProcessInfo.processInfo.arguments)
        self.launch = launch
        CelebrationOverlay.holdUntilTapped = launch.celebrationHold

        let root = try? ArtworkStore.defaultRoot()
        let namesRoot = try? NamePageStore.defaultRoot()
        let drawingsRoot = try? DrawingStore.defaultRoot()
        let booksRoot = try? BookStore.defaultRoot()
        if launch.resetArtworks {
            for folder in [root, namesRoot, drawingsRoot, booksRoot].compactMap({ $0 }) {
                try? FileManager.default.removeItem(at: folder)
            }
        }
        if launch.resetArtworks {
            // A fresh start for UI tests has no recent colors either, and
            // color ideas back at their default.
            UserDefaults.standard.removeObject(forKey: SettingsStore.recentColorsKey)
            UserDefaults.standard.removeObject(forKey: SettingsStore.colorIdeasKey)
        }
        if let ideas = launch.colorIdeas {
            UserDefaults.standard.set(ideas, forKey: SettingsStore.colorIdeasKey)
        }
        let settings = SettingsStore()
        _settings = State(initialValue: settings)
        _sound = State(initialValue: SoundPlayer(settings: settings))
        _language = State(initialValue: LanguageService(override: launch.language))
        let library = PageLibrary(store: root.map { ArtworkStore(root: $0) })
        _library = State(initialValue: library)
        let names = NamePageLibrary(store: namesRoot.map { NamePageStore(root: $0) })
        _names = State(initialValue: names)
        let draw = DrawLibrary(store: drawingsRoot.map { DrawingStore(root: $0) })
        _draw = State(initialValue: draw)
        let books = BookLibrary(store: booksRoot.map { BookStore(root: $0) })
        _books = State(initialValue: books)
        // Name pages, trace pages, the child's drawings and book pages are pages too.
        let refreshExtraPages: () -> Void = { [weak names, weak draw, weak books, weak library] in
            guard let library else { return }
            library.extraPages = (names?.pages ?? [:])
                .merging(draw?.pages ?? [:]) { first, _ in first }
                .merging(books?.catalogPages ?? [:]) { first, _ in first }
        }
        names.onChange = refreshExtraPages
        draw.onPageBuilt = { [weak library] id in
            library?.pageChanged(id)
            refreshExtraPages()
        }
        books.onPageChanged = { [weak library] id in
            library?.pageChanged(id)
            refreshExtraPages()
        }
        library.extraPages = draw.pages.merging(books.catalogPages) { first, _ in first }
        _gate = State(initialValue: ParentGate(alwaysOpen: launch.skipParentalGate))
        let catalog = Catalog.loadBundled()
        self.catalog = catalog
        let shop = Shop(catalog: catalog, backend: Self.storeBackend(launch))
        // Name pages bought outside the maker are delivered before finishing (ADR 014).
        shop.deliverConsumable = { [weak names] transaction in await names?.deliver(transaction) ?? false }
        _shop = State(initialValue: shop)
        _navigator = State(initialValue: AppNavigator(tab: launch.tab ?? .color))
    }

    private static func storeBackend(_ launch: LaunchOptions) -> StoreBackend {
        #if DEBUG
        if launch.fakeStore {
            return FakeStoreBackend(owned: launch.ownedProducts)
        }
        #endif
        return StoreKitBackend()
    }

    var body: some Scene {
        WindowGroup {
            RootView(catalog: catalog, launch: launch)
                .environment(language)
                .environment(settings)
                .environment(sound)
                .environment(library)
                .environment(names)
                .environment(draw)
                .environment(books)
                .environment(gate)
                .environment(shop)
                .environment(navigator)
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
    var celebrationHold = false
    var colorIdeas: Bool?
    var skipParentalGate = false
    var openPage: String?
    var tab: AppTab?
    var fakeStore = false
    var ownedProducts: Set<String> = []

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
        // Force a splash version: --splash full | still
        splashVariant = value(after: "--splash").flatMap(SplashVariant.init(rawValue:))
        // Keep the splash up until it is tapped (UI tests).
        splashHold = arguments.contains("--splash-hold")
        // Keep the page-finished celebration up until it is tapped (UI tests).
        celebrationHold = arguments.contains("--celebration-hold")
        // Set the parent's color ideas switch: --color-ideas on | off
        colorIdeas = value(after: "--color-ideas").map { $0 == "on" }
        skipParentalGate = arguments.contains("--skip-parental-gate")
        // Open straight onto a page: --open-page dinosaur_001
        openPage = value(after: "--open-page")
        // Start on a tab: --tab books | draw | art | shop
        tab = value(after: "--tab").flatMap(AppTab.init(rawValue:))
        // Buy from an in-memory store instead of StoreKit, optionally owning
        // some products already: --fake-store --owned app.colorino.ios.pack.ocean
        fakeStore = arguments.contains("--fake-store")
        ownedProducts = Set((value(after: "--owned") ?? "").split(separator: ",").map(String.init))
        #endif
    }
}

/// The tabs (ADR 013; Draw from ADR 017).
enum AppTab: String, Hashable {
    case color, books, draw, art, shop
}

/// Which tab is showing and each tab's stack of screens.
@MainActor
@Observable
final class AppNavigator {
    var tab: AppTab
    var colorPath: [Route] = []
    var booksPath: [Route] = []
    var drawPath: [Route] = []
    var artPath: [Route] = []
    /// The pack the shop should point at after a child asked a grown-up.
    var highlightedPack: String?

    init(tab: AppTab = .color) {
        self.tab = tab
    }

    /// Opens a page on the current tab's stack.
    func open(_ route: Route) {
        switch tab {
        case .color, .shop:
            tab = .color
            colorPath.append(route)
        case .books: booksPath.append(route)
        case .draw: drawPath.append(route)
        case .art: artPath.append(route)
        }
    }

    /// Swaps the screen on top of the current tab's stack for another, so
    /// Back goes where it went before (drawing to coloring and back).
    func replaceTop(with route: Route) {
        func swap(_ path: inout [Route]) {
            if !path.isEmpty { path.removeLast() }
            path.append(route)
        }
        switch tab {
        case .color, .shop: swap(&colorPath)
        case .books: swap(&booksPath)
        case .draw: swap(&drawPath)
        case .art: swap(&artPath)
        }
    }

    func showShop(for packID: String?) {
        highlightedPack = packID
        tab = .shop
    }
}

struct RootView: View {
    let catalog: Catalog
    let launch: LaunchOptions
    @Environment(NamePageLibrary.self) private var names
    @Environment(DrawLibrary.self) private var draw
    @Environment(BookLibrary.self) private var books
    @Environment(PageLibrary.self) private var library
    @Environment(ParentGate.self) private var gate
    @Environment(Shop.self) private var shop
    @Environment(AppNavigator.self) private var navigator
    @Environment(LanguageService.self) private var lang
    @Environment(SettingsStore.self) private var settings
    @State private var showingSplash = true

    var body: some View {
        @Bindable var gate = gate
        @Bindable var navigator = navigator
        ZStack {
            TabView(selection: $navigator.tab) {
                NavigationStack(path: $navigator.colorPath) {
                    HomeScreen(catalog: catalog).routes(catalog)
                }
                .tabItem { Label(lang.text("Color"), systemImage: "paintbrush.pointed.fill") }
                .tag(AppTab.color)

                NavigationStack(path: $navigator.booksPath) {
                    BooksScreen(catalog: catalog).routes(catalog)
                }
                .tabItem { Label(lang.text("Books"), systemImage: "books.vertical.fill") }
                .tag(AppTab.books)

                NavigationStack(path: $navigator.drawPath) {
                    DrawHomeScreen().routes(catalog)
                }
                .tabItem { Label(lang.text("Draw"), systemImage: "pencil.and.scribble") }
                .tag(AppTab.draw)

                NavigationStack(path: $navigator.artPath) {
                    MyArtScreen(catalog: catalog).routes(catalog)
                }
                .tabItem { Label(lang.text("My Art"), systemImage: "photo.on.rectangle.angled") }
                .tag(AppTab.art)

                NavigationStack {
                    ShopScreen(catalog: catalog)
                }
                .tabItem { Label(lang.text("Shop"), systemImage: "bag.fill") }
                .tag(AppTab.shop)
            }
            .toolbarBackground(Brand.cream, for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)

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
        .task { await shop.start() }
        .task {
            await names.start()
            library.extraPages = names.pages.merging(draw.pages) { first, _ in first }.merging(books.catalogPages) { first, _ in first }
        }
        .onAppear {
            // Opening animation off in the parent area: no splash view at all,
            // so Home shows without waiting for the splash to hand over.
            if launch.skipSplash || (launch.splashVariant == nil && !settings.openingAnimation) { showingSplash = false }
            if let page = launch.openPage, navigator.colorPath.isEmpty {
                navigator.tab = .color
                if let book = catalog.book(containing: page) {
                    navigator.colorPath = [.book(book.id), .page(page)]
                } else {
                    navigator.colorPath = [.page(page)]
                }
            }
        }
    }
}

/// The screens every tab's stack can show.
private struct RouteDestinations: ViewModifier {
    let catalog: Catalog
    @Environment(Shop.self) private var shop

    func body(content: Content) -> some View {
        content.navigationDestination(for: Route.self) { route in
            switch route {
            case let .book(id):
                if let book = catalog.book(id) {
                    BookScreen(book: book, catalog: catalog)
                }
            case let .page(id):
                // A locked page never opens for coloring, however it was reached.
                if shop.access(of: id).opens {
                    ColoringScreen(pageID: id)
                } else {
                    LockedPageScreen(pageID: id, catalog: catalog)
                }
            case let .drawing(id):
                DrawingScreen(pageID: id)
            case let .trace(id):
                TraceScreen(pageID: id)
            case .myBooks:
                MyBooksScreen()
            case let .myBook(id):
                MyBookScreen(bookID: id)
            case let .bookPage(id):
                PageBuilderScreen(pageID: id)
            }
        }
    }
}

extension View {
    func routes(_ catalog: Catalog) -> some View {
        modifier(RouteDestinations(catalog: catalog))
    }
}
