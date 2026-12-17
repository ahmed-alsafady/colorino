import XCTest

/// Milestone 01 step 6: tapping each region with a chosen color fills it.
/// Regions are found through their accessibility elements, which sit at a
/// label point inside each region; the tap itself goes through the canvas's
/// real tap-to-fill path.
final class ColoringUITests: XCTestCase {
    static let regions = ["tail", "body", "belly", "spots", "feet", "head", "eyes"]
    static let swatches: [(id: String, hex: String)] = [
        ("strawberry", "#FFADAD"), ("peach", "#FFD6A5"), ("lemon", "#FDFFB6"), ("mint", "#CAFFBF"),
    ]

    @MainActor
    func testTappingEachRegionFillsItWithTheChosenColor() throws {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(element(app, "region.body").waitForExistence(timeout: 15), "coloring page did not appear")

        for (index, id) in Self.regions.enumerated() {
            let swatch = Self.swatches[index % Self.swatches.count]
            app.buttons["palette.\(swatch.id)"].tap()

            let region = element(app, "region.\(id)")
            XCTAssertEqual(region.value as? String, "not colored", "\(id) starts uncolored")
            region.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            XCTAssertEqual(region.value as? String, swatch.hex, "\(id) is filled with \(swatch.id)")
        }
    }

    @MainActor
    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }
}
