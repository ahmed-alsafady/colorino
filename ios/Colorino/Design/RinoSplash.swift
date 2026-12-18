import SwiftUI

// The in-app splash: Rino draws the logo (ADR 012, docs/BRAND.md §4, the
// `splash` tokens in brand/tokens/colorino.tokens.json). The launch frame shows
// the faint outline of the mark; Rino runs in, traces it, scribbles each
// region in crayon, then hops aside and waves while the logo bounces like a
// ball and the name pops in.
// It plays on every launch unless a parent turns "Opening animation" off.
// A tap skips it and Reduce Motion shows the finished frame. Soft sound cues
// follow the drawing and the bounce when sound is on (`sound` below).

/// Which version of the splash plays.
enum SplashVariant: String {
    /// Rino draws the logo, then it bounces, then holds: about 3.25 s.
    case full
    /// Reduce Motion: the finished frame, no movement.
    case still
}

/// Everything the splash draws at one moment. Progress values run 0…1.
struct RinoSplashFrame {
    var outline: Double = 0
    var vertical: Double = 0
    var horizontal: Double = 0
    var scribbles: [Double] = [0, 0, 0]
    var solid: Double = 0
    var sparkle: Double = 0
    var wordmark: Double = 0
    /// Rino's crayon tip in the logo's 120-unit box; nil when Rino is not shown.
    var rinoTip: CGPoint?
    var rinoWave: Double = 0
    /// How far the logo is above its rest place, in logo units.
    var lift: Double = 0
    /// Squash and stretch about the bottom of the circle.
    var squash = CGSize(width: 1, height: 1)
    /// Shadow under the logo: 0 hidden, else its scale.
    var shadow: Double = 0
    /// Dust puffs at the first landing, 0…1 while they drift; 0 when not shown.
    var puff: Double = 0
}

/// The splash timeline as pure functions of time, so it is the same on every
/// device and easy to read against the tokens.
enum RinoSplashTimeline {
    /// Real milliseconds per timeline millisecond (`splash.pace`): slows the
    /// whole show evenly, sounds included. Every time below is timeline time.
    static let pace = 1.25
    /// Timeline ms when the last movement ends (`splash.full.exit`).
    static let end = 2440.0
    /// Real ms the finished logo stays still before the crossfade (`splash.holdAfterEnd`).
    static let holdAfterEnd = 200.0

    /// Timeline time for real milliseconds since the show started.
    static func timeline(_ realMs: Double) -> Double { realMs / pace }

    /// Real milliseconds before handing over to Home: the full show and its
    /// hold (3250 ms), or the still frame's 600 ms.
    static func exit(_ variant: SplashVariant) -> Double {
        switch variant {
        case .full: end * pace + holdAfterEnd
        case .still: 600
        }
    }

    /// Where Rino rests at the end, in the logo box (below right of the circle).
    static let rinoRest = CGPoint(x: 128, y: 126)

    static func frame(at t: Double, variant: SplashVariant, offscreen: CGPoint) -> RinoSplashFrame {
        var f = RinoSplashFrame()
        switch variant {
        case .still:
            f = RinoSplashFrame(outline: 1, vertical: 1, horizontal: 1, scribbles: [1, 1, 1], solid: 1, sparkle: 1, wordmark: 1, rinoTip: rinoRest)
        case .full:
            f.outline = progress(t, 280, 600)
            f.vertical = progress(t, 900, 160)
            f.horizontal = progress(t, 1090, 80)
            f.scribbles = [progress(t, 1180, 330), progress(t, 1280, 330), progress(t, 1380, 330)]
            f.solid = easeOut(progress(t, 1600, 250))
            f.wordmark = progress(t, 1550, 450)
            f.sparkle = progress(t, 2240, 200)
            f.lift = lift(at: t)
            f.squash = squash(at: t)
            f.shadow = progress(t, 1700, 120) * max(0.25, 1 - f.lift / 420)
            let puff = progress(t, 2110, 320)
            f.puff = puff < 1 ? puff : 0
            f.rinoTip = rinoTip(at: t, offscreen: offscreen)
            let wave = progress(t, 1650, 450)
            f.rinoWave = wave > 0 && wave < 1 ? sin(wave * 2 * .pi) * 14 * (1 - wave) : 0
        }
        return f
    }

    /// Rino's tip follows the strokes it is drawing.
    static func rinoTip(at t: Double, offscreen: CGPoint) -> CGPoint {
        let top = CGPoint(x: 60, y: 14)
        switch t {
        case ..<280:
            return lerp(offscreen, top, easeOut(t / 280))
        case ..<880:
            let a = (t - 280) / 600 * 2 * .pi
            return CGPoint(x: 60 + 46 * sin(a), y: 60 - 46 * cos(a))
        case ..<900:
            return top
        case ..<1060:
            return bezier(verticalCurve, progress(t, 900, 160))
        case ..<1090:
            let u = progress(t, 1060, 30)
            var p = lerp(CGPoint(x: 60, y: 106), CGPoint(x: 14, y: 60), u)
            p.y -= 14 * sin(u * .pi)
            return p
        case ..<1170:
            return bezier(horizontalCurve, progress(t, 1090, 80))
        default:
            let keys: [(Double, CGPoint)] = [
                (1170, CGPoint(x: 106, y: 60)), (1260, CGPoint(x: 38, y: 38)), (1360, CGPoint(x: 84, y: 36)),
                (1460, CGPoint(x: 36, y: 84)), (1560, CGPoint(x: 112, y: 104)), (1640, rinoRest),
            ]
            guard t < 1640 else { return rinoRest }
            for (a, b) in zip(keys, keys.dropFirst()) where t < b.0 {
                var p = lerp(a.1, b.1, (t - a.0) / (b.0 - a.0))
                if t < 1560 {
                    // A little crayon wiggle while scribbling.
                    p.x += 5 * sin(t / 18)
                    p.y += 4 * cos(t / 23)
                } else {
                    p.y -= 16 * sin((t - 1560) / 80 * .pi)
                }
                return p
            }
            return rinoRest
        }
    }

    /// `splash.full.bounce.lift`: (ms, logo units up).
    static let liftKeys: [(Double, Double)] = [(1820, 0), (1960, 46), (2110, 0), (2200, 16), (2290, 0)]
    /// `splash.full.bounce.squashAt` and `squash`: (offset ms, scale x, scale y).
    static let squashAt: [Double] = [1820, 2110, 2290]
    static let squashKeys: [(Double, Double, Double)] = [(-50, 0.92, 1.1), (0, 1.28, 0.74), (70, 0.94, 1.06), (130, 1, 1)]

    /// The logo's height like a ball: slowing on the way up, speeding up on the way down.
    static func lift(at t: Double) -> Double {
        for (a, b) in zip(liftKeys, liftKeys.dropFirst()) where t >= a.0 && t < b.0 {
            let u = (t - a.0) / (b.0 - a.0)
            let eased = b.1 > a.1 ? easeOut(u) : u * u
            return a.1 + (b.1 - a.1) * eased
        }
        return 0
    }

    /// Linear between keys, like the design board: rest, then each take-off and landing in turn.
    static func squash(at t: Double) -> CGSize {
        let keys: [(Double, Double, Double)] = [(0, 1, 1)] + squashAt.flatMap { land in squashKeys.map { (land + $0.0, $0.1, $0.2) } }
        for (a, b) in zip(keys, keys.dropFirst()) where t >= a.0 && t < b.0 {
            let u = (t - a.0) / (b.0 - a.0)
            return CGSize(width: a.1 + (b.1 - a.1) * u, height: a.2 + (b.2 - a.2) * u)
        }
        return CGSize(width: 1, height: 1)
    }

    /// Sound cues (`splash.sound` tokens): ms, effect, relative volume.
    /// The full show scribbles, lands twice (the second softer) and twinkles;
    /// the still frame is silent.
    static func sound(_ variant: SplashVariant) -> [(Double, SoundPlayer.Effect, Float)] {
        switch variant {
        case .full: [(1180, .scribble, 1), (2110, .boing, 1), (2290, .boing, 0.5), (2240, .twinkle, 1)]
        case .still: []
        }
    }

    static let verticalCurve = [CGPoint(x: 60, y: 14), CGPoint(x: 40, y: 40), CGPoint(x: 80, y: 80), CGPoint(x: 60, y: 106)]
    static let horizontalCurve = [CGPoint(x: 14, y: 60), CGPoint(x: 40, y: 44), CGPoint(x: 80, y: 76), CGPoint(x: 106, y: 60)]

    static func progress(_ t: Double, _ start: Double, _ duration: Double) -> Double {
        min(max((t - start) / duration, 0), 1)
    }

    static func easeOut(_ u: Double) -> Double { 1 - (1 - u) * (1 - u) }

    /// Overshoots a little past 1 before settling, for the name's pop.
    static func backOut(_ u: Double) -> Double {
        let c = 1.70158
        let v = u - 1
        return 1 + (c + 1) * v * v * v + c * v * v
    }

    static func lerp(_ a: CGPoint, _ b: CGPoint, _ u: Double) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * u, y: a.y + (b.y - a.y) * u)
    }

    static func bezier(_ p: [CGPoint], _ u: Double) -> CGPoint {
        let v = 1 - u
        let a = v * v * v, b = 3 * v * v * u, c = 3 * v * u * u, d = u * u * u
        return CGPoint(x: a * p[0].x + b * p[1].x + c * p[2].x + d * p[3].x,
                       y: a * p[0].y + b * p[1].y + c * p[2].y + d * p[3].y)
    }
}

/// Paths for the splash, in the logo's 120-unit box.
enum RinoSplashArt {
    /// The circle from the top, clockwise, so trimming draws it the way Rino moves.
    static let circle: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 60, y: 14))
        for start in [270.0, 0, 90, 180] { ColorinoMark.quarter(&p, from: start) }
        return p
    }()

    static let vertical: Path = curve(RinoSplashTimeline.verticalCurve)
    static let horizontal: Path = curve(RinoSplashTimeline.horizontalCurve)

    /// Crayon scribbles, one zigzag per filled region, clipped to it when drawn.
    static let scribbles: [Path] = [
        zigzag(x0: 8, x1: 66, y0: 8, y1: 66),
        zigzag(x0: 54, x1: 112, y0: 8, y1: 70),
        zigzag(x0: 8, x1: 66, y0: 54, y1: 112),
    ]

    private static func curve(_ q: [CGPoint]) -> Path {
        var p = Path()
        p.move(to: q[0])
        p.addCurve(to: q[3], control1: q[1], control2: q[2])
        return p
    }

    private static func zigzag(x0: Double, x1: Double, y0: Double, y1: Double, step: Double = 6.5) -> Path {
        var p = Path()
        var y = y0
        var left = true
        p.move(to: CGPoint(x: x0, y: y))
        while y <= y1 + step {
            y += step
            left.toggle()
            p.addLine(to: CGPoint(x: left ? x0 : x1, y: y))
        }
        return p
    }

    /// Draws Rino with the crayon tip at the origin, pointing down and to the left.
    static func drawRino(in ctx: inout GraphicsContext) {
        let plum = Brand.plum
        var tip = Path()
        tip.move(to: .zero)
        tip.addLine(to: CGPoint(x: -9, y: -16))
        tip.addLine(to: CGPoint(x: 9, y: -16))
        tip.closeSubpath()
        ctx.fill(tip, with: .color(Color(hex: 0x9C86F7)))
        ctx.stroke(tip, with: .color(plum), style: StrokeStyle(lineWidth: 3.5, lineJoin: .round))

        var point = Path()
        point.move(to: .zero)
        point.addLine(to: CGPoint(x: -3.5, y: -6))
        point.addLine(to: CGPoint(x: 3.5, y: -6))
        point.closeSubpath()
        ctx.fill(point, with: .color(Brand.grape))

        let body = Path(roundedRect: CGRect(x: -11, y: -58, width: 22, height: 43), cornerRadius: 7)
        ctx.fill(body, with: .color(Brand.grape))
        ctx.fill(Path(CGRect(x: -9.3, y: -27, width: 18.6, height: 7)), with: .color(Brand.sunny))
        ctx.stroke(body, with: .color(plum), lineWidth: 3.5)

        for x in [-4.5, 4.5] {
            ctx.fill(Path(ellipseIn: CGRect(x: x - 2.6, y: -46.6, width: 5.2, height: 5.2)), with: .color(.white))
            ctx.fill(Path(ellipseIn: CGRect(x: x + 0.4 - 1.4, y: -45, width: 2.8, height: 2.8)), with: .color(plum))
        }
        var smile = Path()
        smile.move(to: CGPoint(x: -4, y: -37))
        smile.addQuadCurve(to: CGPoint(x: 4, y: -37), control: CGPoint(x: 0, y: -33))
        ctx.stroke(smile, with: .color(.white), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
    }
}

/// The splash's own clock. It counts only time the app could actually draw:
/// a step longer than `maxStep` (the main thread was busy, for example while
/// a fresh install loads) counts as one short step, so a stall pauses the
/// show instead of skipping Rino's drawing.
@MainActor
final class SplashClock {
    static let maxStep = 0.05
    private var last: Date?
    private(set) var elapsed: TimeInterval = 0

    /// Moves the clock to `date` and returns the show time in milliseconds.
    @discardableResult
    func advance(to date: Date) -> Double {
        if let last, date > last { elapsed += min(date.timeIntervalSince(last), Self.maxStep) }
        if last == nil || date > last! { last = date }
        return elapsed * 1000
    }

    func start(at date: Date) {
        last = date
        elapsed = 0
    }

    /// Waits until the main thread runs smoothly: `needed` short sleeps in a
    /// row that each come back within a frame or two. Gives up after `limit`
    /// so a slow device still gets its splash.
    static func waitUntilSmooth(needed: Int = 4, limit: Duration = .seconds(3)) async {
        let clock = ContinuousClock()
        let deadline = clock.now + limit
        var smooth = 0
        while smooth < needed, clock.now < deadline {
            let before = clock.now
            try? await Task.sleep(for: .milliseconds(16))
            smooth = clock.now - before < .milliseconds(40) ? smooth + 1 : 0
        }
    }
}

/// The splash view. It sits over Home and calls `onFinish` when it is done or tapped.
struct SplashView: View {
    /// Forces a version (UI tests); nil picks it from the schedule and Reduce Motion.
    var forced: SplashVariant?
    /// Stays up until tapped (UI tests only).
    var hold = false
    let onFinish: () -> Void

    @Environment(LanguageService.self) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(SoundPlayer.self) private var sound
    @Environment(SettingsStore.self) private var settings
    @State private var variant: SplashVariant?
    @State private var clock = SplashClock()
    @State private var finished = false

    /// The launch canvas is 240 pt with the 92-unit circle drawn 150 pt wide (brand/app-icon/splash-icon.svg).
    private let scale = 150.0 / 92.0

    var body: some View {
        GeometryReader { geo in
            let insets = geo.safeAreaInsets
            let center = CGPoint(x: insets.leading + geo.size.width / 2, y: insets.top + geo.size.height / 2)
            let full = CGSize(width: geo.size.width + insets.leading + insets.trailing,
                              height: geo.size.height + insets.top + insets.bottom)
            TimelineView(.animation(paused: variant == nil || variant == .still)) { timeline in
                let t = variant == .still ? 0 : RinoSplashTimeline.timeline(clock.advance(to: timeline.date))
                let origin = CGPoint(x: center.x - 60 * scale, y: center.y - 60 * scale)
                let offscreen = CGPoint(x: (full.width + 40 - origin.x) / scale, y: (full.height + 80 - origin.y) / scale)
                let frame = RinoSplashTimeline.frame(at: t, variant: variant ?? .still, offscreen: offscreen)
                let hidden = variant == nil
                let scale = scale
                ZStack {
                    Brand.cream
                    Canvas { ctx, _ in
                        Self.draw(frame, in: &ctx, origin: origin, scale: scale, hideAll: hidden)
                    }
                    wordmark(frame.wordmark)
                        .position(x: center.x, y: center.y + 75 + 48)
                        .opacity(variant == nil ? 0 : 1)
                }
                .frame(width: full.width, height: full.height)
            }
            .offset(x: -insets.leading, y: -insets.top)
        }
        .contentShape(Rectangle())
        .onTapGesture { finish(skipped: true) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.language == .ar ? "كولورينو" : "Colorino")
        .accessibilityIdentifier("splash")
        .task { await run() }
    }

    private func wordmark(_ u: Double) -> some View {
        let pop = RinoSplashTimeline.backOut(u)
        return Image(lang.language == .ar ? "WordmarkAR" : "WordmarkEN")
            .resizable()
            .scaledToFit()
            .frame(height: 64)
            .scaleEffect(0.6 + 0.4 * pop)
            .offset(y: 22 * (1 - u))
            .opacity(min(1, u * 2))
    }

    nonisolated private static func draw(_ f: RinoSplashFrame, in ctx: inout GraphicsContext, origin: CGPoint, scale: Double, hideAll: Bool) {
        ctx.translateBy(x: origin.x, y: origin.y)
        ctx.scaleBy(x: scale, y: scale)
        let line = StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round)
        let ground = CGPoint(x: 60, y: 106)
        let rino = ctx

        // The ground under the bouncing logo: shadow, then the landing puffs.
        if !hideAll, f.shadow > 0 {
            let k = f.shadow
            ctx.fill(Path(ellipseIn: CGRect(x: 60 - 40 * k, y: 112 - 6 * k, width: 80 * k, height: 12 * k)),
                     with: .color(Brand.plum.opacity(0.28 * k)))
        }
        if !hideAll, f.puff > 0 {
            let u = RinoSplashTimeline.easeOut(f.puff)
            for side in [-1.0, 1.0] {
                for (dx, dy, r) in [(26.0, -6.0, 5.0), (40.0, -14.0, 3.5)] {
                    let c = CGPoint(x: 60 + side * (30 + dx * u), y: 106 + dy * u)
                    let rr = r * (1 - 0.6 * u)
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - rr, y: c.y - rr, width: 2 * rr, height: 2 * rr)),
                             with: .color(Color(hex: 0xE2DAF0).opacity(1 - u)))
                }
            }
        }

        // Everything that belongs to the logo moves with the bounce.
        ctx.translateBy(x: 0, y: -f.lift)
        ctx.translateBy(x: ground.x, y: ground.y)
        ctx.scaleBy(x: f.squash.width, y: f.squash.height)
        ctx.translateBy(x: -ground.x, y: -ground.y)

        // The faint guide from the launch frame, drawn as one layer so crossings stay even.
        ctx.drawLayer { layer in
            layer.opacity = 0.22
            layer.stroke(RinoSplashArt.circle, with: .color(Brand.plum), style: line)
            layer.stroke(RinoSplashArt.vertical, with: .color(Brand.plum), style: line)
            layer.stroke(RinoSplashArt.horizontal, with: .color(Brand.plum), style: line)
        }
        if hideAll { return }

        let colors = [Brand.grape, Brand.tangerine, Brand.sunny]
        ctx.fill(ColorinoMark.region(3), with: .color(.white.opacity(f.solid)))
        for i in 0 ..< 3 where f.scribbles[i] > 0 {
            ctx.drawLayer { layer in
                layer.clip(to: ColorinoMark.region(i))
                layer.stroke(RinoSplashArt.scribbles[i].trimmedPath(from: 0, to: f.scribbles[i]),
                             with: .color(colors[i]), style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
            }
        }
        for i in 0 ..< 3 where f.solid > 0 {
            ctx.fill(ColorinoMark.region(i), with: .color(colors[i].opacity(f.solid)))
        }
        // Skip empty strokes: a zero-length round cap would show as a dot.
        for (path, amount) in [(RinoSplashArt.circle, f.outline), (RinoSplashArt.vertical, f.vertical), (RinoSplashArt.horizontal, f.horizontal)] where amount > 0 {
            ctx.stroke(path.trimmedPath(from: 0, to: amount), with: .color(Brand.plum), style: line)
        }

        if f.sparkle > 0 {
            var s = ctx
            let grow = RinoSplashTimeline.backOut(f.sparkle)
            s.translateBy(x: 100, y: 21)
            s.rotate(by: .degrees(-90 * (1 - f.sparkle)))
            s.scaleBy(x: grow, y: grow)
            s.translateBy(x: -100, y: -21)
            s.opacity = min(1, f.sparkle * 2)
            s.fill(ColorinoMark.sparklePath, with: .color(Brand.berry))
        }

        if let tip = f.rinoTip {
            var r = rino
            r.translateBy(x: tip.x, y: tip.y)
            r.rotate(by: .degrees(35 + f.rinoWave))
            r.scaleBy(x: 0.8, y: 0.8)
            RinoSplashArt.drawRino(in: &r)
        }
    }

    private func run() async {
        // Turned off in the parent area: hand straight over to Home from the launch frame.
        guard forced != nil || settings.openingAnimation else { return finish() }
        let chosen = forced ?? (reduceMotion ? .still : .full)
        // The launch frame stays up while the app finishes loading (a first
        // launch after install can block the main thread for seconds), then
        // the show plays from its first frame.
        if chosen == .full { await SplashClock.waitUntilSmooth() }
        guard !finished else { return }
        clock.start(at: Date())
        variant = chosen
        Task { await playCues(chosen) }
        guard !hold else { return }
        // Show time, not wall time; but never more than twice the show in real time.
        let exit = RinoSplashTimeline.exit(chosen)
        let realLimit = Date().addingTimeInterval(2 * exit / 1000)
        while clock.advance(to: Date()) < exit, Date() < realLimit, !finished {
            try? await Task.sleep(for: .milliseconds(16))
        }
        finish()
    }

    /// Plays each cue at its time, stopping as soon as the splash is skipped or ends.
    private func playCues(_ variant: SplashVariant) async {
        for (at, effect, volume) in RinoSplashTimeline.sound(variant).sorted(by: { $0.0 < $1.0 }) {
            // Follow the show clock, so a stall delays the sound with the picture.
            while !finished, clock.advance(to: Date()) < at * RinoSplashTimeline.pace {
                try? await Task.sleep(for: .milliseconds(16))
            }
            guard !finished else { return }
            sound.play(effect, volume: volume)
        }
    }

    /// A tap cuts the sounds off; at the natural end the last one is left to ring out.
    private func finish(skipped: Bool = false) {
        guard !finished else { return }
        finished = true
        if skipped { sound.stop([.scribble, .boing, .twinkle]) }
        onFinish()
    }
}
