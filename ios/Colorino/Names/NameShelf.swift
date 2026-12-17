import SwiftUI

/// "Color your name" on Home: the free name pages (Dima, Eyad, Layan) as
/// big thumbnails with the name under each (ADR 014).
struct NameShelf: View {
    let pageIDs: [String]
    let titles: [String: CatalogPage]
    @Environment(LanguageService.self) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: Brand.Spacing.m) {
            Label(lang.text("Color a name"), systemImage: "textformat.abc")
                .brandFont(.headline)
                .foregroundStyle(Brand.plum)
                .accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Brand.Spacing.l) {
                    ForEach(pageIDs, id: \.self) { id in
                        NavigationLink(value: Route.page(id)) {
                            VStack(spacing: Brand.Spacing.s) {
                                PageThumbnail(pageID: id)
                                    .frame(width: 120, height: 160)
                                Text(titles[id]?.title.text(for: lang.code) ?? "")
                                    .brandFont(.label)
                                    .foregroundStyle(Brand.plum)
                                    .lineLimit(1)
                                    .frame(width: 120)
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
