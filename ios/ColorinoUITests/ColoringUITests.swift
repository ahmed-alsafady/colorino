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

    /// Sound is off unless a test needs it (`sound: true`), so a run on a
    /// developer's Mac stays quiet.
    static let quiet = ["-colorino.soundEffects", "NO"]

    @MainActor
    static func launch(_ extra: [String] = [], page: String? = "dinosaur_001", reset: Bool = true, language: String? = "en", sound: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        var args = ["--no-splash"] + (sound ? [] : quiet)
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

    /// Chooses a crayon, scrolling the palette row when recent colors or
    /// page colors have pushed it off screen, as a child would.
    @MainActor
    static func choose(_ app: XCUIApplication, _ id: String) {
        let swatch = app.buttons["palette.\(id)"]
        XCTAssertTrue(swatch.waitForExistence(timeout: 5), "palette.\(id) missing")
        let palette = app.scrollViews.containing(.button, identifier: "palette.red").firstMatch
        // A frame check: asking an off-screen swatch whether it is hittable fails the test.
        var tries = 0
        while !palette.frame.contains(swatch.frame), tries < 6 {
            palette.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.5))
                .press(forDuration: 0.05, thenDragTo: palette.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.5)))
            tries += 1
        }
        swatch.tap()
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
            Self.choose(app, "\(swatch.id)")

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

    /// "Find missed spots" marks every region that is still empty, and only
    /// those; on a finished page the button rests.
    @MainActor
    func testFindMissedSpotsMarksOnlyEmptyRegions() throws {
        let app = Self.launch(["--celebration-hold"])
        XCTAssertTrue(element(app, "region.body").waitForExistence(timeout: 15))
        let colored = Array(Self.regions.dropLast(2))
        let empty = Array(Self.regions.suffix(2))
        for id in colored {
            Self.tapCenter(element(app, "region.\(id)"))
        }

        let button = element(app, "coloring.missedSpots")
        XCTAssertTrue(button.isEnabled)
        button.tap()
        let marker = element(app, "missed.\(empty[0])")
        XCTAssertTrue(marker.waitForExistence(timeout: 3), "\(empty[0]) is not marked")
        XCTAssertTrue(marker.label.hasPrefix("Missed spot"))
        // All the markers in one look, before the glow fades.
        let markers = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'missed.'"))
        let marked = Set(markers.allElementsBoundByIndex.map(\.identifier))
        XCTAssertEqual(marked, Set(empty.map { "missed.\($0)" }), "only the empty regions are marked")

        // Coloring a marked region stops its glow; the glow fades by itself.
        button.tap()
        XCTAssertTrue(marker.waitForExistence(timeout: 3))
        Self.tapCenter(element(app, "region.\(empty[0])"))
        XCTAssertTrue(element(app, "missed.\(empty[0])").waitForNonExistence(timeout: 3))
        XCTAssertTrue(element(app, "missed.\(empty[1])").waitForNonExistence(timeout: 8), "the glow did not fade")

        Self.tapCenter(element(app, "region.\(empty[1])"))
        let celebration = element(app, "celebration")
        XCTAssertTrue(celebration.waitForExistence(timeout: 5))
        celebration.tap()
        XCTAssertTrue(celebration.waitForNonExistence(timeout: 5))
        XCTAssertFalse(button.isEnabled, "nothing is left to find on a finished page")
    }

    /// The last colors put on a page wait at the front of the palette, newest
    /// first, and are still there after a relaunch.
    @MainActor
    func testRecentColorsComeFirstAndAreRemembered() throws {
        let app = Self.launch()
        XCTAssertTrue(element(app, "region.body").waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["palette.recent.0"].exists, "no recent colors before coloring")

        Self.choose(app, "red")
        Self.tapCenter(element(app, "region.body"))
        Self.choose(app, "pink")
        Self.tapCenter(element(app, "region.head"))
        // Choosing a color without using it does not make it recent.
        Self.choose(app, "orange")

        let first = app.buttons["palette.recent.0"], second = app.buttons["palette.recent.1"]
        XCTAssertTrue(first.waitForExistence(timeout: 3))
        XCTAssertEqual(first.label, "Pink")
        XCTAssertEqual(second.label, "Red")
        XCTAssertFalse(app.buttons["palette.recent.2"].exists)
        XCTAssertLessThan(first.frame.minX, app.buttons["palette.red"].frame.minX, "recent colors come first")

        // Tapping a recent color chooses it. Choosing orange may have scrolled
        // the palette past the recent colors: scroll back to them first.
        let palette = app.scrollViews.containing(.button, identifier: "palette.red").firstMatch
        var tries = 0
        while !palette.frame.contains(second.frame), tries < 6 {
            palette.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.5))
                .press(forDuration: 0.05, thenDragTo: palette.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.5)))
            tries += 1
        }
        second.tap()
        Self.tapCenter(element(app, "region.belly"))
        XCTAssertEqual(element(app, "region.belly").value as? String, "#E63946")
        XCTAssertEqual(app.buttons["palette.recent.0"].label, "Red")
        XCTAssertEqual(app.buttons["palette.recent.1"].label, "Pink")
        app.terminate()

        let again = Self.launch(reset: false)
        XCTAssertTrue(element(again, "region.body").waitForExistence(timeout: 15))
        XCTAssertEqual(again.buttons["palette.recent.0"].label, "Red")
        XCTAssertEqual(again.buttons["palette.recent.1"].label, "Pink")
    }

    /// "Show me" opens a colored example of the page in a corner card; a tap
    /// on the card puts it away. The child's own page stays untouched.
    @MainActor
    func testShowMeOpensAColoredExample() throws {
        let app = Self.launch(["--color-ideas", "on"])
        XCTAssertTrue(element(app, "region.body").waitForExistence(timeout: 15))
        let button = element(app, "coloring.colorIdea")
        XCTAssertTrue(button.exists)
        XCTAssertFalse(element(app, "colorIdea.preview").exists)

        button.tap()
        let card = element(app, "colorIdea.preview")
        XCTAssertTrue(card.waitForExistence(timeout: 3))
        XCTAssertEqual(card.label, "Color idea")
        XCTAssertEqual(element(app, "region.body").value as? String, "not colored", "the idea is not painted onto the page")

        card.tap()
        XCTAssertTrue(card.waitForNonExistence(timeout: 3))
        button.tap()
        XCTAssertTrue(card.waitForExistence(timeout: 3))
        // A tap at the button itself: while the card springs open, XCUITest's
        // own visibility check on the button can fail.
        Self.tapCenter(button)
        XCTAssertTrue(card.waitForNonExistence(timeout: 3), "the button puts it away too")
    }

    /// The light bulb in the palette opens this page's colors; choosing one
    /// colors with it like any crayon.
    @MainActor
    func testPageColorsOpenFromThePalette() throws {
        let app = Self.launch(["--color-ideas", "on"])
        XCTAssertTrue(element(app, "region.body").waitForExistence(timeout: 15))
        let ideas = app.buttons["palette.ideas"]
        XCTAssertTrue(ideas.exists)
        XCTAssertFalse(app.buttons["palette.idea.0"].exists, "page colors start folded away")

        ideas.tap()
        let first = app.buttons["palette.idea.0"]
        XCTAssertTrue(first.waitForExistence(timeout: 3))
        XCTAssertEqual(first.label, "Light green")
        XCTAssertEqual(app.buttons["palette.idea.1"].label, "Light yellow")
        XCTAssertFalse(app.buttons["palette.idea.6"].exists, "each color once")

        first.tap()
        Self.tapCenter(element(app, "region.body"))
        XCTAssertEqual(element(app, "region.body").value as? String, "#9BD770")

        ideas.tap()
        XCTAssertTrue(first.waitForNonExistence(timeout: 3))
    }

    /// A parent can turn color ideas off: no Show me button, no page colors.
    @MainActor
    func testColorIdeasCanBeTurnedOff() throws {
        let app = Self.launch(["--color-ideas", "off"])
        XCTAssertTrue(element(app, "region.body").waitForExistence(timeout: 15))
        XCTAssertFalse(element(app, "coloring.colorIdea").exists)
        XCTAssertFalse(app.buttons["palette.ideas"].exists)
        XCTAssertTrue(element(app, "coloring.missedSpots").exists)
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

        Self.choose(app, "\(Self.swatches[2].id)")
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
            Self.choose(app, "\(swatch.id)")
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
        // The page clears once the confirmation has gone away.
        let cleared = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "not colored"), object: element(app, "region.body"))
        XCTAssertEqual(XCTWaiter.wait(for: [cleared], timeout: 5), .completed, "Start over did not clear the page")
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
        Self.choose(app, "\(Self.swatches[1].id)")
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
        Self.choose(app, "orange")
        head.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertEqual(head.value as? String, "#FF8A3D")
    }

    /// The title has its own space: it never runs under the bar's buttons.
    @MainActor
    func testTitleDoesNotOverlapTheButtons() throws {
        let app = Self.launch(page: "rocket_001")
        let title = app.staticTexts["Space Rocket"]
        XCTAssertTrue(title.waitForExistence(timeout: 15))
        for id in ["nav.back", "coloring.colorIdea", "coloring.missedSpots", "coloring.print"] {
            let button = element(app, id)
            XCTAssertTrue(button.exists, id)
            XCTAssertFalse(title.frame.intersects(button.frame), "title overlaps \(id)")
        }
    }

    /// Sound is a grown-up setting only: the coloring screen has no mute button.
    @MainActor
    func testColoringScreenHasNoSoundButton() throws {
        let app = Self.launch()
        XCTAssertTrue(element(app, "region.body").waitForExistence(timeout: 15))
        XCTAssertTrue(element(app, "coloring.print").exists)
        XCTAssertFalse(element(app, "sound.toggle").exists)
    }
}
