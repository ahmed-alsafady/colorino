import BookMaker
import ColoringCore
import SwiftUI

/// A picture's outlines as SwiftUI paths in its 100 box, cached per picture.
@MainActor
enum PieceShapes {
    struct Shapes {
        /// Closed outlines: filled white so pictures behind are hidden.
        let fill: Path
        /// Every outline, to stroke.
        let stroke: Path
    }

    private static var cache: [String: Shapes] = [:]

    static func shapes(_ piece: PieceLibrary.Piece) -> Shapes {
        if let cached = cache[piece.id] { return cached }
        var fill = Path()
        var stroke = Path()
        for d in piece.paths {
            guard let commands = try? PiecePath.commands(d) else { continue }
            var path = Path()
            var closed = false
            for command in commands {
                switch command {
                case let .move(p): path.move(to: CGPoint(x: p.x, y: p.y))
                case let .line(p): path.addLine(to: CGPoint(x: p.x, y: p.y))
                case let .curve(a, b, c):
                    path.addCurve(to: CGPoint(x: c.x, y: c.y), control1: CGPoint(x: a.x, y: a.y), control2: CGPoint(x: b.x, y: b.y))
                case .close:
                    path.closeSubpath()
                    closed = true
                }
            }
            if closed { fill.addPath(path) }
            stroke.addPath(path)
        }
        let shapes = Shapes(fill: fill, stroke: stroke)
        cache[piece.id] = shapes
        return shapes
    }

    /// From the picture's 100 box to page units (spec/book-pages-v1.md §4.2).
    static func transform(_ p: Placement) -> CGAffineTransform {
        let k = CGFloat(p.size) / 100
        return CGAffineTransform(translationX: CGFloat(p.x), y: CGFloat(p.y))
            .rotated(by: CGFloat(p.turn) * .pi / 4)
            .scaledBy(x: p.flip ? -k : k, y: k)
            .translatedBy(x: -50, y: -50)
    }
}

/// The pictures on a page, drawn the way the built page will look: white
/// inside closed outlines, plum lines 12 units wide, the last one in front.
struct PlacedPiecesLayer: View {
    let placements: [Placement]
    let library: PieceLibrary
    var selected: Int?
    /// Fades the picture being dragged over the bin.
    var fading: Int?

    var body: some View {
        Canvas { context, size in
            let fit = PageFit(size: size)
            let page = CGAffineTransform(translationX: fit.origin.x, y: fit.origin.y).scaledBy(x: fit.scale, y: fit.scale)
            for (index, placement) in placements.enumerated() {
                guard let piece = library.pieces[placement.piece] else { continue }
                let shapes = PieceShapes.shapes(piece)
                let t = PieceShapes.transform(placement).concatenating(page)
                var layer = context
                layer.opacity = fading == index ? 0.4 : 1
                layer.fill(shapes.fill.applying(t), with: .color(.white))
                layer.stroke(
                    shapes.stroke.applying(t),
                    with: .color(Brand.plum),
                    style: StrokeStyle(lineWidth: 12 * fit.scale, lineCap: .round, lineJoin: .round)
                )
                if selected == index {
                    let half = CGFloat(placement.size) / 2 + 24
                    let box = CGRect(x: CGFloat(placement.x) - half, y: CGFloat(placement.y) - half, width: half * 2, height: half * 2)
                    let frame = Path(roundedRect: box, cornerRadius: 40).applying(page)
                    context.fill(frame, with: .color(Brand.grape.opacity(0.06)))
                    context.stroke(frame, with: .color(Brand.grape), style: StrokeStyle(lineWidth: 3, dash: [10, 7]))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// One picture on a tile, for the tray.
struct PieceTile: View {
    let piece: PieceLibrary.Piece

    var body: some View {
        Canvas { context, size in
            let shapes = PieceShapes.shapes(piece)
            let side = min(size.width, size.height)
            let k = side / 100
            let t = CGAffineTransform(translationX: (size.width - side) / 2, y: (size.height - side) / 2).scaledBy(x: k, y: k)
            context.fill(shapes.fill.applying(t), with: .color(.white))
            context.stroke(shapes.stroke.applying(t), with: .color(Brand.plum), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}

/// A book page on a shelf: the built page with its coloring, else its pictures.
struct BookPageThumbnail: View {
    let page: BookPageRecord
    let library: PieceLibrary

    var body: some View {
        if page.pageVersion > 0 {
            PageThumbnail(pageID: page.pageID)
        } else {
            PlacedPiecesLayer(placements: page.pieces, library: library)
                .padding(6)
                .background(StickerBackground(fill: .white, edge: Brand.neutralEdge, radius: Brand.Radius.small))
        }
    }
}

/// A book's cover: its pastel, its title, and its first page.
struct BookCoverView: View {
    let book: BookRecord
    let title: String
    let firstPage: BookPageRecord?
    let library: PieceLibrary

    private var pastel: Brand.Pastel { Brand.Pastel(rawValue: book.color) ?? .peach }

    var body: some View {
        VStack(alignment: .leading, spacing: Brand.Spacing.s) {
            Text(title)
                .brandFont(.label)
                .foregroundStyle(Brand.plum)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Group {
                if let firstPage {
                    BookPageThumbnail(page: firstPage, library: library)
                } else {
                    RoundedRectangle(cornerRadius: Brand.Radius.small).fill(.white)
                }
            }
            .aspectRatio(3 / 4, contentMode: .fit)
        }
        .padding(Brand.Spacing.s)
        .padding(.leading, 10)
        .background(
            ZStack(alignment: .leading) {
                StickerBackground(fill: pastel.surface, edge: pastel.edge, radius: Brand.Radius.tile)
                Rectangle().fill(.black.opacity(0.1)).frame(width: 10).clipShape(UnevenRoundedRectangle(topLeadingRadius: Brand.Radius.tile, bottomLeadingRadius: Brand.Radius.tile))
            }
        )
    }
}
