import ContentCatalog
import SwiftUI

/// A book's pages. Tapping a page opens it for coloring; the printer badge
/// (behind the parental gate) prints it blank or as colored so far. Pages of
/// a pack that is not owned show a lock, except the free preview pages.
struct BookScreen: View {
    let book: Book
    let catalog: Catalog
    @Environment(LanguageService.self) private var lang
    @Environment(ParentGate.self) private var gate
    @Environment(Shop.self) private var shop
    @Environment(AppNavigator.self) private var navigator
    @Environment(\.dismiss) private var dismiss
    @LayoutMetrics private var metrics
    @State private var printingPage: PrintTarget?

    struct PrintTarget: Identifiable {
        let id: String
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenTopBar(title: book.title.text(for: lang.code), onBack: { dismiss() })
            ScrollView {
                VStack(spacing: Brand.Spacing.l) {
                    if let pack = catalog.pack(book.packID), !shop.owns(pack) {
                        packBanner(pack)
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: metrics.gridMinimum), spacing: Brand.Spacing.l)], spacing: Brand.Spacing.xl) {
                        ForEach(book.pages, id: \.self) { id in
                            PageCard(
                                pageID: id,
                                title: catalog.pages[id]?.title.text(for: lang.code) ?? id,
                                pastel: book.pastel,
                                access: shop.access(of: id)
                            ) {
                                gate.request { printingPage = PrintTarget(id: id) }
                            }
                        }
                    }
                }
                .padding(metrics.screenPadding)
            }
        }
        .background(book.pastel.surface.opacity(0.35).ignoresSafeArea())
        .background(Brand.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $printingPage) { target in
            PrintSheetLoader(pageID: target.id)
        }
    }

    private func packBanner(_ pack: Pack) -> some View {
        HStack(spacing: Brand.Spacing.m) {
            Image("Rino")
                .resizable()
                .scaledToFit()
                .frame(width: metrics.mascot - 8, height: metrics.mascot - 8)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(lang.text("The first page is free to try."))
                    .brandFont(.label)
                    .foregroundStyle(Brand.plum)
                Text(lang.text("Ask a grown-up to unlock the rest."))
                    .brandFont(.caption)
                    .foregroundStyle(Brand.plumSoft)
            }
            Spacer(minLength: 0)
            Button {
                navigator.showShop(for: pack.id)
            } label: {
                Image(systemName: "bag.fill")
            }
            .buttonStyle(StickerButtonStyle(pastel: pack.pastel, size: metrics.parentBadge + 4))
            .accessibilityLabel(lang.text("Ask a grown-up"))
            .accessibilityIdentifier("book.ask")
        }
        .padding(Brand.Spacing.m)
        .background(StickerBackground(fill: Brand.white, edge: Brand.neutralEdge, radius: Brand.Radius.tile))
    }
}

/// A page on a card: its thumbnail (with the child's coloring), its title,
/// and a print badge. Locked pages show a lock and no print badge.
struct PageCard: View {
    let pageID: String
    let title: String
    let pastel: Brand.Pastel
    var access: PageAccess = .free
    let onPrint: () -> Void
    @Environment(LanguageService.self) private var lang
    @LayoutMetrics private var metrics

    var body: some View {
        ZStack(alignment: .topTrailing) {
            NavigationLink(value: Route.page(pageID)) {
                VStack(spacing: Brand.Spacing.s) {
                    PageThumbnail(pageID: pageID, showsColoring: access.opens)
                        .aspectRatio(3 / 4, contentMode: .fit)
                        .overlay {
                            if !access.opens {
                                ZStack {
                                    RoundedRectangle(cornerRadius: Brand.Radius.small, style: .continuous)
                                        .fill(Brand.white.opacity(0.55))
                                    Image(systemName: "lock.fill")
                                        .font(.system(size: 30, weight: .bold))
                                        .foregroundStyle(Brand.grape)
                                        .frame(width: 64, height: 64)
                                        .background(Circle().fill(Brand.white))
                                }
                            }
                        }
                        .overlay(alignment: .bottomLeading) {
                            if access == .preview {
                                Text(lang.text("Free"))
                                    .brandFont(.caption)
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(Brand.teal))
                                    .padding(8)
                            }
                        }
                    Text(title)
                        .brandFont(.label)
                        .foregroundStyle(Brand.plum)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                }
            }
            .buttonStyle(PressableCardStyle())
            .accessibilityElement(children: .combine)
            .accessibilityValue(access.opens ? "" : lang.text("Locked"))
            .accessibilityIdentifier("page.\(pageID)")

            if access.opens {
                Button(action: onPrint) {
                    Image(systemName: "printer.fill")
                }
                .buttonStyle(StickerButtonStyle(pastel: pastel, size: metrics.parentBadge))
                .padding(6)
                .accessibilityLabel(lang.text("Print or share"))
                .accessibilityIdentifier("page.\(pageID).print")
            }
        }
    }
}
