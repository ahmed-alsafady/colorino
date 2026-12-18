import SwiftUI

/// "Color a name" on Home: a card for grown-ups to make a page with the
/// child's own name, then the pages made so far and the free names (Dima,
/// Eyad, Layan) with the name under each (ADR 014).
struct NameShelf: View {
    let pageIDs: [String]
    let titles: [String: CatalogPage]
    let onMake: () -> Void
    @Environment(LanguageService.self) private var lang
    @LayoutMetrics private var metrics

    var body: some View {
        VStack(alignment: .leading, spacing: Brand.Spacing.m) {
            Label(lang.text("Color a name"), systemImage: "textformat.abc")
                .brandFont(.headline)
                .foregroundStyle(Brand.plum)
                .accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Brand.Spacing.l) {
                    Button(action: onMake) {
                        VStack(spacing: Brand.Spacing.s) {
                            VStack(spacing: Brand.Spacing.s) {
                                Image(systemName: "plus.circle.fill")
                                    .font(.system(size: 40))
                                    .foregroundStyle(Brand.grape)
                                Text(lang.text("Your name"))
                                    .brandFont(.label)
                                    .foregroundStyle(Brand.plum)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(width: metrics.shelfThumbnail.width, height: metrics.shelfThumbnail.height)
                            .background(StickerBackground(fill: Brand.lavenderMist, edge: Brand.neutralEdge, radius: Brand.Radius.small))
                            Label(lang.text("Grown-ups"), systemImage: "lock.fill")
                                .brandFont(.caption)
                                .foregroundStyle(Brand.plumSoft)
                                .frame(width: metrics.shelfThumbnail.width)
                        }
                    }
                    .buttonStyle(PressableCardStyle())
                    .accessibilityIdentifier("names.make")
                    ForEach(pageIDs, id: \.self) { id in
                        NavigationLink(value: Route.page(id)) {
                            VStack(spacing: Brand.Spacing.s) {
                                PageThumbnail(pageID: id)
                                    .frame(width: metrics.shelfThumbnail.width, height: metrics.shelfThumbnail.height)
                                Text(titles[id]?.title.text(for: lang.code) ?? "")
                                    .brandFont(.label)
                                    .foregroundStyle(Brand.plum)
                                    .lineLimit(1)
                                    .frame(width: metrics.shelfThumbnail.width)
                            }
                        }
                        .buttonStyle(PressableCardStyle())
                        .accessibilityIdentifier("name.\(id)")
                    }
                }
                .padding(.vertical, Brand.Spacing.s)
                .padding(.horizontal, 2)
            }
        }
    }
}
