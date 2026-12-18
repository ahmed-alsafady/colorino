import ColoringCore
import ColoringRender
import NamePages
import SVGProfile
import SwiftUI

/// The name maker, for grown-ups only (opened through the parental gate):
/// type one or two names, pick a page, see the exact page, then buy it once
/// (ADR 014). The page is saved before the purchase is finished.
struct NameMakerScreen: View {
    /// Called with the new page id after a successful purchase.
    let onMade: (String) -> Void
    @Environment(NamePageLibrary.self) private var names
    @Environment(LanguageService.self) private var lang
    @Environment(Shop.self) private var shop
    @Environment(ParentGate.self) private var gate
    @Environment(\.dismiss) private var dismiss
    @Environment(\.displayScale) private var displayScale

    @State private var count = 1
    @State private var first = ""
    @State private var second = ""
    @State private var templateID = ""
    @State private var fontID = NameFont.defaultID
    @State private var templates: [NameTemplate] = []
    /// A small picture of each template's decorations, for the style picker.
    @State private var thumbnails: [String: CGImage] = [:]
    @State private var draft: NamePageLibrary.Draft?
    @State private var preview: CGImage?
    @State private var problem: NameError?
    @State private var prices: [String: String] = [:]
    @State private var buying = false
    @State private var notice: String?

    private var typed: [String] { count == 1 ? [first] : [first, second] }
    private var productID: String { NamePageLibrary.productIDs[count] ?? "" }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Brand.Spacing.l) {
                    Picker(lang.text("Names on the page"), selection: $count) {
                        Text(lang.text("One name")).tag(1)
                        Text(lang.text("Two names")).tag(2)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("maker.count")

                    nameField(lang.text("Name"), text: $first, id: "maker.name1")
                    if count == 2 {
                        nameField(lang.text("Second name"), text: $second, id: "maker.name2")
                    }

                    Text(lang.text("Choose a style"))
                        .brandFont(.label)
                        .foregroundStyle(Brand.plum)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: Brand.Spacing.s) {
                            ForEach(templates.filter { $0.names == count }, id: \.templateID) { t in
                                styleCard(t)
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    Text(lang.text("Choose the letters"))
                        .brandFont(.label)
                        .foregroundStyle(Brand.plum)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: Brand.Spacing.s) {
                            ForEach(availableFonts) { font in
                                fontCard(font)
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    previewCard

                    if let problem {
                        Label(lang.text(Self.message(for: problem)), systemImage: "exclamationmark.bubble.fill")
                            .brandFont(.body)
                            .foregroundStyle(Brand.berry)
                            .accessibilityIdentifier("maker.problem")
                    }
                    if let notice {
                        Text(notice)
                            .brandFont(.body)
                            .foregroundStyle(Brand.plum)
                            .accessibilityIdentifier("maker.notice")
                    }

                    Text(lang.text("Check the spelling before you buy. The name stays on this device and is never sent anywhere. Deleting the app also deletes name pages."))
                        .brandFont(.caption)
                        .foregroundStyle(Brand.plumSoft)

                    Button {
                        gate.request { Task { await buy() } }
                    } label: {
                        if buying {
                            ProgressView()
                        } else {
                            Text(prices[productID].map { String(format: lang.text("Buy this page for %@"), $0) } ?? lang.text("Buy this page"))
                                .brandFont(.label)
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(draft == nil || buying)
                    .accessibilityIdentifier("maker.buy")
                }
                .padding(Brand.Spacing.l)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .background(Brand.cream.ignoresSafeArea())
            .navigationTitle(lang.text("Make a name page"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(lang.text("Close")) { dismiss() }
                        .accessibilityIdentifier("maker.close")
                }
            }
        }
        .task {
            if let tools = await names.loadTools() {
                templates = tools.templates.map(\.template)
                if templateID.isEmpty { templateID = templates.first { $0.names == count }?.templateID ?? "" }
                // Small pictures, quick to draw: done here, once.
                for bundle in tools.templates {
                    thumbnails[bundle.template.templateID] = Self.thumbnail(bundle, scale: displayScale)
                }
            }
            let ids = Array(NamePageLibrary.productIDs.values)
            prices = await shop.prices(for: ids)
        }
        .onChange(of: count) { _, new in
            templateID = templates.first { $0.names == new }?.templateID ?? ""
        }
        .onChange(of: typedScript) { _, _ in
            if !availableFonts.contains(where: { $0.id == fontID }) { fontID = NameFont.defaultID }
        }
        .task(id: Input(names: typed, template: templateID, font: fontID)) { await refresh() }
    }

    private struct Input: Equatable {
        let names: [String]
        let template: String
        let font: String
    }

    /// Arabic as soon as the typed names hold an Arabic letter.
    private var typedScript: NameScript {
        typed.joined().unicodeScalars.contains { (0x0600 ... 0x06FF).contains($0.value) } ? .arabic : .latin
    }

    /// English-only fonts are hidden for Arabic names.
    private var availableFonts: [NameFont] {
        NameFont.all.filter { $0.scripts.contains(typedScript) }
    }

    private func fontCard(_ font: NameFont) -> some View {
        let selected = fontID == font.id
        let typedName = first.trimmingCharacters(in: .whitespaces)
        let sample = typedName.isEmpty ? (typedScript == .arabic || lang.code == "ar" && font.scripts.contains(.arabic) ? "أبج" : "Abc") : typedName
        let title = lang.code == "ar" ? font.titleAR : font.titleEN
        return Button {
            fontID = font.id
        } label: {
            VStack(spacing: Brand.Spacing.xs) {
                Text(sample)
                    .font(.custom(font.postScriptName, size: 30))
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .foregroundStyle(Brand.plum)
                    .frame(width: 120, height: 64)
                    .background(RoundedRectangle(cornerRadius: Brand.Radius.small).fill(Brand.white))
                    .overlay(
                        RoundedRectangle(cornerRadius: Brand.Radius.small)
                            .stroke(selected ? Brand.grape : Brand.neutralEdge, lineWidth: selected ? 4 : 1.5)
                    )
                Text(title)
                    .brandFont(.caption)
                    .foregroundStyle(selected ? Brand.grape : Brand.plum)
            }
            .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("maker.font.\(font.id)")
    }

    private func nameField(_ title: String, text: Binding<String>, id: String) -> some View {
        TextField(title, text: text)
            .textInputAutocapitalization(.words)
            .autocorrectionDisabled()
            .textContentType(.givenName)
            .submitLabel(.done)
            .brandFont(.headline)
            .padding(Brand.Spacing.m)
            .background(RoundedRectangle(cornerRadius: Brand.Radius.small).fill(Brand.white))
            .accessibilityIdentifier(id)
    }

    private func styleCard(_ t: NameTemplate) -> some View {
        let selected = templateID == t.templateID
        return Button {
            templateID = t.templateID
        } label: {
            VStack(spacing: Brand.Spacing.xs) {
                ZStack {
                    if let image = thumbnails[t.templateID] {
                        Image(image, scale: displayScale, label: Text(""))
                            .resizable()
                            .scaledToFit()
                    }
                }
                .frame(width: 84, height: 112)
                .background(RoundedRectangle(cornerRadius: Brand.Radius.small).fill(Brand.white))
                .overlay(
                    RoundedRectangle(cornerRadius: Brand.Radius.small)
                        .stroke(selected ? Brand.grape : Brand.neutralEdge, lineWidth: selected ? 4 : 1.5)
                )
                Text(lang.code == "ar" ? t.title.ar : t.title.en)
                    .brandFont(.caption)
                    .foregroundStyle(selected ? Brand.grape : Brand.plum)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .frame(width: 96)
            }
            .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.code == "ar" ? t.title.ar : t.title.en)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("maker.template.\(t.templateID)")
    }

    private static func thumbnail(_ bundle: NameTemplateBundle, scale: CGFloat) -> CGImage? {
        let scene = RenderScene(document: bundle.document, defaultColors: bundle.manifest.defaultColors)
        return BitmapRenderer.image(scene, state: .empty, canvas: Size(width: 84, height: 112), scale: scale)
    }

    private var previewCard: some View {
        ZStack {
            if let preview {
                // Not decorative: VoiceOver (and UI tests) should find the preview.
                Image(preview, scale: displayScale, label: Text(lang.text("Preview of the page")))
                    .resizable()
                    .scaledToFit()
                    .accessibilityIdentifier("maker.preview")
            } else {
                Image(systemName: "textformat.abc")
                    .font(.system(size: 48))
                    .foregroundStyle(Brand.neutralEdge)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 380)
        .padding(Brand.Spacing.s)
        .background(StickerBackground(fill: .white, edge: Brand.neutralEdge, radius: Brand.Radius.card))
        .environment(\.layoutDirection, .leftToRight)
    }

    /// Builds the page for the typed names, after a short pause in typing.
    private func refresh() async {
        notice = nil
        guard typed.allSatisfy({ !$0.trimmingCharacters(in: .whitespaces).isEmpty }), !templateID.isEmpty else {
            draft = nil
            preview = nil
            problem = nil
            return
        }
        try? await Task.sleep(for: .milliseconds(350))
        guard !Task.isCancelled else { return }
        switch await names.makeDraft(names: typed, templateID: templateID, fontID: fontID) {
        case let .success(made):
            guard !Task.isCancelled else { return }
            draft = made
            problem = nil
            preview = Self.render(made, scale: displayScale)
        case let .failure(error):
            guard !Task.isCancelled else { return }
            draft = nil
            preview = nil
            problem = error
        }
    }

    private static func render(_ draft: NamePageLibrary.Draft, scale: CGFloat) -> CGImage? {
        guard let document = try? ProfileReader.read(draft.page.svg),
              let manifest = try? IllustrationManifest.decode(draft.page.manifest)
        else { return nil }
        let scene = RenderScene(document: document, defaultColors: manifest.defaultColors)
        return BitmapRenderer.image(scene, state: .empty, canvas: Size(width: 270, height: 360), scale: scale)
    }

    private func buy() async {
        guard let draft, !buying else { return }
        buying = true
        defer { buying = false }
        let token = UUID()
        names.remember(draft, token: token)
        switch await shop.buyConsumable(productID, token: token) {
        case let .purchased(transaction):
            if names.savePurchased(draft, transactionID: transaction.transactionID, token: token) {
                await transaction.finish()
                onMade(draft.page.pageID)
                dismiss()
            } else {
                // Left unfinished: the store delivers it again on the next launch.
                notice = lang.text("The page could not be saved. It will be added the next time Colorino opens.")
            }
        case .pending:
            notice = lang.text("Waiting for approval. The page will appear on Home once the purchase is approved.")
        case .failed:
            notice = lang.text("The purchase didn't go through. Please try again.")
        case .cancelled:
            break
        }
    }

    static func message(for error: NameError) -> String {
        switch error {
        case .empty: "Type a name."
        case .invalidCharacter: "Use letters only: no numbers or symbols."
        case .mixedScript: "Use either English or Arabic letters in one name."
        case .badSeparator: "Spaces, hyphens and apostrophes go between letters."
        case .tooLong: "That name is too long for the page."
        case .blocked: "Please choose a different name."
        }
    }
}
