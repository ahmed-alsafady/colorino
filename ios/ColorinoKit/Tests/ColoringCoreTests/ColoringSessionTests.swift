import Testing
@testable import ColoringCore

@Suite("Coloring session: commands, undo and redo")
struct ColoringSessionTests {
    let mint = RGBColor(hex: "#A8E6CF")!
    let lavender = RGBColor(hex: "#B9A7F5")!

    func stroke(_ region: String, tool: Stroke.Tool = .brush) -> Stroke {
        Stroke(tool: tool, regionID: region, color: tool == .brush ? mint : nil, width: 10, points: [1, 2, 3, 4])
    }

    @Test func fillThenUndoRedo() {
        var s = ColoringSession()
        #expect(s.fill(region: "body", with: mint))
        #expect(s.fill(region: "body", with: lavender))
        #expect(s.state.fills["body"] == lavender)
        s.undo()
        #expect(s.state.fills["body"] == mint)
        s.undo()
        #expect(s.state.fills["body"] == nil)
        #expect(!s.canUndo)
        s.redo()
        s.redo()
        #expect(s.state.fills["body"] == lavender)
        #expect(!s.canRedo)
    }

    @Test func sameColorRecordsNothing() {
        var s = ColoringSession()
        s.fill(region: "head", with: mint)
        #expect(!s.fill(region: "head", with: mint))
        #expect(s.undoStack.count == 1)
    }

    @Test func eraserTapClearsAndIsUndoable() {
        var s = ColoringSession()
        #expect(!s.clearFill(region: "tail"))
        s.fill(region: "tail", with: mint)
        #expect(s.clearFill(region: "tail"))
        #expect(s.state.fills["tail"] == nil)
        s.undo()
        #expect(s.state.fills["tail"] == mint)
    }

    @Test func resetIsUndoable() {
        var s = ColoringSession()
        s.fill(region: "body", with: mint)
        s.add(stroke("body"))
        let before = s.state
        #expect(s.reset())
        #expect(s.state == .empty)
        #expect(!s.reset())
        s.undo()
        #expect(s.state == before)
    }

    @Test func newCommandClearsRedo() {
        var s = ColoringSession()
        s.fill(region: "body", with: mint)
        s.undo()
        #expect(s.canRedo)
        s.fill(region: "head", with: mint)
        #expect(!s.canRedo)
    }

    @Test func historyKeepsLast100() {
        var s = ColoringSession()
        for i in 0 ..< 150 { s.add(stroke("r\(i % 3)")) }
        #expect(s.undoStack.count == 100)
        while s.undo() {}
        #expect(s.state.strokes.count == 50)
    }

    @Test("random command sequences undo to the start and redo to the end", arguments: [1, 2, 3, 42, 2026] as [UInt64])
    func randomReplay(seed: UInt64) {
        var rng = SplitMix64(state: seed)
        let regions = ["tail", "body", "belly", "spots", "feet", "head", "eyes"]
        let colors = ["#A8E6CF", "#B9A7F5", "#FFBFA8", "#FFE49A", "#A9DDF5"].map { RGBColor(hex: $0)! }
        var s = ColoringSession(state: ArtworkState(fills: ["body": colors[0]]))
        let start = s.state
        var performed = 0
        for _ in 0 ..< 80 {
            let region = regions.randomElement(using: &rng)!
            switch Int.random(in: 0 ..< 10, using: &rng) {
            case 0 ..< 4: if s.fill(region: region, with: colors.randomElement(using: &rng)!) { performed += 1 }
            case 4 ..< 6: if s.clearFill(region: region) { performed += 1 }
            case 6 ..< 9:
                s.add(stroke(region, tool: Bool.random(using: &rng) ? .brush : .eraser))
                performed += 1
            default: if s.reset() { performed += 1 }
            }
        }
        let end = s.state
        #expect(s.undoStack.count == min(performed, 100))
        var undone = 0
        while s.undo() { undone += 1 }
        if performed <= 100 { #expect(s.state == start) }
        #expect(undone == min(performed, 100))
        while s.redo() {}
        #expect(s.state == end)
    }
}
