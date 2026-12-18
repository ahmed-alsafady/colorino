import XCTest

/// Coloring-screen behaviour. Regions are found through their accessibility
/// elements, which sit at a label point inside each region; the tap itself
/// goes through the canvas's real tap-to-fill path.
final class ColoringUITests: XCTestCase {
    static let regions = ["tail", "body", "belly", "spots", "feet", "head", "eyes"]
    static let swatches: [(id: String, hex: String)] = [
        ("red", "#E63946"), ("pink", "#FF8FB1"), ("orange", "#FF8A3D"), ("peach", "#FFBFA8"),
    ]

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    static func launch(_ extra: [String] = [], page: String? = "dinosaur_001", reset: Bool = true, language: String? = "en") -> XCUIApplication {
        let app = XCUIApplication()
        var args = ["--no-splash"]
        if reset { args.append("--reset-artworks") }
        if let language { args += ["--language", language] }
        if let page { args += ["--open-page", page] }
        app.launchArguments = args + extra
        app.launch()
        return app
    }

    @MainActor
    static func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    @MainActor
    static func tapCenter(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 5), "\(element) missing")
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    @MainActor
    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        Self.element(app, identifier)
    }

    @MainActor
    func testTappingEachRegionFillsItWithTheChosenColor() throws {
        let app = Self.launch()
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

    /// Coloring the last region of a page brings Rino out to cheer, and the
    /// child can keep coloring.
    @MainActor
    func testFinishingAPageCelebrates() throws {
        let app = Self.launch(["--celebration-hold"])
        XCTAssertTrue(element(app, "region.body").waitForExistence(timeout: 15))
        for id in Self.regions.dropLast() {
            Self.tapCenter(element(app, "region.\(id)"))
        }
        XCTAssertFalse(element(app, "celebration").exists, "Celebrated before the page was finished")
        Self.tapCenter(element(app, "region.\(Self.regions.last!)"))
        let celebration = element(app, "celebration")
        XCTAssertTrue(celebration.waitForExistence(timeout: 5), "No celebration when the page was finished")
        XCTAssertEqual(celebration.label.contains("You did it!"), true)
        celebration.tap()
        XCTAssertTrue(celebration.waitForNonExistence(timeout: 5), "A tap did not dismiss the celebration")
    }

    /// The page background is a target too (spec/svg-profile-v1.md §8.1),
    /// and filling it leaves the regions alone.
    @MainActor
    func testPageBackgroundCanBeColored() throws {
        let app = Self.launch()
        let background = element(app, "region.background")
        XCTAssertTrue(background.waitForExistence(timeout: 15))
        XCTAssertEqual(background.label, "Page background")
        XCTAssertEqual(background.value as? String, "not colored")

        app.buttons["palette.\(Self.swatches[2].id)"].tap()
        background.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertEqual(background.value as? String, Self.swatches[2].hex)
        XCTAssertEqual(element(app, "region.body").value as? String, "not colored")

        // Undo brings the white page back.
        app.buttons["history.undo"].tap()
        XCTAssertEqual(background.value as? String, "not colored")
    }

    @MainActor
    func testUndoRedoAndResetWithConfirmation() throws {
        let app = Self.launch()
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

    @MainActor
    func testColoringIsRestoredAfterRelaunch() throws {
        let app = Self.launch()
        XCTAssertTrue(element(app, "region.body").waitForExistence(timeout: 15))
        app.buttons["palette.\(Self.swatches[1].id)"].tap()
        element(app, "region.head").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertEqual(element(app, "region.head").value as? String, Self.swatches[1].hex)

        // Autosave runs one second after the last change.
        sleep(3)
        app.terminate()

        let again = Self.launch(reset: false)
        let head = element(again, "region.head")
        XCTAssertTrue(head.waitForExistence(timeout: 15))
        XCTAssertEqual(head.value as? String, Self.swatches[1].hex)
        XCTAssertEqual(element(again, "region.body").value as? String, "not colored")
    }

    /// Arabic labels and right-to-left layout, without mirroring the page.
    @MainActor
    func testArabicLabelsAndRightToLeftLayout() throws {
        let app = Self.launch(language: "ar")
        let head = element(app, "region.head")
        XCTAssertTrue(head.waitForExistence(timeout: 15))
        XCTAssertEqual(head.label, "الرأس")
        XCTAssertEqual(element(app, "region.background").label, "خلفية الصفحة")
        XCTAssertEqual(app.buttons["history.undo"].label, "تراجع")
        XCTAssertTrue(app.staticTexts["الديناصور اللطيف"].exists)

        // Tool row runs right to left: Undo sits right of Clear; Back is on the right.
        XCTAssertGreaterThan(app.buttons["history.undo"].frame.minX, app.buttons["history.reset"].frame.minX)
        XCTAssertGreaterThan(app.buttons["nav.back"].frame.minX, app.buttons["coloring.print"].frame.minX)
        // The page is not mirrored: the head (top right of the dinosaur) stays right of the tail.
        XCTAssertGreaterThan(head.frame.midX, element(app, "region.tail").frame.midX)
        // Palette order is not mirrored either.
        XCTAssertLessThan(app.buttons["palette.red"].frame.minX, app.buttons["palette.pink"].frame.minX)
        XCTAssertEqual(app.buttons["palette.red"].label, "أحمر")

        // Tapping still fills in Arabic.
        app.buttons["palette.orange"].tap()
        head.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertEqual(head.value as? String, "#FF8A3D")
    }

    /// The title has its own space: it never runs under the bar's buttons.
    @MainActor
    func testTitleDoesNotOverlapTheButtons() throws {
        let app = Self.launch(page: "rocket_001")
        let title = app.staticTexts["Space Rocket"]
        XCTAssertTrue(title.waitForExistence(timeout: 15))
        for id in ["nav.back", "sound.toggle", "coloring.print"] {
            let button = element(app, id)
            XCTAssertTrue(button.exists, id)
            XCTAssertFalse(title.frame.intersects(button.frame), "title overlaps \(id)")
        }
    }

    @MainActor
    func testSoundToggleIsRemembered() throws {
        let app = Self.launch()
        let toggle = element(app, "sound.toggle")
        XCTAssertTrue(toggle.waitForExistence(timeout: 15))
        if toggle.label == "Sound off" { toggle.tap() }
        XCTAssertEqual(toggle.label, "Sound on")
        toggle.tap()
        XCTAssertEqual(toggle.label, "Sound off")
        app.terminate()

        let again = Self.launch(reset: false)
        let after = element(again, "sound.toggle")
        XCTAssertTrue(after.waitForExistence(timeout: 15))
        XCTAssertEqual(after.label, "Sound off")
        after.tap() // leave sound on for other runs
        XCTAssertEqual(after.label, "Sound on")
    }
}
