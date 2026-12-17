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
        app.launchArguments = ["--reset-artworks", "--language", "en"]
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

    /// Taps at the element's centre without XCUITest's hittability check,
    /// which can refuse SwiftUI Menu buttons in a bar.
    @MainActor
    private func tapCenter(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 5))
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    @MainActor
    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// Step 8: several undos and redos, and reset with confirmation.
    @MainActor
    func testUndoRedoAndResetWithConfirmation() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--reset-artworks", "--language", "en"]
        app.launch()
        XCTAssertTrue(element(app, "region.body").waitForExistence(timeout: 15))

        func value(_ id: String) -> String? { element(app, "region.\(id)").value as? String }
        func fill(_ id: String, with swatch: (id: String, hex: String)) {
            app.buttons["palette.\(swatch.id)"].tap()
            element(app, "region.\(id)").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
        let (a, b, c) = (Self.swatches[0], Self.swatches[1], Self.swatches[2])
        fill("body", with: a)
        fill("head", with: b)
        fill("body", with: c)
        XCTAssertEqual(value("body"), c.hex)

        let undo = app.buttons["history.undo"], redo = app.buttons["history.redo"]
        undo.tap()
        XCTAssertEqual(value("body"), a.hex)
        undo.tap()
        XCTAssertEqual(value("head"), "not colored")
        XCTAssertEqual(value("body"), a.hex)
        redo.tap()
        XCTAssertEqual(value("head"), b.hex)
        redo.tap()
        XCTAssertEqual(value("body"), c.hex)
        XCTAssertFalse(redo.isEnabled)

        // Cancelling the confirmation keeps the picture.
        app.buttons["history.reset"].tap()
        let keep = app.buttons["Keep coloring"].firstMatch
        XCTAssertTrue(keep.waitForExistence(timeout: 5))
        keep.tap()
        XCTAssertEqual(value("body"), c.hex)

        app.buttons["history.reset"].tap()
        let confirm = app.buttons["Start over"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertEqual(value("body"), "not colored")
        XCTAssertEqual(value("head"), "not colored")

        undo.tap()
        XCTAssertEqual(value("body"), c.hex)
        XCTAssertEqual(value("head"), b.hex)
    }

    /// Step 9: coloring survives the app being terminated and relaunched.
    @MainActor
    func testColoringIsRestoredAfterRelaunch() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--reset-artworks", "--language", "en"]
        app.launch()
        XCTAssertTrue(element(app, "region.body").waitForExistence(timeout: 15))
        app.buttons["palette.\(Self.swatches[1].id)"].tap()
        element(app, "region.head").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertEqual(element(app, "region.head").value as? String, Self.swatches[1].hex)

        // Autosave runs one second after the last change.
        sleep(3)
        app.terminate()

        app.launchArguments = []
        app.launch()
        let head = element(app, "region.head")
        XCTAssertTrue(head.waitForExistence(timeout: 15))
        XCTAssertEqual(head.value as? String, Self.swatches[1].hex)
        XCTAssertEqual(element(app, "region.body").value as? String, "not colored")
    }

    /// Step 11: Arabic labels and right-to-left layout, without mirroring the page.
    @MainActor
    func testArabicLabelsAndRightToLeftLayout() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--reset-artworks", "--language", "ar"]
        app.launch()
        let head = element(app, "region.head")
        XCTAssertTrue(head.waitForExistence(timeout: 15))
        XCTAssertEqual(head.label, "الرأس")
        XCTAssertEqual(app.buttons["history.undo"].label, "تراجع")

        // Toolbar runs right to left: Undo sits on the right, Clear on the left.
        XCTAssertGreaterThan(app.buttons["history.undo"].frame.minX, app.buttons["history.reset"].frame.minX)
        // The page is not mirrored: the head (top right of the dinosaur) stays right of the tail.
        XCTAssertGreaterThan(head.frame.midX, element(app, "region.tail").frame.midX)
        // Palette order is not mirrored either.
        XCTAssertLessThan(app.buttons["palette.strawberry"].frame.minX, app.buttons["palette.peach"].frame.minX)
        XCTAssertEqual(app.buttons["palette.strawberry"].label, "فراولة")

        // Tapping still fills in Arabic.
        app.buttons["palette.mint"].tap()
        head.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertEqual(head.value as? String, "#CAFFBF")
    }

    /// Step 11: switching language applies at once and is remembered.
    @MainActor
    func testLanguageSwitchAppliesImmediatelyAndPersists() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--reset-artworks", "--language", "en"]
        app.launch()
        let head = element(app, "region.head")
        XCTAssertTrue(head.waitForExistence(timeout: 15))
        XCTAssertEqual(head.label, "Head")
        let englishUndoX = app.buttons["history.undo"].frame.minX

        tapCenter(app.buttons["language.menu"])
        let arabic = app.buttons["العربية"].firstMatch
        XCTAssertTrue(arabic.waitForExistence(timeout: 5))
        arabic.tap()

        XCTAssertTrue(app.buttons["تراجع"].waitForExistence(timeout: 5))
        XCTAssertEqual(head.label, "الرأس")
        XCTAssertGreaterThan(app.buttons["history.undo"].frame.minX, englishUndoX)

        // Relaunch without forcing a language: the saved choice wins.
        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(element(app, "region.head").waitForExistence(timeout: 15))
        XCTAssertEqual(element(app, "region.head").label, "الرأس")

        // Leave the simulator in English for other tests.
        tapCenter(app.buttons["language.menu"])
        let english = app.buttons["English"].firstMatch
        XCTAssertTrue(english.waitForExistence(timeout: 5))
        english.tap()
    }
}
