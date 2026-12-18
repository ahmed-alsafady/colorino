import SwiftUI

/// The Shop tab. Children see only a card for grown-ups; the packs, prices,
/// buying and restoring appear after the parental gate, and every purchase
/// or restore passes the gate again if it has closed (ADR 013).
struct ShopScreen: View {
    let catalog: Catalog
    @Environment(LanguageService.self) private var lang
    @LayoutMetrics private var metrics
    @Environment(ParentGate.self) private var gate
    @Environment(Shop.self) private var shop
    @Environment(AppNavigator.self) private var navigator
    @State private var unlocked = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Brand.Spacing.xl) {
                TabTitle(text: lang.text("Shop"))
                if unlocked {
                    if let notice = shop.notice {
                        NoticeBanner(notice: notice, catalog: catalog) { shop.notice = nil }
                    }
                    ForEach(catalog.packs) { pack in
                        PackCard(pack: pack, catalog: catalog, highlighted: navigator.highlightedPack == pack.id) {
                            gate.request { Task { await shop.buy(pack) } }
                        }
                    }
                    footer
                } else {
                    grownUpsCard
                }
            }
            .padding(.horizontal, metrics.screenPadding)
            .padding(.bottom, Brand.Spacing.xxl)
            .frame(maxWidth: metrics.pageWidth)
            .frame(maxWidth: .infinity)
        }
        .background(Brand.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: navigator.tab) { _, tab in
            // Leaving the tab locks the shop again.
            if tab != .shop { unlocked = false }
        }
    }

    private var grownUpsCard: some View {
        VStack(spacing: Brand.Spacing.l) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 44))
                .foregroundStyle(Brand.grape)
                .accessibilityHidden(true)
            Text(lang.text("For grown-ups"))
                .brandFont(.title)
                .foregroundStyle(Brand.plum)
            Text(lang.text("Packs of new pages to color. Ask a grown-up to open the shop."))
                .brandFont(.body)
                .foregroundStyle(Brand.plumSoft)
                .multilineTextAlignment(.center)
            Button {
                gate.request { unlocked = true }
            } label: {
                Text(lang.text("Open the shop"))
                    .brandFont(.label)
            }
            .buttonStyle(PrimaryButtonStyle())
            .frame(maxWidth: 320)
            .accessibilityIdentifier("shop.open")
        }
        .padding(Brand.Spacing.xl)
        .frame(maxWidth: .infinity)
        .background(StickerBackground(fill: Brand.lavenderMist, edge: Brand.neutralEdge, radius: Brand.Radius.card))
    }

    private var footer: some View {
        VStack(spacing: Brand.Spacing.m) {
            Button {
                gate.request { Task { await shop.restore() } }
            } label: {
                if shop.restoring {
                    ProgressView()
                } else {
                    Label(lang.text("Restore purchases"), systemImage: "arrow.clockwise")
                        .brandFont(.label)
                }
            }
            .buttonStyle(PrimaryButtonStyle(fill: Brand.white, edge: Brand.neutralEdge, foreground: Brand.grape))
            .disabled(shop.restoring)
            .accessibilityIdentifier("shop.restore")
            Text(lang.text("One-time purchases. On a new device, tap Restore purchases."))
                .brandFont(.caption)
                .foregroundStyle(Brand.plumSoft)
                .multilineTextAlignment(.center)
        }
    }
}

/// A pack: three fanned pages, what it holds, and its buy button or a check.
private struct PackCard: View {
    let pack: Pack
    let catalog: Catalog
    let highlighted: Bool
    let onBuy: () -> Void
    @Environment(LanguageService.self) private var lang
    @Environment(Shop.self) private var shop
    @Environment(SoundPlayer.self) private var sound
    @Environment(SettingsStore.self) private var settings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @LayoutMetrics private var metrics
    /// The unlock moment: how far the pages fan out (1 = resting).
    @State private var spread: CGFloat = 1
    @State private var lock: LockStage = .hidden
    @State private var unlocks = 0

    private enum LockStage {
        case hidden, closed, open
    }

    private var pages: [String] { pack.books.compactMap { catalog.book($0) }.flatMap(\.pages) }

    var body: some View {
        VStack(alignment: .leading, spacing: Brand.Spacing.m) {
            ZStack {
                ForEach(Array(pages.prefix(3).enumerated()), id: \.offset) { index, id in
                    let k = metrics.bookCoverScale
                    PageThumbnail(pageID: id, showsColoring: false)
                        .frame(width: 110 * k, height: 146 * k)
                        .rotationEffect(.degrees(Double(index - 1) * 8 * spread))
                        .offset(x: CGFloat(index - 1) * 80 * spread * k, y: (abs(CGFloat(index - 1)) * 8 * spread - (spread - 1) * 30) * k)
                        .zIndex(index == 1 ? 1 : 0)
                }
                if lock != .hidden {
                    Image(systemName: lock == .open ? "lock.open.fill" : "lock.fill")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(lock == .open ? Brand.teal : Brand.grape)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 76, height: 76)
                        .background(Circle().fill(Brand.white))
                        .zIndex(2)
                        .transition(.scale.combined(with: .opacity))
                        .accessibilityIdentifier("pack.\(pack.id).unlocking")
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 180 * metrics.bookCoverScale)
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)

            HStack(spacing: Brand.Spacing.s) {
                Text(pack.title.text(for: lang.code))
                    .brandFont(.title)
                    .foregroundStyle(Brand.plum)
                if pack.sample {
                    Text(lang.text("Sample art"))
                        .brandFont(.caption)
                        .foregroundStyle(Brand.plum)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Brand.white.opacity(0.85)))
                        .accessibilityIdentifier("pack.\(pack.id).sample")
                }
            }
            Text(pack.description.text(for: lang.code))
                .brandFont(.body)
                .foregroundStyle(Brand.plum)
                .fixedSize(horizontal: false, vertical: true)
            Label(String(format: lang.text("%@ pages"), pages.count.formatted(.number.locale(lang.locale))), systemImage: "book.pages.fill")
                .brandFont(.label)
                .foregroundStyle(Brand.plum.opacity(0.8))

            if shop.owns(pack) {
                Label(lang.text("Unlocked"), systemImage: "checkmark.seal.fill")
                    .brandFont(.label)
                    .foregroundStyle(Brand.teal)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(StickerBackground(fill: Brand.white, edge: Brand.neutralEdge, radius: 26))
                    .accessibilityIdentifier("pack.\(pack.id).owned")
            } else {
                Button(action: onBuy) {
                    if shop.busyPack == pack.id {
                        ProgressView().tint(.white)
                    } else {
                        Text(buyTitle)
                            .brandFont(.label)
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(shop.busyPack != nil || shop.prices[pack.id] == nil)
                .accessibilityIdentifier("pack.\(pack.id).buy")
            }
        }
        .padding(Brand.Spacing.l)
        .background(StickerBackground(fill: pack.pastel.surface, edge: pack.pastel.edge, radius: Brand.Radius.card, depth: Brand.Depth.edgeLarge))
        .onChange(of: shop.owns(pack)) { was, now in
            guard now, !was else { return }
            unlocks += 1
            sound.play(.chime)
            guard !reduceMotion else { return }
            Task { await playUnlock() }
        }
        .sensoryFeedback(trigger: unlocks) { _, _ in settings.haptics ? .success : nil }
        .overlay {
            if highlighted {
                RoundedRectangle(cornerRadius: Brand.Radius.card + 4, style: .continuous)
                    .strokeBorder(Brand.grape, lineWidth: Brand.Depth.ring)
                    .padding(-4)
            }
        }
    }

    /// The lock pops up, springs open and goes, while the pages fan out and settle.
    private func playUnlock() async {
        withAnimation(Brand.spring) { lock = .closed }
        try? await Task.sleep(for: .milliseconds(350))
        withAnimation(Brand.spring) {
            lock = .open
            spread = 1.35
        }
        try? await Task.sleep(for: .milliseconds(650))
        withAnimation(.spring(response: 0.5, dampingFraction: 0.55)) {
            lock = .hidden
            spread = 1
        }
    }

    private var buyTitle: String {
        guard let price = shop.prices[pack.id] else { return lang.text("Not available right now") }
        return String(format: lang.text("Unlock for %@"), price)
    }
}

/// The result of the last purchase or restore.
private struct NoticeBanner: View {
    let notice: Shop.Notice
    let catalog: Catalog
    let onClose: () -> Void
    @Environment(LanguageService.self) private var lang

    var body: some View {
        HStack(spacing: Brand.Spacing.m) {
            Image(systemName: symbol)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(color)
                .accessibilityHidden(true)
            Text(text)
                .brandFont(.label)
                .foregroundStyle(Brand.plum)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("shop.notice")
            Spacer(minLength: 0)
            Button(action: onClose) {
                Image(systemName: "xmark")
            }
            .buttonStyle(StickerButtonStyle(pastel: .lavender, size: Brand.Touch.parent))
            .accessibilityLabel(lang.text("Close"))
        }
        .padding(Brand.Spacing.m)
        .background(StickerBackground(fill: Brand.white, edge: Brand.neutralEdge, radius: Brand.Radius.tile))
    }

    private var text: String {
        switch notice {
        case let .purchased(id):
            String(format: lang.text("%@ is unlocked. Have fun coloring!"), catalog.pack(id)?.title.text(for: lang.code) ?? "")
        case .pending: lang.text("Waiting for approval. The pages unlock as soon as it is approved.")
        case .failed: lang.text("The purchase didn't go through. Please try again.")
        case .restored: lang.text("Your purchases are restored.")
        case .nothingToRestore: lang.text("There was nothing to restore.")
        case .restoreFailed: lang.text("Couldn't reach the App Store. Please try again.")
        }
    }

    private var symbol: String {
        switch notice {
        case .purchased, .restored: "checkmark.seal.fill"
        case .pending: "hourglass"
        case .failed, .restoreFailed: "exclamationmark.triangle.fill"
        case .nothingToRestore: "info.circle.fill"
        }
    }

    private var color: Color {
        switch notice {
        case .purchased, .restored: Brand.teal
        case .pending, .nothingToRestore: Brand.ocean
        case .failed, .restoreFailed: Brand.berry
        }
    }
}
