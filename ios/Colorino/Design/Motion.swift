import SwiftUI

// Small, springy moments (docs/BRAND.md §8). Each one is skipped or reduced
// to a fade under Reduce Motion, never blocks the child, and never loops
// forever on screen.

// MARK: - Celebration when a page is finished

/// Confetti falls and Rino pops up to cheer when every region of a page is
/// colored. It lets touches through and goes away by itself within 1.5 s,
/// or straight away on a tap.
struct CelebrationOverlay: View {
    let text: String
    let onDone: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    @State private var shown = false

    /// UI tests only (`--celebration-hold`): the confetti keeps the app busy,
    /// so a test could miss a celebration that leaves by itself.
    @MainActor static var holdUntilTapped = false

    private static let pieces: [ConfettiPiece] = (0 ..< 36).map { ConfettiPiece(seed: $0) }
    private static let duration = 1.2

    var body: some View {
        ZStack(alignment: .bottom) {
            if !reduceMotion {
                TimelineView(.animation(paused: Self.holdUntilTapped)) { timeline in
                    let t = Self.holdUntilTapped ? 0.3 : timeline.date.timeIntervalSince(start)
                    Canvas { ctx, size in
                        for piece in Self.pieces {
                            piece.draw(in: &ctx, size: size, time: t, total: Self.duration)
                        }
                    }
                }
                .allowsHitTesting(false)
            }
            HStack(alignment: .bottom, spacing: Brand.Spacing.s) {
                Image("Rino")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 96, height: 96)
                    .rotationEffect(.degrees(shown && !reduceMotion ? -8 : 0))
                Text(text)
                    .brandFont(.title)
                    .foregroundStyle(Brand.plum)
                    .padding(.horizontal, Brand.Spacing.l)
                    .padding(.vertical, Brand.Spacing.m)
                    .background(StickerBackground(fill: Brand.white, edge: Brand.neutralEdge, radius: Brand.Radius.tile))
                    .padding(.bottom, 40)
            }
            .scaleEffect(shown || reduceMotion ? 1 : 0.4, anchor: .bottom)
            .offset(y: shown || reduceMotion ? 0 : 160)
            .opacity(shown ? 1 : 0)
            .padding(.bottom, 150)
            .onTapGesture { onDone() }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("celebration")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task {
            start = Date()
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : Brand.spring) { shown = true }
            guard !Self.holdUntilTapped else { return }
            try? await Task.sleep(for: .seconds(Self.duration))
            withAnimation(.easeIn(duration: 0.25)) { shown = false }
            try? await Task.sleep(for: .milliseconds(260))
            onDone()
        }
    }
}

/// One confetti piece: its start, drift, spin and color come from its index,
/// so the burst looks the same every time and costs nothing to plan.
private struct ConfettiPiece {
    let x: Double
    let delay: Double
    let speed: Double
    let sway: Double
    let spin: Double
    let color: Color
    let round: Bool

    init(seed: Int) {
        func unit(_ k: Int) -> Double {
            let v = sin(Double(seed * 12 + k) * 78.233) * 43758.5453
            return v - v.rounded(.down)
        }
        x = unit(1)
        delay = unit(2) * 0.5
        speed = 0.55 + unit(3) * 0.45
        sway = 10 + unit(4) * 24
        spin = (unit(5) - 0.5) * 12
        color = [Brand.grape, Brand.tangerine, Brand.sunny, Brand.berry, Brand.teal, Brand.ocean][seed % 6]
        round = seed % 3 == 0
    }

    func draw(in ctx: inout GraphicsContext, size: CGSize, time: Double, total: Double) {
        let t = time - delay
        guard t > 0, t < total else { return }
        let y = -20 + t * speed * size.height * 0.7
        let px = x * size.width + sin(t * 4 + x * 9) * sway
        let fade = min(1, (total - t) / 0.4)
        var piece = ctx
        piece.opacity = fade
        piece.translateBy(x: px, y: y)
        piece.rotate(by: .radians(t * spin))
        let rect = round ? CGRect(x: -5, y: -5, width: 10, height: 10) : CGRect(x: -7, y: -3.5, width: 14, height: 7)
        piece.fill(round ? Path(ellipseIn: rect) : Path(roundedRect: rect, cornerRadius: 2), with: .color(color))
    }
}

// MARK: - Cards that hop in

/// Cards spring up one after another the first time a screen shows them.
private struct PopIn: ViewModifier {
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        let visible = shown || reduceMotion
        content
            .scaleEffect(visible ? 1 : 0.86)
            .offset(y: visible ? 0 : 26)
            .opacity(visible ? 1 : 0)
            .onAppear {
                guard !shown, !reduceMotion else { return }
                withAnimation(.spring(response: 0.45, dampingFraction: 0.62).delay(Double(min(index, 6)) * 0.07)) {
                    shown = true
                }
            }
    }
}

extension View {
    /// Hops in with a spring, `index` cards after the first.
    func popIn(_ index: Int) -> some View {
        modifier(PopIn(index: index))
    }
}

// MARK: - Rino idling on Home

/// Rino on Home: every few seconds a little hop and a wave, and again on a tap.
struct IdleRino: View {
    var size: CGFloat = 76
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var beat = 0

    private struct Pose {
        var lift: CGFloat = 0
        var tilt: Double = 0
        var squash: CGFloat = 1
    }

    var body: some View {
        Image("Rino")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .keyframeAnimator(initialValue: Pose(), trigger: beat) { view, pose in
                view
                    .scaleEffect(x: 2 - pose.squash, y: pose.squash, anchor: .bottom)
                    .rotationEffect(.degrees(pose.tilt), anchor: .bottom)
                    .offset(y: -pose.lift)
            } keyframes: { _ in
                KeyframeTrack(\.squash) {
                    CubicKeyframe(0.9, duration: 0.12)
                    SpringKeyframe(1.06, duration: 0.2)
                    SpringKeyframe(1, duration: 0.3)
                }
                KeyframeTrack(\.lift) {
                    LinearKeyframe(0, duration: 0.12)
                    CubicKeyframe(14, duration: 0.18)
                    CubicKeyframe(0, duration: 0.2)
                }
                KeyframeTrack(\.tilt) {
                    LinearKeyframe(0, duration: 0.3)
                    CubicKeyframe(-12, duration: 0.15)
                    CubicKeyframe(10, duration: 0.18)
                    CubicKeyframe(-6, duration: 0.15)
                    CubicKeyframe(0, duration: 0.15)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { if !reduceMotion { beat += 1 } }
            .task {
                guard !reduceMotion else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(6))
                    if Task.isCancelled { break }
                    beat += 1
                }
            }
            .accessibilityHidden(true)
    }
}
