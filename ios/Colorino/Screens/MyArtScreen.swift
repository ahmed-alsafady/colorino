import SwiftUI

/// The My Art tab: every page the child has colored, newest first. Tapping
/// one goes back to coloring it; the printer badge prints or shares it
/// (behind the parental gate).
struct MyArtScreen: View {
    let catalog: Catalog
    @Environment(LanguageService.self) private var lang
    @Environment(PageLibrary.self) private var library
    @Environment(ParentGate.self) private var gate
    @Environment(Shop.self) private var shop
    @Environment(AppNavigator.self) private var navigator
    @LayoutMetrics private var metrics
    @State private var printingPage: BookScreen.PrintTarget?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Brand.Spacing.xl) {
                TabTitle(text: lang.text("My Art"))
                let pages = library.recent.filter { library.page($0, in: catalog) != nil }
                if pages.isEmpty {
                    empty
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: metrics.gridMinimum), spacing: Brand.Spacing.l)], spacing: Brand.Spacing.xl) {
                        ForEach(pages, id: \.self) { id in
                            PageCard(
                                pageID: id,
                                title: library.page(id, in: catalog)?.title.text(for: lang.code) ?? id,
                                pastel: catalog.book(containing: id)?.pastel ?? .lavender,
                                access: shop.access(of: id)
                            ) {
                                gate.request { printingPage = BookScreen.PrintTarget(id: id) }
                            }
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
        .sheet(item: $printingPage) { target in
            PrintSheetLoader(pageID: target.id)
        }
    }

    private var empty: some View {
        VStack(spacing: Brand.Spacing.l) {
            Image("Rino")
                .resizable()
                .scaledToFit()
                .frame(width: metrics.shelfThumbnail.width, height: metrics.shelfThumbnail.width)
                .accessibilityHidden(true)
            Text(lang.text("Your colored pages will show up here."))
                .brandFont(.headline)
                .foregroundStyle(Brand.plum)
                .multilineTextAlignment(.center)
            Button {
                navigator.tab = .color
            } label: {
                Label(lang.text("Start coloring"), systemImage: "paintbrush.pointed.fill")
                    .brandFont(.label)
            }
            .buttonStyle(PrimaryButtonStyle())
            .frame(maxWidth: 320)
            .accessibilityIdentifier("art.start")
        }
        .padding(Brand.Spacing.xl)
        .frame(maxWidth: .infinity)
        .background(StickerBackground(fill: Brand.lavenderMist, edge: Brand.neutralEdge, radius: Brand.Radius.card))
    }
}
