/// What the child sees and edits: region fills plus ordered strokes.
public struct ArtworkState: Equatable, Sendable {
    public var fills: [String: RGBColor]
    public var strokes: [Stroke]

    public init(fills: [String: RGBColor] = [:], strokes: [Stroke] = []) {
        self.fills = fills
        self.strokes = strokes
    }

    public static let empty = ArtworkState()
}

/// An undoable edit (spec/artwork-format-v1.md §4).
public enum EditCommand: Equatable, Sendable {
    case fill(region: String, from: RGBColor?, to: RGBColor)
    case clearFill(region: String, from: RGBColor)
    case addStroke(Stroke)
    case reset(previous: ArtworkState)

    func apply(to state: inout ArtworkState) {
        switch self {
        case let .fill(region, _, to):
            state.fills[region] = to
        case let .clearFill(region, _):
            state.fills[region] = nil
        case let .addStroke(stroke):
            state.strokes.append(stroke)
        case .reset:
            state = .empty
        }
    }

    func revert(_ state: inout ArtworkState) {
        switch self {
        case let .fill(region, from, _):
            state.fills[region] = from
        case let .clearFill(region, from):
            state.fills[region] = from
        case .addStroke:
            state.strokes.removeLast()
        case let .reset(previous):
            state = previous
        }
    }
}

/// The current artwork state with its undo and redo history for one coloring
/// session. History is not saved: after a restart, undo starts empty.
public struct ColoringSession: Equatable, Sendable {
    public static let historyLimit = 100

    public private(set) var state: ArtworkState
    public private(set) var undoStack: [EditCommand] = []
    public private(set) var redoStack: [EditCommand] = []

    public init(state: ArtworkState = .empty) {
        self.state = state
    }

    public var canUndo: Bool { !undoStack.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }

    /// Colors a region. Returns false (and records nothing) when it already has that color.
    @discardableResult
    public mutating func fill(region: String, with color: RGBColor) -> Bool {
        let current = state.fills[region]
        guard current != color else { return false }
        perform(.fill(region: region, from: current, to: color))
        return true
    }

    /// Returns a region to its default color (eraser tap). Returns false when it was not filled.
    @discardableResult
    public mutating func clearFill(region: String) -> Bool {
        guard let current = state.fills[region] else { return false }
        perform(.clearFill(region: region, from: current))
        return true
    }

    public mutating func add(_ stroke: Stroke) {
        perform(.addStroke(stroke))
    }

    /// Clears everything. Returns false when there is nothing to clear. Still undoable.
    @discardableResult
    public mutating func reset() -> Bool {
        guard state != .empty else { return false }
        perform(.reset(previous: state))
        return true
    }

    @discardableResult
    public mutating func undo() -> Bool {
        guard let command = undoStack.popLast() else { return false }
        command.revert(&state)
        redoStack.append(command)
        return true
    }

    @discardableResult
    public mutating func redo() -> Bool {
        guard let command = redoStack.popLast() else { return false }
        command.apply(to: &state)
        undoStack.append(command)
        return true
    }

    private mutating func perform(_ command: EditCommand) {
        command.apply(to: &state)
        undoStack.append(command)
        if undoStack.count > Self.historyLimit { undoStack.removeFirst(undoStack.count - Self.historyLimit) }
        redoStack.removeAll()
    }
}
