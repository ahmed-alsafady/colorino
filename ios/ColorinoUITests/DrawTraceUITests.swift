import XCTest

/// The Draw tab (ADR 017): drawing on a blank page and coloring it, and
/// trace-the-dots pages.
final class DrawTraceUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        ColoringUITests.element(app, identifier)
    }

    /// A point on a 1200 x 1600 page shown centred and fitted in `canvas`.
    @MainActor
    private func pagePoint(_ canvas: XCUIElement, _ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
        let frame = canvas.frame
        let scale = min(frame.width / 1200, frame.height / 1600)
        let ox = (frame.width - 1200 * scale) / 2
        let oy = (frame.height - 1600 * scale) / 2
        return canvas.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: ox + x * scale, dy: oy + y * scale))
    }

    @MainActor
    private func drag(_ canvas: XCUIElement, from a: (CGFloat, CGFloat), to b: (CGFloat, CGFloat)) {
        pagePoint(canvas, a.0, a.1).press(forDuration: 0.1, thenDragTo: pagePoint(canvas, b.0, b.1))
    }

    @MainActor
    func testDrawASquareColorItAndDrawMore() throws {
        let app = ColoringUITests.launch(["--tab", "draw"], page: nil)
        let blank = element(app, "draw.blank")
        XCTAssertTrue(blank.waitForExistence(timeout: 15), "No blank page on the Draw tab")
        blank.tap()

        let canvas = element(app, "drawing.canvas")
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), "The drawing page did not open")
        XCTAssertFalse(element(app, "drawing.colorIt").isEnabled, "Color it! needs a drawing first")

        // Four sides of a square, one stroke each.
        let corners: [(CGFloat, CGFloat)] = [(300, 500), (900, 500), (900, 1100), (300, 1100)]
        for i in 0 ..< 4 {
            drag(canvas, from: corners[i], to: corners[(i + 1) % 4])
        }
        let colorIt = element(app, "drawing.colorIt")
        XCTAssertTrue(colorIt.isEnabled)
        colorIt.tap()

        let shape = element(app, "region.shape_01")
        XCTAssertTrue(shape.waitForExistence(timeout: 30), "The square did not become a shape to color")
        XCTAssertFalse(element(app, "region.shape_02").exists, "A square makes one shape")
        ColoringUITests.tapCenter(shape)

        // Draw more goes back to the pen with the lines kept.
        element(app, "coloring.drawMore").tap()
        XCTAssertTrue(element(app, "drawing.canvas").waitForExistence(timeout: 10))
        XCTAssertTrue(element(app, "drawing.colorIt").isEnabled, "The drawing's lines were lost")
        element(app, "nav.back").tap()
        XCTAssertTrue(element(app, "draw.drawing.0").waitForExistence(timeout: 10), "The drawing is not on the shelf")
    }

    @MainActor
    func testUndoAndEraserOnTheBlankPage() throws {
        let app = ColoringUITests.launch(["--tab", "draw"], page: nil)
        XCTAssertTrue(element(app, "draw.blank").waitForExistence(timeout: 15))
        element(app, "draw.blank").tap()
        let canvas = element(app, "drawing.canvas")
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))

        drag(canvas, from: (200, 800), to: (1000, 800))
        XCTAssertTrue(element(app, "drawing.colorIt").isEnabled)
        element(app, "drawing.undo").tap()
        XCTAssertFalse(element(app, "drawing.colorIt").isEnabled, "Undo did not remove the line")
        element(app, "drawing.redo").tap()
        XCTAssertTrue(element(app, "drawing.colorIt").isEnabled, "Redo did not bring the line back")

        element(app, "drawing.eraser").tap()
        drag(canvas, from: (600, 600), to: (600, 1000))
        XCTAssertFalse(element(app, "drawing.colorIt").isEnabled, "The eraser did not rub the line out")

        // A page left empty is not kept on the shelf.
        element(app, "nav.back").tap()
        XCTAssertTrue(element(app, "draw.blank").waitForExistence(timeout: 10))
        XCTAssertFalse(element(app, "draw.drawing.0").exists, "An empty drawing stayed on the shelf")
    }

    @MainActor
    func testAGrownUpCanDeleteADrawing() throws {
        let app = ColoringUITests.launch(["--tab", "draw", "--skip-parental-gate"], page: nil)
        XCTAssertTrue(element(app, "draw.blank").waitForExistence(timeout: 15))
        XCTAssertFalse(element(app, "draw.deleteDrawings").exists, "Nothing to delete yet")
        element(app, "draw.blank").tap()
        let canvas = element(app, "drawing.canvas")
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        drag(canvas, from: (200, 800), to: (1000, 800))
        element(app, "nav.back").tap()

        let drawing = element(app, "draw.drawing.0")
        XCTAssertTrue(drawing.waitForExistence(timeout: 10))
        element(app, "draw.deleteDrawings").tap()
        drawing.tap()
        let delete = app.alerts.buttons["Delete"].firstMatch
        XCTAssertTrue(delete.waitForExistence(timeout: 5), "No confirmation before deleting")
        delete.tap()
        XCTAssertTrue(drawing.waitForNonExistence(timeout: 10), "The drawing was not deleted")
    }

    @MainActor
    func testLetterPagesOpenForTracing() throws {
        let app = ColoringUITests.launch(["--tab", "draw"], page: nil)
        let abc = element(app, "draw.section.abc")
        XCTAssertTrue(abc.waitForExistence(timeout: 15), "No ABC tab")
        // The Arabic letters have their own tab.
        element(app, "draw.section.arabic").tap()
        let alif = element(app, "draw.trace.trace_arabic_alif")
        XCTAssertTrue(alif.waitForExistence(timeout: 5), "No alif")
        abc.tap()
        let letter = element(app, "draw.trace.trace_letter_a")
        XCTAssertTrue(letter.waitForExistence(timeout: 5), "No letter A")
        XCTAssertFalse(alif.exists, "The ABC tab still shows Arabic letters")
        let window = app.windows.firstMatch.frame
        var tries = 0
        while !window.insetBy(dx: 0, dy: 90).contains(letter.frame), tries < 3 {
            app.swipeUp()
            tries += 1
        }
        letter.tap()
        XCTAssertTrue(element(app, "trace.canvas").waitForExistence(timeout: 10))
        element(app, "trace.skip").tap()
        XCTAssertTrue(element(app, "region.letter").waitForExistence(timeout: 15), "The letter did not open for coloring")
    }

    @MainActor
    func testSkipOpensATracePageForColoring() throws {
        let app = ColoringUITests.launch(["--tab", "draw"], page: nil)
        let card = element(app, "draw.trace.trace_ball")
        XCTAssertTrue(card.waitForExistence(timeout: 15), "No trace pages on the Draw tab")
        card.tap()
        XCTAssertTrue(element(app, "trace.canvas").waitForExistence(timeout: 10))
        element(app, "trace.skip").tap()
        XCTAssertTrue(element(app, "coloring.print").waitForExistence(timeout: 15), "Skip did not open the page for coloring")
        XCTAssertTrue(element(app, "region.piece_1").exists)
    }

    @MainActor
    func testJoiningTheDotsFinishesThePage() throws {
        let app = ColoringUITests.launch(["--tab", "draw", "--celebration-hold"], page: nil)
        XCTAssertTrue(element(app, "draw.blank").waitForExistence(timeout: 15))
        // The kite is on the 1-2-3 tab; the grid only makes cards near the
        // screen, so scroll until it is there and on screen.
        element(app, "draw.section.numbers").tap()
        let card = element(app, "draw.trace.trace_kite")
        let window = app.windows.firstMatch.frame
        var tries = 0
        // A frame check: asking an off-screen card whether it is hittable fails the test.
        while !(card.exists && window.insetBy(dx: 0, dy: 90).contains(card.frame)), tries < 6 {
            app.swipeUp()
            tries += 1
        }
        XCTAssertTrue(card.waitForExistence(timeout: 5), "No 1-2-3 trace pages on the Draw tab")
        card.tap()
        let canvas = element(app, "trace.canvas")
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))

        let stops: [(CGFloat, CGFloat)] = [(600, 340), (860, 700), (600, 1100), (340, 700)]
        for i in 0 ..< 4 {
            drag(canvas, from: stops[i], to: stops[(i + 1) % 4])
        }
        let celebration = element(app, "celebration")
        XCTAssertTrue(celebration.waitForExistence(timeout: 10), "Joining every dot did not finish the page")
        celebration.tap()
        XCTAssertTrue(element(app, "coloring.print").waitForExistence(timeout: 15), "The traced page did not open for coloring")
    }

    @MainActor
    func testShowMeHowAndPrintTheDots() throws {
        let app = ColoringUITests.launch(["--tab", "draw", "--skip-parental-gate"], page: nil)
        let card = element(app, "draw.trace.trace_ball")
        XCTAssertTrue(card.waitForExistence(timeout: 15), "No trace pages on the Draw tab")
        card.tap()
        XCTAssertTrue(element(app, "trace.canvas").waitForExistence(timeout: 10))
        let showMe = element(app, "trace.showMe")
        XCTAssertTrue(showMe.exists, "No show-me-how button")
        showMe.tap()
        element(app, "trace.print").tap()
        XCTAssertTrue(element(app, "share.dots").waitForExistence(timeout: 15), "The print sheet has no dots worksheet")
        XCTAssertTrue(element(app, "print.dots").exists)
    }
}
