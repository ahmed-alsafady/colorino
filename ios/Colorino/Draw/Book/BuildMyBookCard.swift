import BookMaker
import SwiftUI

/// The Build My Book card in the Draw tab (ADR 018).
struct BuildMyBookCard: View {
    @Environment(BookLibrary.self) private var books
    @Environment(AppNavigator.self) private var navigator
    @Environment(LanguageService.self) private var lang
    @Environment(SoundPlayer.self) private var sound
    @LayoutMetrics private var metrics

    /// A few pictures on the little page on the card.
    private static let sample: [Placement] = [
        Placement(piece: "sun", x: 230, y: 250, size: 340),
        Placement(piece: "cloud", x: 850, y: 300, size: 420),
        Placement(piece: "balloon", x: 560, y: 650, size: 380),
        Placement(piece: "traffic_light", x: 1000, y: 1000, size: 420),
        Placement(piece: "tree", x: 230, y: 1050, size: 400),
        Placement(piece: "car", x: 620, y: 1330, size: 560),
    ]

    var body: some View {
        Button {
            sound.play(.tick)
            navigator.open(.myBooks)
        } label: {
            HStack(spacing: Brand.Spacing.m) {
                PlacedPiecesLayer(placements: Self.sample, library: books.pieces)
                    .padding(6)
                    .background(RoundedRectangle(cornerRadius: Brand.Radius.small, style: .continuous).fill(.white))
                    .frame(width: metrics.layout == .regular ? 150 : 110, height: metrics.layout == .regular ? 200 : 146)
                VStack(alignment: .leading, spacing: Brand.Spacing.xs) {
                    Text(lang.text("Build My Book"))
                        .brandFont(.title)
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                    Text(lang.text("Drag cars, balloons and stars onto a page, then color your own book."))
                        .brandFont(.label)
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(Brand.Spacing.m)
            .background(StickerBackground(fill: Brand.ocean, edge: Color(hex: 0x1F5FA6), radius: Brand.Radius.card, depth: Brand.Depth.edgeLarge))
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(lang.text("Build My Book"))
        .accessibilityHint(lang.text("Drag cars, balloons and stars onto a page, then color your own book."))
        .accessibilityIdentifier("draw.buildMyBook")
    }
}
