import SwiftUI

/// The My Art tab: every page the child has colored, newest first. Tapping
/// one goes back to coloring it; the printer badge prints or shares it
/// (behind the parental gate). A grown-up can also delete colorings: the
/// page goes back to blank and leaves My Art.
struct MyArtScreen: View {
    let catalog: Catalog
    @Environment(LanguageService.self) private var lang
    @Environment(PageLibrary.self) private var library
    @Environment(ParentGate.self) private var gate
    @Environment(Shop.self) private var shop
    @Environment(AppNavigator.self) private var navigator
    @LayoutMetrics private var metrics
    @State private var printingPage: BookScreen.PrintTarget?
    /// A grown-up opened the gate to delete colorings.
    @State private var editing = false
    @State private var confirmingDelete: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Brand.Spacing.xl) {
                let pages = library.recent.filter { library.page($0, in: catalog) != nil }
                HStack(alignment: .firstTextBaseline) {
                    TabTitle(text: lang.text("My Art"))
                    Spacer(minLength: 0)
                    if !pages.isEmpty { deleteControl }
                }
                if editing {
                    Label(lang.text("Tap a picture to delete its coloring"), systemImage: "hand.tap.fill")
                        .brandFont(.label)
                        .foregroundStyle(Brand.plum)
                        .padding(.horizontal, Brand.Spacing.m)
                        .padding(.vertical, Brand.Spacing.s)
                        .background(Capsule().fill(Brand.Pastel.peach.surface.opacity(0.5)))
                        .accessibilityIdentifier("art.deleteHint")
                }
                if pages.isEmpty {
                    empty
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: metrics.gridMinimum), spacing: Brand.Spacing.l)], spacing: Brand.Spacing.xl) {
                        ForEach(pages, id: \.self) { id in
                            PageCard(
                                pageID: id,
                                title: library.page(id, in: catalog)?.title.text(for: lang.code) ?? id,
                                pastel: catalog.book(containing: id)?.pastel ?? .lavender,
                                access: shop.access(of: id)
                            ) {
                                gate.request { printingPage = BookScreen.PrintTarget(id: id) }
                            }
                            .allowsHitTesting(!editing)
                            .opacity(editing ? 0.75 : 1)
                            .overlay(alignment: .topTrailing) {
                                if editing {
                                    Button {
                                        confirmingDelete = id
                                    } label: {
                                        ZStack(alignment: .topTrailing) {
                                            Color.clear.contentShape(Rectangle())
                                            Image(systemName: "trash.fill")
                                                .font(.system(size: 20, weight: .bold))
                                                .foregroundStyle(.white)
                                                .frame(width: 48, height: 48)
                                                .background(Circle().fill(Brand.berry))
                                                .overlay(Circle().strokeBorder(.white, lineWidth: 3))
                                                .offset(x: 10, y: -10)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(lang.text("Delete this coloring?"))
                                    .accessibilityIdentifier("art.delete.\(id)")
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, metrics.screenPadding)
            .padding(.bottom, Brand.Spacing.xxl)
        }
        .background(Brand.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task { await library.refreshRecent(in: catalog) }
        .sheet(item: $printingPage) { target in
            PrintSheetLoader(pageID: target.id)
        }
        .onDisappear { editing = false }
        // An alert, not a dialog: on iPad a dialog becomes a popover (ADR 015).
        .alert(lang.text("Delete this coloring?"), isPresented: Binding(get: { confirmingDelete != nil }, set: { if !$0 { confirmingDelete = nil } })) {
            Button(lang.text("Delete"), role: .destructive) {
                guard let id = confirmingDelete else { return }
                confirmingDelete = nil
                Task {
                    try? await library.store?.deleteAll(for: id)
                    library.forget(id)
                    if library.recent.isEmpty { editing = false }
                }
            }
            Button(lang.text("Keep it"), role: .cancel) { confirmingDelete = nil }
        } message: {
            Text(lang.text("The coloring will be gone for good and the page will be blank again."))
        }
    }

    /// Deleting colorings is for grown-ups: behind the gate.
    @ViewBuilder
    private var deleteControl: some View {
        if editing {
            Button {
                editing = false
            } label: {
                Label(lang.text("Done"), systemImage: "checkmark")
                    .brandFont(.label)
                    .foregroundStyle(.white)
                    .padding(.horizontal, Brand.Spacing.m)
                    .frame(minHeight: 48)
                    .background(Capsule().fill(Brand.grape))
            }
            .buttonStyle(PressableCardStyle())
            .accessibilityIdentifier("art.doneDeleting")
        } else {
            Button {
                gate.request { editing = true }
            } label: {
                Label(lang.text("Delete"), systemImage: "trash")
                    .brandFont(.label)
                    .foregroundStyle(Brand.plum)
                    .padding(.horizontal, Brand.Spacing.m)
                    .frame(minHeight: 48)
                    .background(Capsule().fill(Brand.Pastel.peach.surface))
            }
            .buttonStyle(PressableCardStyle())
            .accessibilityLabel(lang.text("Delete colorings"))
            .accessibilityHint(lang.text("For grown-ups"))
            .accessibilityIdentifier("art.deleteColorings")
        }
    }

    private var empty: some View {
        VStack(spacing: Brand.Spacing.l) {
            Image("Rino")
                .resizable()
                .scaledToFit()
                .frame(width: metrics.shelfThumbnail.width, height: metrics.shelfThumbnail.width)
                .accessibilityHidden(true)
            Text(lang.text("Your colored pages will show up here."))
                .brandFont(.headline)
                .foregroundStyle(Brand.plum)
                .multilineTextAlignment(.center)
            Button {
                navigator.tab = .color
            } label: {
                Label(lang.text("Start coloring"), systemImage: "paintbrush.pointed.fill")
                    .brandFont(.label)
            }
            .buttonStyle(PrimaryButtonStyle())
            .frame(maxWidth: 320)
            .accessibilityIdentifier("art.start")
        }
        .padding(Brand.Spacing.xl)
        .frame(maxWidth: .infinity)
        .background(StickerBackground(fill: Brand.lavenderMist, edge: Brand.neutralEdge, radius: Brand.Radius.card))
    }
}
