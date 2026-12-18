import ColoringCore
import SwiftUI
import UIKit

/// Raw touch input for the coloring canvas. UIKit gives coalesced touches
/// (smoother strokes, Pencil-rate samples), the touch type (finger or Apple
/// Pencil) and exact control over one- versus two-finger input, which
/// SwiftUI gestures do not. Which touch does what is decided by
/// `TouchRouter` (spec/svg-profile-v1.md §9.1); this view only reads
/// locations and forwards the router's actions.
struct TouchSurface: UIViewRepresentable {
    struct Handlers {
        var began: @MainActor (CGPoint, TimeInterval) -> Void
        var moved: @MainActor ([CGPoint]) -> Void
        var ended: @MainActor (CGPoint, TimeInterval) -> Void
        var cancelled: @MainActor () -> Void
        var twoFingerBegan: @MainActor (_ centroid: CGPoint, _ spread: CGFloat) -> Void
        var twoFingerChanged: @MainActor (_ centroid: CGPoint, _ spread: CGFloat) -> Void
        var twoFingerEnded: @MainActor () -> Void
        /// A Pencil double-tap or squeeze that the system setting maps to
        /// switching tools (ADR 016).
        var pencilSwitchTool: @MainActor () -> Void = {}
    }

    let handlers: Handlers

    func makeUIView(context: Context) -> TouchView {
        let view = TouchView()
        view.handlers = handlers
        return view
    }

    func updateUIView(_ view: TouchView, context: Context) {
        view.handlers = handlers
    }

    final class TouchView: UIView, UIPencilInteractionDelegate {
        typealias Router = TouchRouter<ObjectIdentifier>

        var handlers: Handlers?
        private var router = Router()
        private var touches: [ObjectIdentifier: UITouch] = [:]

        override init(frame: CGRect) {
            super.init(frame: frame)
            isMultipleTouchEnabled = true
            backgroundColor = .clear
            isAccessibilityElement = false
            let pencil = UIPencilInteraction()
            pencil.delegate = self
            addInteraction(pencil)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("not used") }

        // MARK: Touches

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            router.pencilOnly = Self.prefersPencilOnlyDrawing
            for touch in touches {
                let id = ObjectIdentifier(touch)
                self.touches[id] = touch
                let kind: Router.Kind = touch.type == .pencil ? .pencil : .finger
                perform(router.down(id, kind: kind, at: touch.timestamp), event: event)
            }
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            for touch in touches {
                perform(router.move(ObjectIdentifier(touch)), event: event)
            }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            for touch in touches {
                let id = ObjectIdentifier(touch)
                perform(router.up(id, at: touch.timestamp), event: event)
                self.touches[id] = nil
            }
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            for touch in touches {
                let id = ObjectIdentifier(touch)
                perform(router.cancel(id, at: touch.timestamp), event: event)
                self.touches[id] = nil
            }
        }

        private func perform(_ actions: [Router.Action], event: UIEvent?) {
            for action in actions {
                switch action {
                case let .begin(id):
                    guard let touch = touches[id] else { continue }
                    handlers?.began(touch.location(in: self), touch.timestamp)
                case let .move(id):
                    guard let touch = touches[id] else { continue }
                    let samples = event?.coalescedTouches(for: touch) ?? [touch]
                    handlers?.moved(samples.map { $0.location(in: self) })
                case let .end(id):
                    guard let touch = touches[id] else { continue }
                    handlers?.ended(touch.location(in: self), touch.timestamp)
                case .cancel:
                    handlers?.cancelled()
                case let .pinch(a, b):
                    if let (c, s) = pair(a, b) { handlers?.twoFingerBegan(c, s) }
                case let .pinchMove(a, b):
                    if let (c, s) = pair(a, b) { handlers?.twoFingerChanged(c, s) }
                case .pinchEnd:
                    handlers?.twoFingerEnded()
                }
            }
        }

        private func pair(_ a: ObjectIdentifier, _ b: ObjectIdentifier) -> (CGPoint, CGFloat)? {
            guard let ta = touches[a], let tb = touches[b] else { return nil }
            let p = ta.location(in: self), q = tb.location(in: self)
            return (CGPoint(x: (p.x + q.x) / 2, y: (p.y + q.y) / 2), max(1, hypot(p.x - q.x, p.y - q.y)))
        }

        // MARK: Apple Pencil double-tap and squeeze

        private static var prefersPencilOnlyDrawing: Bool {
            if #available(iOS 17.5, *) { return UIPencilInteraction.prefersPencilOnlyDrawing }
            return false
        }

        /// Only the "switch" actions change the tool; others (show palette,
        /// ignore, ...) do nothing here rather than something unexpected.
        private static func switches(_ action: UIPencilPreferredAction) -> Bool {
            action == .switchEraser || action == .switchPrevious
        }

        @available(iOS 17.5, *)
        func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveTap tap: UIPencilInteraction.Tap) {
            if Self.switches(UIPencilInteraction.preferredTapAction) { handlers?.pencilSwitchTool() }
        }

        @available(iOS 17.5, *)
        func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveSqueeze squeeze: UIPencilInteraction.Squeeze) {
            guard squeeze.phase == .ended else { return }
            if Self.switches(UIPencilInteraction.preferredSqueezeAction) { handlers?.pencilSwitchTool() }
        }

        @available(iOS, introduced: 12.1, deprecated: 17.5)
        func pencilInteractionDidTap(_ interaction: UIPencilInteraction) {
            // iOS 17.0–17.4 only; 17.5 and later call didReceiveTap instead.
            if #unavailable(iOS 17.5), Self.switches(UIPencilInteraction.preferredTapAction) {
                handlers?.pencilSwitchTool()
            }
        }
    }
}
