import BookMaker
import SwiftUI

/// One of the child's books (ADR 018): its cover, its pages, a new page,
/// and printing the whole book.
struct MyBookScreen: View {
    let bookID: String
    @Environment(BookLibrary.self) private var books
    @Environment(PageLibrary.self) private var library
    @Environment(AppNavigator.self) private var navigator
    @Environment(LanguageService.self) private var lang
    @Environment(SoundPlayer.self) private var sound
    @Environment(ParentGate.self) private var gate
    @Environment(\.dismiss) private var dismiss
    @LayoutMetrics private var metrics
    @State private var removing = false
    @State private var confirming: String?
    @State private var renaming = false
    @State private var newTitle = ""
    @State private var printing = false

    var body: some View {
        Group {
            if let book = books.book(bookID) {
                content(book)
            } else {
                Color.clear.onAppear { dismiss() }
            }
        }
        .background(Brand.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onDisappear { removing = false }
        .alert(lang.text("Remove this page?"), isPresented: Binding(get: { confirming != nil }, set: { if !$0 { confirming = nil } })) {
            Button(lang.text("Remove"), role: .destructive) {
                guard let id = confirming else { return }
                confirming = nil
                Task {
                    await books.deletePage(id, artworks: library.store)
                    library.forget(id)
                }
            }
            Button(lang.text("Keep it"), role: .cancel) { confirming = nil }
        } message: {
            Text(lang.text("The page and its coloring will be gone for good."))
        }
        .alert(lang.text("Name the book"), isPresented: $renaming) {
            TextField(lang.text("My book"), text: $newTitle)
                .accessibilityIdentifier("book.titleField")
            Button(lang.text("Save")) { books.rename(bookID, to: newTitle) }
            Button(lang.text("Cancel"), role: .cancel) {}
        }
        .sheet(isPresented: $printing) {
            if let book = books.book(bookID) {
                BookPrintSheet(book: book, title: books.title(of: book, language: lang.code))
            }
        }
    }

    private func content(_ book: BookRecord) -> some View {
        let title = books.title(of: book, language: lang.code)
        let pages = books.pages(of: book)
        return VStack(spacing: 0) {
            ScreenTopBar(title: title, onBack: { dismiss() }) { EmptyView() }
            ScrollView {
                VStack(alignment: .leading, spacing: Brand.Spacing.l) {
                    HStack(alignment: .top, spacing: Brand.Spacing.l) {
                        BookCoverView(book: book, title: title, firstPage: pages.first, library: books.pieces)
                            .frame(width: metrics.layout == .regular ? 220 : 150)
                            .accessibilityHidden(true)
                        VStack(spacing: Brand.Spacing.m) {
                            Button {
                                gate.request { printing = true }
                            } label: {
                                Label(lang.text("Print my book"), systemImage: "printer.fill")
                                    .brandFont(.label)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                            .buttonStyle(PrimaryButtonStyle())
                            .disabled(!pages.contains { $0.pageVersion > 0 })
                            .accessibilityHint(lang.text("For grown-ups"))
                            .accessibilityIdentifier("book.print")
                            Button {
                                newTitle = book.title ?? ""
                                renaming = true
                            } label: {
                                Label(lang.text("Name the book"), systemImage: "pencil")
                                    .brandFont(.label)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                            .buttonStyle(PrimaryButtonStyle(fill: .white, edge: Brand.neutralEdge, foreground: Brand.grape))
                            .accessibilityIdentifier("book.rename")
                            colorPicker(book)
                        }
                    }
                    Text(lang.text("Pages"))
                        .brandFont(.title)
                        .foregroundStyle(Brand.plum)
                        .accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: metrics.layout == .regular ? 160 : 100), spacing: Brand.Spacing.m)], spacing: Brand.Spacing.m) {
                        ForEach(Array(pages.enumerated()), id: \.element.pageID) { index, page in
                            pageButton(page, index: index)
                        }
                        if book.pages.count < BookRecord.maxPages, !removing {
                            addPageButton
                        }
                    }
                    removeControl(hasPages: !pages.isEmpty)
                }
                .padding(.horizontal, metrics.screenPadding)
                .padding(.top, Brand.Spacing.m)
                .padding(.bottom, Brand.Spacing.xxl)
            }
        }
    }

    private func colorPicker(_ book: BookRecord) -> some View {
        HStack(spacing: Brand.Spacing.s) {
            ForEach(BookRecord.colors, id: \.self) { color in
                let pastel = Brand.Pastel(rawValue: color) ?? .peach
                Button {
                    books.setColor(bookID, to: color)
                    sound.play(.tick)
                } label: {
                    Circle()
                        .fill(pastel.surface)
                        .frame(width: 32, height: 32)
                        .overlay(Circle().strokeBorder(book.color == color ? Brand.grape : pastel.edge, lineWidth: book.color == color ? 4 : 2))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(lang.text("Cover color"))
                .accessibilityAddTraits(book.color == color ? .isSelected : [])
            }
        }
    }

    private func pageButton(_ page: BookPageRecord, index: Int) -> some View {
        Button {
            if removing {
                confirming = page.pageID
            } else if page.pageVersion > 0 {
                navigator.open(.page(page.pageID))
            } else {
                navigator.open(.bookPage(page.pageID))
            }
        } label: {
            VStack(spacing: Brand.Spacing.xs) {
                BookPageThumbnail(page: page, library: books.pieces)
                    .aspectRatio(3 / 4, contentMode: .fit)
                    .overlay(alignment: .topTrailing) {
                        if removing {
                            Image(systemName: "trash.fill")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 40, height: 40)
                                .background(Circle().fill(Brand.berry))
                                .overlay(Circle().strokeBorder(.white, lineWidth: 3))
                                .offset(x: 8, y: -8)
                                .accessibilityHidden(true)
                        }
                    }
                Text(lang.text("Page") + " " + BookLibrary.number(index + 1, language: lang.code))
                    .brandFont(.caption)
                    .foregroundStyle(Brand.plumSoft)
            }
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel((removing ? lang.text("Remove this page?") + " " : "") + lang.text("Page") + " " + BookLibrary.number(index + 1, language: lang.code))
        .accessibilityIdentifier("book.page.\(index)")
    }

    private var addPageButton: some View {
        Button {
            guard let id = books.addPage(to: bookID) else { return }
            sound.play(.tick)
            navigator.open(.bookPage(id))
        } label: {
            VStack(spacing: Brand.Spacing.s) {
                Image(systemName: "plus")
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                Text(lang.text("Add a page"))
                    .brandFont(.label)
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(Brand.grapeEdge)
            .frame(maxWidth: .infinity)
            .aspectRatio(3 / 4, contentMode: .fit)
            .background(RoundedRectangle(cornerRadius: Brand.Radius.small, style: .continuous).fill(Brand.lavenderMist))
            .overlay(
                RoundedRectangle(cornerRadius: Brand.Radius.small, style: .continuous)
                    .strokeBorder(Brand.Pastel.lavender.surface, style: StrokeStyle(lineWidth: 3, dash: [8, 6]))
            )
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityIdentifier("book.addPage")
    }

    @ViewBuilder
    private func removeControl(hasPages: Bool) -> some View {
        if hasPages {
            HStack {
                Spacer()
                if removing {
                    Button(lang.text("Done")) { removing = false }
                        .brandFont(.headline)
                        .buttonStyle(PrimaryButtonStyle())
                        .frame(maxWidth: 240)
                        .accessibilityIdentifier("book.doneRemoving")
                } else {
                    Button {
                        gate.request { removing = true }
                    } label: {
                        Label(lang.text("Remove a page (grown-ups)"), systemImage: "trash").brandFont(.label)
                    }
                    .buttonStyle(PrimaryButtonStyle(fill: .white, edge: Brand.berry.opacity(0.35), foreground: Brand.berry))
                    .frame(maxWidth: 320)
                    .accessibilityIdentifier("book.removePages")
                }
                Spacer()
            }
            .padding(.top, Brand.Spacing.m)
        }
    }
}
