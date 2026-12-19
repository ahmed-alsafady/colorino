import BookMaker
import SwiftUI

/// Build My Book (ADR 018): the child's books, and a new one.
struct MyBooksScreen: View {
    @Environment(BookLibrary.self) private var books
    @Environment(PageLibrary.self) private var library
    @Environment(AppNavigator.self) private var navigator
    @Environment(LanguageService.self) private var lang
    @Environment(SoundPlayer.self) private var sound
    @Environment(ParentGate.self) private var gate
    @Environment(\.dismiss) private var dismiss
    @LayoutMetrics private var metrics
    /// A grown-up opened the gate to remove books.
    @State private var removing = false
    @State private var confirming: String?

    var body: some View {
        VStack(spacing: 0) {
            ScreenTopBar(title: lang.text("Build My Book"), onBack: { dismiss() }) {
                EmptyView()
            }
            ScrollView {
                VStack(alignment: .leading, spacing: Brand.Spacing.l) {
                    Text(lang.text("Make a book, fill it with pictures, color them."))
                        .brandFont(.body)
                        .foregroundStyle(Brand.plumSoft)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: metrics.layout == .regular ? 200 : 150), spacing: Brand.Spacing.l)], spacing: Brand.Spacing.l) {
                        newBookButton
                        ForEach(Array(books.books.enumerated()), id: \.element.bookID) { index, book in
                            bookButton(book, index: index)
                        }
                    }
                    removeControl
                }
                .padding(.horizontal, metrics.screenPadding)
                .padding(.top, Brand.Spacing.m)
                .padding(.bottom, Brand.Spacing.xxl)
            }
        }
        .background(Brand.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { books.reload() }
        .onDisappear { removing = false }
        // An alert, not a dialog: on iPad a dialog becomes a popover (ADR 015).
        .alert(lang.text("Remove this book?"), isPresented: Binding(get: { confirming != nil }, set: { if !$0 { confirming = nil } })) {
            Button(lang.text("Remove"), role: .destructive) {
                guard let id = confirming else { return }
                confirming = nil
                Task {
                    await books.deleteBook(id, artworks: library.store)
                    if books.books.isEmpty { removing = false }
                }
            }
            Button(lang.text("Keep it"), role: .cancel) { confirming = nil }
        } message: {
            Text(lang.text("The book, its pages and their coloring will be gone for good."))
        }
    }

    private var newBookButton: some View {
        Button {
            guard let made = books.newBook() else { return }
            sound.play(.tick)
            navigator.open(.myBook(made.book))
            navigator.open(.bookPage(made.page))
        } label: {
            VStack(spacing: Brand.Spacing.m) {
                Image(systemName: "plus")
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: 64, height: 64)
                    .background(Circle().fill(Brand.grape))
                Text(lang.text("New book"))
                    .brandFont(.headline)
                    .foregroundStyle(Brand.grapeEdge)
            }
            .frame(maxWidth: .infinity, minHeight: 230)
            .background(
                RoundedRectangle(cornerRadius: Brand.Radius.tile, style: .continuous)
                    .fill(Brand.lavenderMist)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Brand.Radius.tile, style: .continuous)
                    .strokeBorder(Brand.Pastel.lavender.surface, style: StrokeStyle(lineWidth: 3, dash: [9, 6]))
            )
        }
        .buttonStyle(PressableCardStyle())
        .disabled(removing)
        .accessibilityIdentifier("books.new")
    }

    private func bookButton(_ book: BookRecord, index: Int) -> some View {
        let title = books.title(of: book, language: lang.code)
        let count = books.pages(of: book).count
        return Button {
            if removing {
                confirming = book.bookID
            } else {
                navigator.open(.myBook(book.bookID))
            }
        } label: {
            VStack(alignment: .leading, spacing: Brand.Spacing.xs) {
                BookCoverView(book: book, title: title, firstPage: books.pages(of: book).first, library: books.pieces)
                    .overlay(alignment: .topTrailing) {
                        if removing {
                            Image(systemName: "trash.fill")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                                .background(Circle().fill(Brand.berry))
                                .overlay(Circle().strokeBorder(.white, lineWidth: 3))
                                .offset(x: 8, y: -8)
                                .accessibilityHidden(true)
                        }
                    }
                Text(pagesText(count))
                    .brandFont(.label)
                    .foregroundStyle(Brand.plumSoft)
            }
        }
        .buttonStyle(PressableCardStyle())
        .popIn(index + 1)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(removing ? lang.text("Remove this book?") + " " + title : title)
        .accessibilityIdentifier("books.book.\(index)")
    }

    private func pagesText(_ count: Int) -> String {
        let n = BookLibrary.number(count, language: lang.code)
        return count == 1 ? lang.text("1 page").replacingOccurrences(of: "1", with: n) : String(format: lang.text("%@ pages"), n)
    }

    /// Removing books is for grown-ups: behind the gate, big and labelled.
    @ViewBuilder
    private var removeControl: some View {
        if !books.books.isEmpty {
            HStack {
                Spacer()
                if removing {
                    Button(lang.text("Done")) { removing = false }
                        .brandFont(.headline)
                        .buttonStyle(PrimaryButtonStyle())
                        .frame(maxWidth: 240)
                        .accessibilityIdentifier("books.doneRemoving")
                } else {
                    Button {
                        gate.request { removing = true }
                    } label: {
                        Label(lang.text("Remove a book (grown-ups)"), systemImage: "trash")
                            .brandFont(.label)
                    }
                    .buttonStyle(PrimaryButtonStyle(fill: .white, edge: Brand.berry.opacity(0.35), foreground: Brand.berry))
                    .frame(maxWidth: 320)
                    .accessibilityIdentifier("books.remove")
                }
                Spacer()
            }
            .padding(.top, Brand.Spacing.m)
        }
    }
}
