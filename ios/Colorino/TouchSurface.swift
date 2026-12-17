import SwiftUI
import UIKit

/// Raw touch input for the coloring canvas. UIKit gives coalesced touches
/// (smoother strokes) and exact control over one- versus two-finger input,
/// which SwiftUI gestures do not (spec/svg-profile-v1.md §9).
struct TouchSurface: UIViewRepresentable {
    struct Handlers {
        var began: @MainActor (CGPoint, TimeInterval) -> Void
        var moved: @MainActor ([CGPoint]) -> Void
        var ended: @MainActor (CGPoint, TimeInterval) -> Void
        var cancelled: @MainActor () -> Void
        var twoFingerBegan: @MainActor (_ centroid: CGPoint, _ spread: CGFloat) -> Void
        var twoFingerChanged: @MainActor (_ centroid: CGPoint, _ spread: CGFloat) -> Void
        var twoFingerEnded: @MainActor () -> Void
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

    final class TouchView: UIView {
        var handlers: Handlers?
        private var active: [UITouch] = []
        private var twoFinger = false
        private var primary: UITouch?

        override init(frame: CGRect) {
            super.init(frame: frame)
            isMultipleTouchEnabled = true
            backgroundColor = .clear
            isAccessibilityElement = false
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("not used") }

        private func pair() -> (CGPoint, CGFloat)? {
            guard active.count >= 2 else { return nil }
            let a = active[0].location(in: self), b = active[1].location(in: self)
            return (CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), max(1, hypot(a.x - b.x, a.y - b.y)))
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            active.append(contentsOf: touches)
            if active.count >= 2 {
                if !twoFinger {
                    if primary != nil { handlers?.cancelled() }
                    primary = nil
                    twoFinger = true
                }
                if let (c, s) = pair() { handlers?.twoFingerBegan(c, s) }
            } else if !twoFinger, let touch = touches.first {
                primary = touch
                handlers?.began(touch.location(in: self), touch.timestamp)
            }
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            if twoFinger {
                if let (c, s) = pair() { handlers?.twoFingerChanged(c, s) }
            } else if let primary, touches.contains(primary) {
                let samples = event?.coalescedTouches(for: primary) ?? [primary]
                handlers?.moved(samples.map { $0.location(in: self) })
            }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let primary, touches.contains(primary), !twoFinger {
                handlers?.ended(primary.location(in: self), primary.timestamp)
                self.primary = nil
            }
            finish(touches)
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let primary, touches.contains(primary), !twoFinger {
                handlers?.cancelled()
                self.primary = nil
            }
            finish(touches)
        }

        private func finish(_ touches: Set<UITouch>) {
            active.removeAll { touches.contains($0) }
            if twoFinger {
                if active.isEmpty {
                    twoFinger = false
                    handlers?.twoFingerEnded()
                } else if let (c, s) = pair() {
                    // A finger lifted or landed: restart from the new pair.
                    handlers?.twoFingerBegan(c, s)
                }
            }
        }
    }
}
