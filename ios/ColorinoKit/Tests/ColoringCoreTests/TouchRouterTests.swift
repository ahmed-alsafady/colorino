import Foundation
import Testing
@testable import ColoringCore

@Suite("Touch routing (spec/fixtures/gestures/touch-routing.json)")
struct TouchRouterTests {
    static let data = try! Fixtures.json("gestures/touch-routing.json").objectValue!
    static let grace = data["pencil_grace"]!.numberValue!
    static let cases = data["cases"]!.arrayValue!.map { $0.objectValue! }
    static let ids = cases.map { $0["id"]!.stringValue! }

    static func format(_ action: TouchRouter<String>.Action) -> String {
        switch action {
        case let .begin(t): "begin \(t)"
        case let .move(t): "move \(t)"
        case let .end(t): "end \(t)"
        case let .cancel(t): "cancel \(t)"
        case let .pinch(a, b): "pinch \(a) \(b)"
        case let .pinchMove(a, b): "pinch-move \(a) \(b)"
        case .pinchEnd: "pinch-end"
        }
    }

    @Test("fixture case", arguments: ids)
    func fixtureCase(id: String) throws {
        let c = try #require(Self.cases.first { $0["id"]?.stringValue == id })
        var router = TouchRouter<String>(pencilGrace: Self.grace, pencilOnly: c["pencil_only"]?.boolValue ?? false)
        var actions: [String] = []
        for event in c["events"]!.arrayValue! {
            let e = event.arrayValue!
            let type = e[0].stringValue!, touch = e[1].stringValue!
            let produced: [TouchRouter<String>.Action]
            switch type {
            case "down":
                let kind: TouchRouter<String>.Kind = e[2].stringValue == "pencil" ? .pencil : .finger
                produced = router.down(touch, kind: kind, at: e[3].numberValue!)
            case "move":
                produced = router.move(touch)
            case "up":
                produced = router.up(touch, at: e[2].numberValue!)
            case "cancel":
                produced = router.cancel(touch, at: e[2].numberValue!)
            default:
                Issue.record("unknown event \(type)")
                produced = []
            }
            actions += produced.map(Self.format)
        }
        let expected = c["actions"]!.arrayValue!.map { $0.stringValue! }
        #expect(actions == expected)
    }
}
