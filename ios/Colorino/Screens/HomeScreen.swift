import SwiftUI

/// Where every child screen lives.
enum Route: Hashable {
    case book(String)
    case page(String)
}

/// Home: the logo, a hello from Rino, pages the child was coloring, and the
/// books. The grown-ups button opens the parent area through the gate.
struct HomeScreen: View {
    let catalog: Catalog
    @Environment(LanguageService.self) private var lang
    @Environment(PageLibrary.self) private var library
    @Environment(ParentGate.self) private var gate
    @State private var showingSettings = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Brand.Spacing.xl) {
                header
                greeting
                if !library.recent.isEmpty { recent }
                VStack(alignment: .leading, spacing: Brand.Spacing.m) {
                    Text(lang.text("Coloring books"))
                        .brandFont(.headline)
                        .foregroundStyle(Brand.plum)
                        .accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: Brand.Spacing.l)], spacing: Brand.Spacing.xl) {
                        ForEach(catalog.books) { book in
                            NavigationLink(value: Route.book(book.id)) {
                                BookCard(book: book)
                            }
                            .buttonStyle(PressableCardStyle())
                            .accessibilityIdentifier("book.\(book.id)")
                        }
                    }
                }
            }
            .padding(.horizontal, Brand.Spacing.l)
            .padding(.bottom, Brand.Spacing.xxl)
        }
        .background(Brand.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task { await library.refreshRecent(in: catalog) }
        .sheet(isPresented: $showingSettings) { SettingsScreen() }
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
            Image("Rino")
                .resizable()
                .scaledToFit()
                .frame(width: 76, height: 76)
                .accessibilityHidden(true)
            Text(lang.text("What shall we color today?"))
                .brandFont(.title)
                .foregroundStyle(Brand.plum)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Brand.Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(StickerBackground(fill: Brand.lavenderMist, edge: Brand.neutralEdge, radius: Brand.Radius.card))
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
                        if let page = catalog.pages[id] {
                            NavigationLink(value: Route.page(id)) {
                                VStack(spacing: Brand.Spacing.s) {
                                    PageThumbnail(pageID: id)
                                        .frame(width: 120, height: 160)
                                    Text(page.title.text(for: lang.code))
                                        .brandFont(.label)
                                        .foregroundStyle(Brand.plum)
                                        .lineLimit(1)
                                        .frame(width: 120)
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

    var body: some View {
        VStack(alignment: .leading, spacing: Brand.Spacing.m) {
            ZStack {
                ForEach(Array(book.pages.prefix(3).enumerated()), id: \.offset) { index, id in
                    let angle = Double(index - 1) * 8
                    PageThumbnail(pageID: id, showsColoring: false)
                        .frame(width: 104, height: 138)
                        .rotationEffect(.degrees(angle))
                        .offset(x: CGFloat(index - 1) * 70, y: abs(CGFloat(index - 1)) * 8)
                        .zIndex(index == 1 ? 1 : 0)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 170)
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)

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
