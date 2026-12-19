import BookMaker
import ColoringCore
import ColoringRender
import SwiftUI

/// Parent area: print or share a whole book (spec/book-pages-v1.md §7),
/// blank to color on paper or the way the child colored it. Reached only
/// through the parental gate.
struct BookPrintSheet: View {
    let book: BookRecord
    let title: String
    @Environment(BookLibrary.self) private var books
    @Environment(PageLibrary.self) private var library
    @Environment(LanguageService.self) private var lang
    @Environment(SoundPlayer.self) private var sound
    @Environment(\.dismiss) private var dismiss
    @State private var pages: [(scene: RenderScene, state: ArtworkState)]?
    @State private var shareURL: URL?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Brand.Spacing.xl) {
                    Text(title)
                        .brandFont(.headline)
                        .foregroundStyle(Brand.plumSoft)
                        .multilineTextAlignment(.center)
                    if let pages {
                        Text(String(format: lang.text("%@ pages"), BookLibrary.number(pages.count, language: lang.code)))
                            .brandFont(.label)
                            .foregroundStyle(Brand.plum)
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .top, spacing: Brand.Spacing.l) { options(pages) }
                            VStack(spacing: Brand.Spacing.xl) { options(pages) }
                        }
                    } else {
                        ProgressView().controlSize(.large).padding(Brand.Spacing.xxl)
                    }
                    if !PrintService.isAvailable {
                        Text(lang.text("No printer found. You can still save or share the page."))
                            .brandFont(.caption)
                            .foregroundStyle(Brand.plumSoft)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(Brand.Spacing.xl)
            }
            .background(Brand.lavenderMist.ignoresSafeArea())
            .navigationTitle(lang.text("Print my book"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(lang.text("Done")) { dismiss() }
                        .accessibilityIdentifier("print.done")
                }
            }
            .sheet(item: Binding(get: { shareURL.map(SharedFile.init) }, set: { shareURL = $0?.url })) { file in
                ShareSheet(items: [file.url])
            }
        }
        .accessibilityIdentifier("bookPrint.sheet")
        .task { await load() }
    }

    /// Opens every built page of the book, in book order.
    private func load() async {
        var loaded: [(scene: RenderScene, state: ArtworkState)] = []
        for page in books.pages(of: book) where page.pageVersion > 0 {
            if let model = try? await ColoringModel.open(page.pageID, store: library.store) {
                loaded.append((model.scene, model.session.state))
            }
        }
        pages = loaded
    }

    @ViewBuilder
    private func options(_ pages: [(scene: RenderScene, state: ArtworkState)]) -> some View {
        option(.colored, label: lang.text("My coloring"), pages: pages)
        option(.blank, label: lang.text("Blank pages to color"), pages: pages)
    }

    private func option(_ mode: PDFExporter.Mode, label: String, pages: [(scene: RenderScene, state: ArtworkState)]) -> some View {
        VStack(spacing: Brand.Spacing.m) {
            BookPrintPreview(page: pages.first, mode: mode)
                .frame(width: 150, height: 200)
                .background(StickerBackground(fill: .white, edge: Brand.neutralEdge, radius: Brand.Radius.small))
            Text(label)
                .brandFont(.headline)
                .foregroundStyle(Brand.plum)
                .multilineTextAlignment(.center)
            Button {
                guard let data = PDFExporter.book(pages, mode: mode, title: title) else { return }
                sound.play(.chime)
                PrintService.print(data, jobName: title)
            } label: {
                Label(lang.text("Print"), systemImage: "printer.fill").brandFont(.label)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!PrintService.isAvailable || pages.isEmpty)
            .accessibilityIdentifier("bookPrint.\(mode.rawValue)")
            Button {
                shareURL = file(pages, mode: mode)
            } label: {
                Label(lang.text("Save or share"), systemImage: "square.and.arrow.up").brandFont(.label)
            }
            .buttonStyle(PrimaryButtonStyle(fill: .white, edge: Brand.neutralEdge, foreground: Brand.grape))
            .disabled(pages.isEmpty)
            .accessibilityIdentifier("bookShare.\(mode.rawValue)")
        }
        .frame(maxWidth: 260)
    }

    private func file(_ pages: [(scene: RenderScene, state: ArtworkState)], mode: PDFExporter.Mode) -> URL? {
        guard let data = PDFExporter.book(pages, mode: mode, title: title) else { return nil }
        let name = (mode == .blank ? "\(title) (blank).pdf" : "\(title).pdf").replacingOccurrences(of: "/", with: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}

/// The first page of the book, as it will print.
private struct BookPrintPreview: View {
    let page: (scene: RenderScene, state: ArtworkState)?
    let mode: PDFExporter.Mode
    @Environment(\.displayScale) private var displayScale
    @State private var image: CGImage?

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: displayScale)
                    .resizable()
                    .clipShape(RoundedRectangle(cornerRadius: Brand.Radius.small, style: .continuous))
            } else {
                Color.white
            }
        }
        .accessibilityHidden(true)
        .task {
            guard image == nil, let page else { return }
            let scene = page.scene, scale = displayScale
            let state = mode == .blank ? ArtworkState.empty : page.state
            image = await Task.detached(priority: .userInitiated) {
                BitmapRenderer.image(scene, state: state, canvas: Size(width: 150, height: 200), scale: scale)
            }.value
        }
    }
}
