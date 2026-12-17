import SwiftUI

/// The Color-in O mark (brand/logo/colorino-mark.svg) drawn natively, so the
/// splash can fill its regions one after another. Geometry is the logo's own
/// 120-unit box; never recolor or mirror it.
struct ColorinoMark: View {
    /// 0…1 per filled region: grape, tangerine, sunny.
    var fills: [Double] = [1, 1, 1]
    var sparkle: Double = 1

    var body: some View {
        let colors = [Brand.grape, Brand.tangerine, Brand.sunny]
        GeometryReader { geo in
        let unit = min(geo.size.width, geo.size.height) / 120
        ZStack {
            MarkShape(kind: .region(3)).fill(Color.white)
            ForEach(0 ..< 3, id: \.self) { i in
                MarkShape(kind: .region(i))
                    .fill(colors[i])
                    .scaleEffect(0.6 + 0.4 * fills[i], anchor: UnitPoint(x: Self.regionCenters[i].x / 120, y: Self.regionCenters[i].y / 120))
                    .opacity(fills[i])
            }
            MarkShape(kind: .outline)
                .stroke(Brand.plum, style: StrokeStyle(lineWidth: 6 * unit, lineCap: .round))
            MarkShape(kind: .sparkle)
                .fill(Brand.berry)
                .scaleEffect(0.7 + 0.3 * sparkle, anchor: UnitPoint(x: 100.0 / 120, y: 21.0 / 120))
                .opacity(sparkle)
        }
        .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    nonisolated static let regionCenters = [CGPoint(x: 38, y: 40), CGPoint(x: 82, y: 40), CGPoint(x: 38, y: 82)]

    /// A quarter of the r = 46 circle around (60, 60), from `degrees` clockwise on screen.
    nonisolated private static func quarter(_ path: inout Path, from degrees: Double) {
        let k = 0.5522847498 * 46
        let a = degrees * .pi / 180, b = (degrees + 90) * .pi / 180
        let p0 = CGPoint(x: 60 + 46 * cos(a), y: 60 + 46 * sin(a))
        let p3 = CGPoint(x: 60 + 46 * cos(b), y: 60 + 46 * sin(b))
        path.addCurve(
            to: p3,
            control1: CGPoint(x: p0.x - k * sin(a), y: p0.y + k * cos(a)),
            control2: CGPoint(x: p3.x + k * sin(b), y: p3.y - k * cos(b))
        )
    }

    /// Regions in logo order: grape (top left), tangerine (top right), sunny (bottom left), blank (bottom right).
    nonisolated static func region(_ index: Int) -> Path {
        var p = Path()
        switch index {
        case 0:
            p.move(to: CGPoint(x: 14, y: 60))
            quarter(&p, from: 180)
            p.addCurve(to: CGPoint(x: 60, y: 60), control1: CGPoint(x: 50, y: 27), control2: CGPoint(x: 55, y: 43.5))
            p.addCurve(to: CGPoint(x: 14, y: 60), control1: CGPoint(x: 43.5, y: 56), control2: CGPoint(x: 27, y: 52))
        case 1:
            p.move(to: CGPoint(x: 60, y: 14))
            quarter(&p, from: 270)
            p.addCurve(to: CGPoint(x: 60, y: 60), control1: CGPoint(x: 93, y: 68), control2: CGPoint(x: 76.5, y: 64))
            p.addCurve(to: CGPoint(x: 60, y: 14), control1: CGPoint(x: 55, y: 43.5), control2: CGPoint(x: 50, y: 27))
        case 2:
            p.move(to: CGPoint(x: 60, y: 106))
            quarter(&p, from: 90)
            p.addCurve(to: CGPoint(x: 60, y: 60), control1: CGPoint(x: 27, y: 52), control2: CGPoint(x: 43.5, y: 56))
            p.addCurve(to: CGPoint(x: 60, y: 106), control1: CGPoint(x: 65, y: 76.5), control2: CGPoint(x: 70, y: 93))
        default:
            p.move(to: CGPoint(x: 106, y: 60))
            quarter(&p, from: 0)
            p.addCurve(to: CGPoint(x: 60, y: 60), control1: CGPoint(x: 70, y: 93), control2: CGPoint(x: 65, y: 76.5))
            p.addCurve(to: CGPoint(x: 106, y: 60), control1: CGPoint(x: 76.5, y: 64), control2: CGPoint(x: 93, y: 68))
        }
        p.closeSubpath()
        return p
    }

    nonisolated static var sparklePath: Path {
        var p = Path()
        let pts: [(Double, Double)] = [(100, 10), (103, 18), (111, 21), (103, 24), (100, 32), (97, 24), (89, 21), (97, 18)]
        p.move(to: CGPoint(x: pts[0].0, y: pts[0].1))
        for q in pts.dropFirst() { p.addLine(to: CGPoint(x: q.0, y: q.1)) }
        p.closeSubpath()
        return p
    }
}

/// One part of the mark, drawn in the logo's 120-unit box and scaled to fit.
private struct MarkShape: Shape {
    enum Kind {
        case region(Int), outline, sparkle
    }

    let kind: Kind

    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 120
        let base: Path
        switch kind {
        case let .region(i):
            base = ColorinoMark.region(i)
        case .sparkle:
            base = ColorinoMark.sparklePath
        case .outline:
            var p = Path(ellipseIn: CGRect(x: 14, y: 14, width: 92, height: 92))
            p.move(to: CGPoint(x: 60, y: 14))
            p.addCurve(to: CGPoint(x: 60, y: 106), control1: CGPoint(x: 40, y: 40), control2: CGPoint(x: 80, y: 80))
            p.move(to: CGPoint(x: 14, y: 60))
            p.addCurve(to: CGPoint(x: 106, y: 60), control1: CGPoint(x: 40, y: 44), control2: CGPoint(x: 80, y: 76))
            base = p
        }
        let t = CGAffineTransform(translationX: rect.midX - 60 * s, y: rect.midY - 60 * s).scaledBy(x: s, y: s)
        return base.applying(t)
    }
}

/// The in-app splash (docs/BRAND.md §4, splash tokens): the outline mark from
/// the launch frame fills grape, tangerine and sunny, the sparkle twinkles and
/// the wordmark rises, then it hands over to Home. A tap skips it; Reduce
/// Motion shows the finished frame at once. It never plays sound.
struct SplashView: View {
    let onFinish: () -> Void
    @Environment(LanguageService.self) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fills: [Double] = [0, 0, 0]
    @State private var sparkle: Double = 0
    @State private var wordmark: Double = 0
    @State private var finished = false

    var body: some View {
        ZStack {
            Brand.cream.ignoresSafeArea()
            VStack(spacing: 20) {
                ColorinoMark(fills: fills, sparkle: sparkle)
                    .frame(width: 120, height: 120)
                Image(lang.language == .ar ? "WordmarkAR" : "WordmarkEN")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 64)
                    .opacity(wordmark)
                    .offset(y: 14 * (1 - wordmark))
                    .accessibilityLabel(lang.language == .ar ? "كولورينو" : "Colorino")
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .accessibilityIdentifier("splash")
        .task { await run() }
    }

    private func run() async {
        if reduceMotion {
            fills = [1, 1, 1]
            sparkle = 1
            wordmark = 1
            try? await Task.sleep(for: .milliseconds(600))
            finish()
            return
        }
        let pop = Animation.timingCurve(0.34, 1.56, 0.64, 1, duration: 0.32)
        for (i, start) in [150, 300, 450].enumerated() {
            withAnimation(pop.delay(Double(start) / 1000)) { fills[i] = 1 }
        }
        withAnimation(.easeOut(duration: 0.4).delay(0.6)) { wordmark = 1 }
        withAnimation(.easeInOut(duration: 0.25).delay(0.7)) { sparkle = 1 }
        try? await Task.sleep(for: .milliseconds(1100))
        finish()
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        onFinish()
    }
}
