import XCTest

/// Build My Book (ADR 018): a new book, pictures on a page, Color it!, and
/// back to moving pictures.
final class BuildMyBookUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        ColoringUITests.element(app, identifier)
    }

    @MainActor
    func testBuildAPageColorItAndMovePictures() throws {
        let app = ColoringUITests.launch(["--tab", "draw"], page: nil)
        let card = element(app, "draw.buildMyBook")
        XCTAssertTrue(card.waitForExistence(timeout: 15), "No Build My Book card on the Draw tab")
        card.tap()

        let newBook = element(app, "books.new")
        XCTAssertTrue(newBook.waitForExistence(timeout: 10), "My books did not open")
        newBook.tap()

        let canvas = element(app, "builder.canvas")
        XCTAssertTrue(canvas.waitForExistence(timeout: 10), "The new page did not open")
        XCTAssertFalse(element(app, "builder.colorIt").isEnabled, "Color it! needs a picture first")

        // A car from the first shelf, made bigger.
        let car = element(app, "builder.piece.car")
        XCTAssertTrue(car.waitForExistence(timeout: 5))
        car.tap()
        let bigger = element(app, "builder.bigger")
        XCTAssertTrue(bigger.waitForExistence(timeout: 5), "A new picture is not selected")
        bigger.tap()
        XCTAssertTrue(element(app, "builder.remove").exists, "No Remove button for the selected picture")

        // A balloon from the sky shelf.
        element(app, "builder.category.sky").tap()
        let balloon = element(app, "builder.piece.balloon")
        XCTAssertTrue(balloon.waitForExistence(timeout: 5))
        balloon.tap()
        element(app, "builder.undo").tap()
        balloon.tap()

        element(app, "builder.colorIt").tap()
        let shape = element(app, "region.shape_01")
        XCTAssertTrue(shape.waitForExistence(timeout: 30), "The page did not become a page to color")
        ColoringUITests.tapCenter(shape)

        // Move pictures goes back to the page with the pictures kept.
        element(app, "coloring.movePictures").tap()
        XCTAssertTrue(element(app, "builder.canvas").waitForExistence(timeout: 10))
        XCTAssertTrue(element(app, "builder.colorIt").isEnabled, "The pictures were lost")
        element(app, "nav.back").tap()
        XCTAssertTrue(element(app, "book.page.0").waitForExistence(timeout: 10), "The page is not in the book")
        XCTAssertTrue(element(app, "book.addPage").exists, "No way to add a page")
    }
}
