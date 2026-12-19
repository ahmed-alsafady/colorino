import ContentCatalog
import SwiftUI

/// Where every child screen lives.
enum Route: Hashable {
    case book(String)
    case page(String)
    /// A drawing of the child's own on the blank page (ADR 017).
    case drawing(String)
    /// A trace-the-dots page, before it is colored (ADR 017).
    case trace(String)
    /// Build My Book: the child's books (ADR 018).
    case myBooks
    /// One of the child's books.
    case myBook(String)
    /// Placing pictures on a book page, before it is colored.
    case bookPage(String)
}

/// The Color tab: the logo, a hello from Rino with a surprise page, pages
/// the child was coloring, new pages, and the books. The grown-ups button
/// opens the parent area through the gate.
struct HomeScreen: View {
    let catalog: Catalog
    @Environment(LanguageService.self) private var lang
    @Environment(PageLibrary.self) private var library
    @Environment(ParentGate.self) private var gate
    @Environment(Shop.self) private var shop
    @Environment(AppNavigator.self) private var navigator
    @Environment(NamePageLibrary.self) private var names
    @LayoutMetrics private var metrics
    @State private var showingSettings = false
    @State private var showingMaker = false
    @State private var madePage: String?

    /// Pages from the modern-style books that the child can open now.
    private var newPages: [String] {
        catalog.books.filter { $0.style == .modern }.flatMap(\.pages).filter { shop.access(of: $0).opens }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Brand.Spacing.xl) {
                header
                greeting
                NameShelf(pageIDs: names.customPages + names.readyFreePages(language: lang.code), titles: names.pages) {
                    gate.request { showingMaker = true }
                }
                if !library.recent.isEmpty { recent }
                if !newPages.isEmpty { newShelf }
                VStack(alignment: .leading, spacing: Brand.Spacing.m) {
                    Text(lang.text("Coloring books"))
                        .brandFont(.headline)
                        .foregroundStyle(Brand.plum)
                        .accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: metrics.bookCard), spacing: Brand.Spacing.l)], spacing: Brand.Spacing.xl) {
                        ForEach(Array(catalog.books.enumerated()), id: \.element.id) { index, book in
                            NavigationLink(value: Route.book(book.id)) {
                                BookCard(book: book)
                            }
                            .popIn(index)
                            .buttonStyle(PressableCardStyle())
                            .accessibilityIdentifier("book.\(book.id)")
                        }
                    }
                }
            }
            .padding(.horizontal, metrics.screenPadding)
            .padding(.bottom, Brand.Spacing.xxl)
        }
        .background(Brand.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task { await library.refreshRecent(in: catalog) }
        .sheet(isPresented: $showingSettings) { SettingsScreen() }
        .sheet(isPresented: $showingMaker, onDismiss: {
            // Open a page just bought once the sheet has gone.
            if let page = madePage {
                madePage = nil
                navigator.colorPath.append(.page(page))
            }
        }) {
            NameMakerScreen { pageID in madePage = pageID }
        }
    }

    private var header: some View {
        HStack {
            Image(lang.language == .ar ? "LockupAR" : "LockupEN")
                .resizable()
                .scaledToFit()
                .frame(height: 44)
                .accessibilityLabel(lang.language == .ar ? "كولورينو" : "Colorino")
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button {
                gate.request { showingSettings = true }
            } label: {
                Image(systemName: "gearshape.fill")
            }
            .buttonStyle(StickerButtonStyle(pastel: .lavender, size: Brand.Touch.parent + 4))
            .accessibilityLabel(lang.text("For grown-ups"))
            .accessibilityIdentifier("home.settings")
        }
        .padding(.top, Brand.Spacing.s)
    }

    private var greeting: some View {
        HStack(spacing: Brand.Spacing.m) {
            IdleRino(size: metrics.mascot + 12)
            VStack(alignment: .leading, spacing: Brand.Spacing.m) {
                Text(lang.text("What shall we color today?"))
                    .brandFont(.title)
                    .foregroundStyle(Brand.plum)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    surprise()
                } label: {
                    Label(lang.text("Surprise me!"), systemImage: "wand.and.stars")
                        .brandFont(.label)
                        .padding(.horizontal, Brand.Spacing.l)
                        .frame(minHeight: Brand.Touch.childTool)
                        .foregroundStyle(Brand.plum)
                        .background(StickerBackground(fill: Brand.Pastel.butter.surface, edge: Brand.Pastel.butter.edge, radius: 22))
                        .padding(.bottom, Brand.Depth.edge)
                }
                .buttonStyle(PressableCardStyle())
                .accessibilityIdentifier("home.surprise")
            }
        }
        .padding(Brand.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(StickerBackground(fill: Brand.lavenderMist, edge: Brand.neutralEdge, radius: Brand.Radius.card))
    }

    private func surprise() {
        let open = catalog.books.flatMap(\.pages).filter { shop.access(of: $0).opens }
        guard let page = open.randomElement() else { return }
        navigator.colorPath.append(.page(page))
    }

    private var newShelf: some View {
        VStack(alignment: .leading, spacing: Brand.Spacing.m) {
            HStack(spacing: Brand.Spacing.s) {
                Text(lang.text("New pages"))
                    .brandFont(.headline)
                    .foregroundStyle(Brand.plum)
                    .accessibilityAddTraits(.isHeader)
                StyleTag(style: .modern)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Brand.Spacing.l) {
                    ForEach(newPages, id: \.self) { id in
                        NavigationLink(value: Route.page(id)) {
                            VStack(spacing: Brand.Spacing.s) {
                                PageThumbnail(pageID: id)
                                    .frame(width: metrics.shelfThumbnail.width, height: metrics.shelfThumbnail.height)
                                Text(catalog.pages[id]?.title.text(for: lang.code) ?? "")
                                    .brandFont(.label)
                                    .foregroundStyle(Brand.plum)
                                    .lineLimit(1)
                                    .frame(width: metrics.shelfThumbnail.width)
                            }
                        }
                        .buttonStyle(PressableCardStyle())
                        .accessibilityIdentifier("new.\(id)")
                    }
                }
                .padding(.vertical, Brand.Spacing.s)
                .padding(.horizontal, 2)
            }
        }
    }

    private var recent: some View {
        VStack(alignment: .leading, spacing: Brand.Spacing.m) {
            Text(lang.text("Keep coloring"))
                .brandFont(.headline)
                .foregroundStyle(Brand.plum)
                .accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Brand.Spacing.l) {
                    ForEach(library.recent.prefix(8), id: \.self) { id in
                        if let page = library.page(id, in: catalog) {
                            NavigationLink(value: Route.page(id)) {
                                VStack(spacing: Brand.Spacing.s) {
                                    PageThumbnail(pageID: id)
                                        .frame(width: metrics.shelfThumbnail.width, height: metrics.shelfThumbnail.height)
                                    Text(page.title.text(for: lang.code))
                                        .brandFont(.label)
                                        .foregroundStyle(Brand.plum)
                                        .lineLimit(1)
                                        .frame(width: metrics.shelfThumbnail.width)
                                }
                            }
                            .buttonStyle(PressableCardStyle())
                            .accessibilityIdentifier("recent.\(id)")
                        }
                    }
                }
                .padding(.vertical, Brand.Spacing.s)
                .padding(.horizontal, 2)
            }
        }
    }
}

/// A book on Home: its pastel cover with three fanned pages, the title and
/// how many pages it has.
struct BookCard: View {
    let book: Book
    @Environment(LanguageService.self) private var lang
    @LayoutMetrics private var metrics
    @Environment(Shop.self) private var shop

    var body: some View {
        VStack(alignment: .leading, spacing: Brand.Spacing.m) {
            ZStack {
                ForEach(Array(book.pages.prefix(3).enumerated()), id: \.offset) { index, id in
                    let angle = Double(index - 1) * 8
                    let k = metrics.bookCoverScale
                    PageThumbnail(pageID: id, showsColoring: false)
                        .frame(width: 104 * k, height: 138 * k)
                        .rotationEffect(.degrees(angle))
                        .offset(x: CGFloat(index - 1) * 70 * k, y: abs(CGFloat(index - 1)) * 8 * k)
                        .zIndex(index == 1 ? 1 : 0)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 170 * metrics.bookCoverScale)
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)

            HStack(spacing: Brand.Spacing.s) {
                StyleTag(style: book.style)
                if book.packID != nil {
                    PackTag(unlocked: shop.isUnlocked(book))
                }
                Spacer()
            }

            HStack(alignment: .firstTextBaseline) {
                Text(book.title.text(for: lang.code))
                    .brandFont(.title)
                    .foregroundStyle(Brand.plum)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Spacer()
                Label {
                    Text(String(format: lang.text("%@ pages"), book.pages.count.formatted(.number.locale(lang.locale))))
                } icon: {
                    Image(systemName: "book.pages.fill")
                }
                .brandFont(.label)
                .foregroundStyle(Brand.plum.opacity(0.8))
            }
        }
        .padding(Brand.Spacing.l)
        .background(StickerBackground(fill: book.pastel.surface, edge: book.pastel.edge, radius: Brand.Radius.card, depth: Brand.Depth.edgeLarge))
        .accessibilityElement(children: .combine)
    }
}

/// "Classic" or "Modern": the picture style of a book.
struct StyleTag: View {
    let style: CatalogDocument.Style
    @Environment(LanguageService.self) private var lang

    var body: some View {
        Label(lang.text(style == .modern ? "Modern" : "Classic"), systemImage: style == .modern ? "square.on.circle" : "scribble")
            .brandFont(.caption)
            .foregroundStyle(Brand.plum)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Capsule().fill(Brand.white.opacity(0.85)))
    }
}

/// Marks a book that belongs to a pack: a lock until it is bought.
struct PackTag: View {
    let unlocked: Bool
    @Environment(LanguageService.self) private var lang

    var body: some View {
        Label(lang.text(unlocked ? "Unlocked" : "Pack"), systemImage: unlocked ? "checkmark.seal.fill" : "lock.fill")
            .brandFont(.caption)
            .foregroundStyle(unlocked ? Brand.teal : Brand.grape)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Capsule().fill(Brand.white.opacity(0.85)))
    }
}

/// Cards press down onto their sticker edge, like the buttons.
struct PressableCardStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(y: configuration.isPressed ? Brand.Depth.pressOffset : 0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// A page with its saved coloring (or blank), on a white sticker card.
struct PageThumbnail: View {
    let pageID: String
    var showsColoring = true
    @Environment(PageLibrary.self) private var library
    @Environment(\.displayScale) private var displayScale
    @State private var image: CGImage?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if let image {
                    Image(decorative: image, scale: displayScale)
                        .resizable()
                        .scaledToFit()
                        .padding(6)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .background(StickerBackground(fill: .white, edge: Brand.neutralEdge, radius: Brand.Radius.small))
            .task(id: TaskKey(revision: showsColoring ? library.revision(of: pageID) : 0, size: geo.size)) {
                let inner = CGSize(width: max(1, geo.size.width - 12), height: max(1, geo.size.height - 12))
                image = await library.thumbnail(for: pageID, size: inner, scale: displayScale, coloring: showsColoring)
            }
        }
    }

    private struct TaskKey: Equatable {
        let revision: Int
        let size: CGSize
    }
}
