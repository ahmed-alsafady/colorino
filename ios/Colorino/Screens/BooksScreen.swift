import ContentCatalog
import SwiftUI

/// The Books tab: every book on shelves by section, with filters for the
/// picture style and the child's age.
struct BooksScreen: View {
    let catalog: Catalog
    @Environment(LanguageService.self) private var lang
    @LayoutMetrics private var metrics
    @State private var style: CatalogDocument.Style?
    @State private var ages: AgeBand = .all

    enum AgeBand: String, CaseIterable, Identifiable {
        case all, little, middle, big
        var id: String { rawValue }

        var range: ClosedRange<Int>? {
            switch self {
            case .all: nil
            case .little: 2 ... 4
            case .middle: 5 ... 7
            case .big: 8 ... 10
            }
        }
    }

    private func matches(_ book: Book) -> Bool {
        if let style, book.style != style { return false }
        if let range = ages.range, !book.ages.overlaps(range) { return false }
        return true
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Brand.Spacing.xl) {
                TabTitle(text: lang.text("Books"))
                filters
                let shelves = catalog.sections.compactMap { section -> (BookSection, [Book])? in
                    let books = section.books.compactMap { catalog.book($0) }.filter(matches)
                    return books.isEmpty ? nil : (section, books)
                }
                if shelves.isEmpty {
                    Text(lang.text("No books match. Try another filter."))
                        .brandFont(.body)
                        .foregroundStyle(Brand.plumSoft)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Brand.Spacing.xxl)
                        .accessibilityIdentifier("books.empty")
                }
                ForEach(shelves, id: \.0.id) { item in
                    shelf(item.0, item.1)
                }
            }
            .padding(.horizontal, metrics.screenPadding)
            .padding(.bottom, Brand.Spacing.xxl)
        }
        .background(Brand.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: Brand.Spacing.s) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Brand.Spacing.s) {
                    Chip(text: lang.text("All styles"), symbol: "square.grid.2x2.fill", selected: style == nil, id: "filter.style.all") { style = nil }
                    Chip(text: lang.text("Classic"), symbol: "scribble", selected: style == .classic, id: "filter.style.classic") { style = .classic }
                    Chip(text: lang.text("Modern"), symbol: "square.on.circle", selected: style == .modern, id: "filter.style.modern") { style = .modern }
                }
                .padding(.vertical, 4)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Brand.Spacing.s) {
                    ForEach(AgeBand.allCases) { band in
                        Chip(text: label(band), symbol: band == .all ? "person.3.fill" : "birthday.cake.fill", selected: ages == band, id: "filter.age.\(band.rawValue)") {
                            ages = band
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private func label(_ band: AgeBand) -> String {
        guard let range = band.range else { return lang.text("All ages") }
        let from = range.lowerBound.formatted(.number.locale(lang.locale))
        let to = range.upperBound.formatted(.number.locale(lang.locale))
        return String(format: lang.text("Ages %@–%@"), from, to)
    }

    private func shelf(_ section: BookSection, _ books: [Book]) -> some View {
        VStack(alignment: .leading, spacing: Brand.Spacing.m) {
            Label(section.title.text(for: lang.code), systemImage: section.symbol)
                .brandFont(.headline)
                .foregroundStyle(Brand.plum)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("section.\(section.id)")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Brand.Spacing.l) {
                    ForEach(Array(books.enumerated()), id: \.element.id) { index, book in
                        NavigationLink(value: Route.book(book.id)) {
                            BookCard(book: book)
                                .frame(width: metrics.bookCard)
                        }
                        .popIn(index)
                        .buttonStyle(PressableCardStyle())
                        .accessibilityIdentifier("shelf.\(book.id)")
                    }
                }
                .padding(.vertical, Brand.Spacing.s)
                .padding(.bottom, Brand.Depth.edgeLarge)
                .padding(.horizontal, 2)
            }
        }
    }
}

/// A filter choice: a pill with an icon; selected shows white with a grape ring.
struct Chip: View {
    let text: String
    let symbol: String
    let selected: Bool
    let id: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(text, systemImage: symbol)
                .brandFont(.label)
                .foregroundStyle(selected ? Brand.grape : Brand.plum)
                .padding(.horizontal, Brand.Spacing.l)
                .frame(minHeight: Brand.Touch.parent)
                .background(
                    Capsule().fill(selected ? Brand.white : Brand.lavenderMist)
                )
                .overlay(
                    Capsule().strokeBorder(selected ? Brand.grape : Brand.neutralEdge, lineWidth: selected ? Brand.Depth.ring : 2)
                )
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(id)
    }
}

/// The big title at the top of a tab.
struct TabTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .brandFont(.display)
            .foregroundStyle(Brand.plum)
            .accessibilityAddTraits(.isHeader)
            .padding(.top, Brand.Spacing.s)
    }
}
