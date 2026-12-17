import SwiftUI

/// A book's pages. Tapping a page opens it for coloring; the printer badge
/// (behind the parental gate) prints it blank or as colored so far.
struct BookScreen: View {
    let book: Book
    let catalog: Catalog
    @Environment(LanguageService.self) private var lang
    @Environment(ParentGate.self) private var gate
    @Environment(\.dismiss) private var dismiss
    @State private var printingPage: PrintTarget?

    struct PrintTarget: Identifiable {
        let id: String
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenTopBar(title: book.title.text(for: lang.code), onBack: { dismiss() })
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Brand.Spacing.l)], spacing: Brand.Spacing.xl) {
                    ForEach(book.pages, id: \.self) { id in
                        PageCard(pageID: id, title: catalog.pages[id]?.title.text(for: lang.code) ?? id, pastel: book.pastel) {
                            gate.request { printingPage = PrintTarget(id: id) }
                        }
                    }
                }
                .padding(Brand.Spacing.l)
            }
        }
        .background(book.pastel.surface.opacity(0.35).ignoresSafeArea())
        .background(Brand.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $printingPage) { target in
            PrintSheetLoader(pageID: target.id)
        }
    }
}

private struct PageCard: View {
    let pageID: String
    let title: String
    let pastel: Brand.Pastel
    let onPrint: () -> Void
    @Environment(LanguageService.self) private var lang

    var body: some View {
        ZStack(alignment: .topTrailing) {
            NavigationLink(value: Route.page(pageID)) {
                VStack(spacing: Brand.Spacing.s) {
                    PageThumbnail(pageID: pageID)
                        .aspectRatio(3 / 4, contentMode: .fit)
                    Text(title)
                        .brandFont(.label)
                        .foregroundStyle(Brand.plum)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                }
            }
            .buttonStyle(PressableCardStyle())
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("page.\(pageID)")

            Button(action: onPrint) {
                Image(systemName: "printer.fill")
            }
            .buttonStyle(StickerButtonStyle(pastel: pastel, size: Brand.Touch.parent))
            .padding(6)
            .accessibilityLabel(lang.text("Print or share"))
            .accessibilityIdentifier("page.\(pageID).print")
        }
    }
}
