import SwiftUI

/// What a child sees when opening a page of a pack the family does not own:
/// Rino explains, and the only action sends them to a grown-up. Nothing here
/// can start a purchase.
struct LockedPageScreen: View {
    let pageID: String
    let catalog: Catalog
    @Environment(LanguageService.self) private var lang
    @Environment(AppNavigator.self) private var navigator
    @Environment(\.dismiss) private var dismiss
    @LayoutMetrics private var metrics

    private var pack: Pack? { catalog.pack(catalog.book(containing: pageID)?.packID) }

    var body: some View {
        VStack(spacing: 0) {
            ScreenTopBar(title: catalog.pages[pageID]?.title.text(for: lang.code) ?? "", onBack: { dismiss() })
            ScrollView {
                VStack(spacing: Brand.Spacing.xl) {
                    PageThumbnail(pageID: pageID, showsColoring: false)
                        .frame(width: metrics.heroThumbnail.width, height: metrics.heroThumbnail.height)
                        .overlay {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 34, weight: .bold))
                                .foregroundStyle(Brand.grape)
                                .frame(width: 76, height: 76)
                                .background(Circle().fill(Brand.white))
                        }
                        .accessibilityHidden(true)
                    HStack(alignment: .top, spacing: Brand.Spacing.m) {
                        Image("Rino")
                            .resizable()
                            .scaledToFit()
                            .frame(width: metrics.mascot, height: metrics.mascot)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: Brand.Spacing.s) {
                            Text(String(format: lang.text("This page is in the %@ pack."), pack?.title.text(for: lang.code) ?? ""))
                                .brandFont(.headline)
                                .foregroundStyle(Brand.plum)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(lang.text("Ask a grown-up to unlock it."))
                                .brandFont(.body)
                                .foregroundStyle(Brand.plumSoft)
                        }
                    }
                    .padding(Brand.Spacing.l)
                    .background(StickerBackground(fill: Brand.lavenderMist, edge: Brand.neutralEdge, radius: Brand.Radius.card))
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("locked.message")

                    Button {
                        navigator.showShop(for: pack?.id)
                    } label: {
                        Label(lang.text("Ask a grown-up"), systemImage: "person.2.fill")
                            .brandFont(.label)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("locked.ask")
                }
                .padding(Brand.Spacing.xl)
                .frame(maxWidth: metrics.readableWidth)
                .frame(maxWidth: .infinity)
            }
        }
        .background(Brand.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }
}
