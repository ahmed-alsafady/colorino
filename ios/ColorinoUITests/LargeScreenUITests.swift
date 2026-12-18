import XCTest

/// Rotation and large-window sizing (ADR 015). These run on every
/// simulator: CI runs the whole suite on an iPhone and on an iPad.
final class LargeScreenUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        await MainActor.run { XCUIDevice.shared.orientation = .portrait }
    }

    @MainActor
    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        ColoringUITests.element(app, identifier)
    }

    /// True when the app fills an iPad screen, which is a regular window in
    /// both directions. The tests launch full screen, never in Split View.
    @MainActor
    private var isFullScreenIPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }

    @MainActor
    private func attachScreenshot(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Child tool buttons are 56 pt on phones and 68 pt in a regular window.
    @MainActor
    func testToolButtonsAreLargerInARegularWindow() throws {
        let app = ColoringUITests.launch()
        let print = element(app, "coloring.print")
        XCTAssertTrue(print.waitForExistence(timeout: 15))
        let expected: CGFloat = isFullScreenIPad ? 68 : 56
        XCTAssertEqual(print.frame.width, expected, accuracy: 2, "top bar button size")
        attachScreenshot("coloring-portrait")
    }

    /// Turning the device keeps the page, the colors and undo working.
    @MainActor
    func testColoringKeepsWorkingWhenRotated() throws {
        let app = ColoringUITests.launch()
        let body = element(app, "region.body")
        XCTAssertTrue(body.waitForExistence(timeout: 15))

        app.buttons["palette.red"].tap()
        ColoringUITests.tapCenter(body)
        XCTAssertEqual(body.value as? String, "#E63946")

        XCUIDevice.shared.orientation = .landscapeLeft
        let head = element(app, "region.head")
        XCTAssertTrue(head.waitForExistence(timeout: 5))
        XCTAssertEqual(body.value as? String, "#E63946", "fills survive rotation")
        XCTAssertTrue(app.buttons["palette.orange"].isHittable, "palette reachable in landscape")
        XCTAssertTrue(app.buttons["history.undo"].isHittable, "undo reachable in landscape")
        XCTAssertGreaterThan(app.buttons["palette.red"].frame.minX, body.frame.maxX, "the palette sits beside the page")
        attachScreenshot("coloring-landscape")

        app.buttons["palette.orange"].tap()
        ColoringUITests.tapCenter(head)
        XCTAssertEqual(head.value as? String, "#FF8A3D")

        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(app.buttons["history.undo"].waitForExistence(timeout: 5))
        app.buttons["history.undo"].tap()
        XCTAssertEqual(head.value as? String, "not colored", "undo still works after turning back")
        XCTAssertEqual(body.value as? String, "#E63946")
    }

    /// Home, a book and My Art in landscape: everything still opens.
    @MainActor
    func testBrowsingWorksInLandscape() throws {
        let app = ColoringUITests.launch(page: nil)
        XCUIDevice.shared.orientation = .landscapeLeft
        let book = element(app, "book.animal_friends")
        XCTAssertTrue(element(app, "home.surprise").waitForExistence(timeout: 15), "Home")
        // The book grid is lazy and a short landscape phone shows little of
        // it: scroll until the book is on screen.
        for _ in 0 ..< 8 where !(book.exists && book.isHittable) {
            app.swipeUp()
        }
        XCTAssertTrue(book.exists && book.isHittable, "a book on Home")
        attachScreenshot("home-landscape")
        book.tap()
        let page = element(app, "page.cat_001")
        XCTAssertTrue(page.waitForExistence(timeout: 10))
        attachScreenshot("book-landscape")
        page.tap()
        XCTAssertTrue(element(app, "region.head").waitForExistence(timeout: 15))
    }

    /// In Arabic the palette sits on the left of the page in landscape; the
    /// page itself is not mirrored.
    @MainActor
    func testArabicLandscapePutsThePaletteOnTheLeft() throws {
        let app = ColoringUITests.launch(language: "ar")
        let body = element(app, "region.body")
        XCTAssertTrue(body.waitForExistence(timeout: 15))
        XCUIDevice.shared.orientation = .landscapeLeft
        let red = element(app, "palette.red")
        XCTAssertTrue(red.waitForExistence(timeout: 5))
        XCTAssertLessThan(red.frame.maxX, body.frame.minX, "palette on the left in Arabic")
        attachScreenshot("coloring-landscape-ar")
    }
}
