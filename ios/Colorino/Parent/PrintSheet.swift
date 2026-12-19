import ArtworkStorage
import ColoringCore
import ColoringRender
import DrawTrace
import SwiftUI
import UIKit

/// AirPrint for a vector PDF page (spec/artwork-format-v1.md §7).
@MainActor
enum PrintService {
    static var isAvailable: Bool { UIPrintInteractionController.isPrintingAvailable }

    static func print(_ data: Data, jobName: String) {
        let controller = UIPrintInteractionController.shared
        let info = UIPrintInfo.printInfo()
        info.outputType = .general
        info.jobName = jobName
        controller.printInfo = info
        controller.printingItem = data
        controller.present(animated: true, completionHandler: nil)
    }
}

/// Opens a page's model to print it from outside the coloring screen (the
/// book's page grid), then shows the print sheet.
struct PrintSheetLoader: View {
    let pageID: String
    /// A trace page also offers its dots as a worksheet.
    var tracePage: TracePage?
    @Environment(PageLibrary.self) private var library
    @State private var model: ColoringModel?
    @State private var failed = false

    var body: some View {
        Group {
            if let model {
                PrintSheet(model: model, tracePage: tracePage)
            } else if failed {
                ContentUnavailableView("", systemImage: "exclamationmark.triangle")
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task {
            do {
                model = try await ColoringModel.open(pageID, store: library.store)
            } catch {
                failed = true
            }
        }
    }
}

/// Parent area: print or share the page, blank (to color by hand) or with the
/// child's coloring. Reached only through the parental gate.
struct PrintSheet: View {
    let model: ColoringModel
    /// A trace page also offers its dots as a worksheet to trace on paper.
    var tracePage: TracePage?
    @Environment(LanguageService.self) private var lang
    @Environment(SoundPlayer.self) private var sound
    @Environment(\.dismiss) private var dismiss
    @State private var shareURL: URL?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Brand.Spacing.xl) {
                    Text(model.manifest.title.text(for: lang.code))
                        .brandFont(.headline)
                        .foregroundStyle(Brand.plumSoft)
                        .multilineTextAlignment(.center)
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: Brand.Spacing.l) { options }
                        VStack(spacing: Brand.Spacing.xl) { options }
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
            .navigationTitle(lang.text("Print or share"))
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
        .accessibilityIdentifier("print.sheet")
    }

    @ViewBuilder
    private var options: some View {
        PrintOption(
            title: lang.text("My coloring"),
            mode: .colored,
            model: model,
            print: { printPage(.colored) },
            share: { shareURL = model.exportPDF(.colored, language: lang.code) }
        )
        PrintOption(
            title: lang.text("Blank page to color"),
            mode: .blank,
            model: model,
            print: { printPage(.blank) },
            share: { shareURL = model.exportPDF(.blank, language: lang.code) }
        )
        if let tracePage {
            TraceWorksheetOption(page: tracePage, title: model.manifest.title.text(for: lang.code)) { url in shareURL = url }
        }
    }

    private func printPage(_ mode: PDFExporter.Mode) {
        guard let data = model.pdfData(mode, language: lang.code) else { return }
        sound.play(.chime)
        PrintService.print(data, jobName: model.manifest.title.text(for: lang.code))
    }
}

/// The dots of a trace page on paper, to trace with a pencil.
private struct TraceWorksheetOption: View {
    let page: TracePage
    let title: String
    let share: (URL?) -> Void
    @Environment(LanguageService.self) private var lang
    @Environment(SoundPlayer.self) private var sound

    var body: some View {
        VStack(spacing: Brand.Spacing.m) {
            TraceGuideLayer(page: page)
                .padding(6)
                .frame(width: 150, height: 200)
                .background(StickerBackground(fill: .white, edge: Brand.neutralEdge, radius: Brand.Radius.small))
            Text(lang.text("Dots to trace on paper"))
                .brandFont(.headline)
                .foregroundStyle(Brand.plum)
                .multilineTextAlignment(.center)
            Button {
                sound.play(.chime)
                PrintService.print(TraceWorksheet.pdf(page, title: title), jobName: title)
            } label: {
                Label(lang.text("Print"), systemImage: "printer.fill").brandFont(.label)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!PrintService.isAvailable)
            .accessibilityIdentifier("print.dots")
            Button {
                share(TraceWorksheet.file(page, title: title))
            } label: {
                Label(lang.text("Save or share"), systemImage: "square.and.arrow.up").brandFont(.label)
            }
            .buttonStyle(PrimaryButtonStyle(fill: .white, edge: Brand.neutralEdge, foreground: Brand.grape))
            .accessibilityIdentifier("share.dots")
        }
        .frame(maxWidth: 260)
    }
}

private struct PrintOption: View {
    let title: String
    let mode: PDFExporter.Mode
    let model: ColoringModel
    let print: () -> Void
    let share: () -> Void
    @Environment(LanguageService.self) private var lang
    @Environment(\.displayScale) private var displayScale
    @State private var previewImage: CGImage?

    var body: some View {
        VStack(spacing: Brand.Spacing.m) {
            preview
                .task {
                    // Drawn once, off the main thread, not on every layout pass.
                    guard previewImage == nil else { return }
                    let scene = model.scene, scale = displayScale
                    let state = mode == .blank ? ArtworkState.empty : model.session.state
                    previewImage = await Task.detached(priority: .userInitiated) {
                        BitmapRenderer.image(scene, state: state, canvas: Size(width: 150, height: 200), scale: scale)
                    }.value
                }
                .frame(width: 150, height: 200)
                .background(StickerBackground(fill: .white, edge: Brand.neutralEdge, radius: Brand.Radius.small))
            Text(title)
                .brandFont(.headline)
                .foregroundStyle(Brand.plum)
            Button(action: print) {
                Label(lang.text("Print"), systemImage: "printer.fill").brandFont(.label)
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!PrintService.isAvailable)
            .accessibilityIdentifier("print.\(mode.rawValue)")
            Button(action: share) {
                Label(lang.text("Save or share"), systemImage: "square.and.arrow.up").brandFont(.label)
            }
            .buttonStyle(PrimaryButtonStyle(fill: .white, edge: Brand.neutralEdge, foreground: Brand.grape))
            .accessibilityIdentifier("share.\(mode.rawValue)")
        }
        .frame(maxWidth: 260)
    }

    @ViewBuilder
    private var preview: some View {
        if let previewImage {
            Image(decorative: previewImage, scale: displayScale)
                .resizable()
                .clipShape(RoundedRectangle(cornerRadius: Brand.Radius.small, style: .continuous))
                .accessibilityHidden(true)
        } else {
            Color.white
        }
    }
}

struct SharedFile: Identifiable {
    let url: URL
    var id: URL { url }
}

/// The system share sheet; for a PDF it offers Save to Files, AirDrop and sharing.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
