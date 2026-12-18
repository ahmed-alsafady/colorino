import Foundation

/// Decides what each touch on the coloring canvas does (spec/svg-profile-v1.md
/// §9.1): one touch is the tool (tap or stroke), two fingers pinch and pan,
/// and an Apple Pencil wins over fingers so a resting palm never paints.
/// Pure logic over touch ids, checked against
/// spec/fixtures/gestures/touch-routing.json; the view reads the locations.
public struct TouchRouter<ID: Hashable & Sendable>: Sendable {
    public enum Kind: Sendable {
        case finger, pencil
    }

    public enum Action: Equatable, Sendable {
        /// The one-touch tool starts with this touch (tap or stroke).
        case begin(ID)
        case move(ID)
        case end(ID)
        /// Drop the tool's touch without a tap or a stroke.
        case cancel(ID)
        /// A pinch starts, or restarts, with these two fingers.
        case pinch(ID, ID)
        case pinchMove(ID, ID)
        case pinchEnd
    }

    /// Seconds after the Pencil lifts during which one finger does not paint.
    public static var defaultPencilGrace: TimeInterval { 3 }

    public var pencilGrace: TimeInterval
    /// The system "only draw with Apple Pencil" setting.
    public var pencilOnly: Bool

    private var primary: ID?
    private var fingers: [ID] = []
    private var ignored: Set<ID> = []
    private var pinching = false
    private var pencil: ID?
    private var pencilSeen = false
    private var pencilLiftedAt: TimeInterval?

    public init(pencilGrace: TimeInterval = Self.defaultPencilGrace, pencilOnly: Bool = false) {
        self.pencilGrace = pencilGrace
        self.pencilOnly = pencilOnly
    }

    private func fingersBlocked(at time: TimeInterval) -> Bool {
        guard pencilSeen else { return false }
        if pencil != nil || pencilOnly { return true }
        guard let lifted = pencilLiftedAt else { return false }
        return time - lifted < pencilGrace
    }

    private var pair: (ID, ID)? {
        fingers.count >= 2 ? (fingers[0], fingers[1]) : nil
    }

    public mutating func down(_ touch: ID, kind: Kind, at time: TimeInterval) -> [Action] {
        var out: [Action] = []
        if kind == .pencil {
            guard pencil == nil else { return out }
            pencil = touch
            pencilSeen = true
            if pinching {
                pinching = false
                out.append(.pinchEnd)
            } else if let primary {
                out.append(.cancel(primary))
            }
            ignored.formUnion(fingers)
            fingers = []
            primary = touch
            out.append(.begin(touch))
            return out
        }
        if pencil != nil {
            ignored.insert(touch)
            return out
        }
        let blocked = fingersBlocked(at: time)
        fingers.append(touch)
        if let (a, b) = pair {
            if !pinching {
                if let primary { out.append(.cancel(primary)) }
                primary = nil
                pinching = true
            }
            out.append(.pinch(a, b))
        } else if !pinching, !blocked {
            primary = touch
            out.append(.begin(touch))
        }
        return out
    }

    public mutating func move(_ touch: ID) -> [Action] {
        if pinching {
            guard let (a, b) = pair, fingers.contains(touch) else { return [] }
            return [.pinchMove(a, b)]
        }
        return touch == primary ? [.move(touch)] : []
    }

    public mutating func up(_ touch: ID, at time: TimeInterval) -> [Action] {
        lift(touch, at: time, cancelled: false)
    }

    public mutating func cancel(_ touch: ID, at time: TimeInterval) -> [Action] {
        lift(touch, at: time, cancelled: true)
    }

    private mutating func lift(_ touch: ID, at time: TimeInterval, cancelled: Bool) -> [Action] {
        var out: [Action] = []
        if touch == pencil {
            pencil = nil
            pencilLiftedAt = time
        }
        if touch == primary {
            out.append(cancelled ? .cancel(touch) : .end(touch))
            primary = nil
        }
        ignored.remove(touch)
        let wasFinger = fingers.contains(touch)
        fingers.removeAll { $0 == touch }
        if pinching, wasFinger {
            if fingers.isEmpty {
                pinching = false
                out.append(.pinchEnd)
            } else if let (a, b) = pair {
                out.append(.pinch(a, b))
            }
        }
        return out
    }
}
