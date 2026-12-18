import XCTest

/// The tabs, book sections and filters, My Art, and the shop with its
/// parental gate (ADR 013). Purchases use the in-memory store
/// (`--fake-store`), never StoreKit.
final class TabsAndShopUITests: XCTestCase {
    static let ocean = "app.colorino.ios.pack.ocean"
    static let space = "app.colorino.ios.pack.space"

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        ColoringUITests.element(app, identifier)
    }

    @MainActor
    private func tab(_ app: XCUIApplication, _ label: String) {
        // iPadOS 18 draws the tabs as a floating bar at the top, which
        // may not report itself as a tab bar.
        let inBar = app.tabBars.buttons[label]
        let button = inBar.waitForExistence(timeout: 15) ? inBar : app.buttons[label].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5), "No \(label) tab")
        button.tap()
    }

    @MainActor
    func testBooksTabShowsSectionsAndFilters() throws {
        let app = ColoringUITests.launch(["--fake-store"], page: nil)
        tab(app, "Books")
        XCTAssertTrue(element(app, "section.animals").waitForExistence(timeout: 10))
        XCTAssertTrue(element(app, "shelf.animal_friends").exists)
        XCTAssertTrue(element(app, "shelf.geo_zoo").exists)

        element(app, "filter.style.modern").tap()
        XCTAssertTrue(element(app, "shelf.animal_friends").waitForNonExistence(timeout: 5), "Classic books stay under Modern")
        XCTAssertTrue(element(app, "shelf.geo_zoo").exists)

        element(app, "filter.style.classic").tap()
        XCTAssertTrue(element(app, "shelf.geo_zoo").waitForNonExistence(timeout: 5), "Modern books stay under Classic")
        XCTAssertTrue(element(app, "shelf.animal_friends").exists)

        // Classic books stop at age 7, so classic + 8–10 shows nothing.
        element(app, "filter.age.big").tap()
        XCTAssertTrue(element(app, "books.empty").waitForExistence(timeout: 5))
        element(app, "filter.style.all").tap()
        XCTAssertTrue(element(app, "shelf.geo_zoo").waitForExistence(timeout: 5))

        element(app, "shelf.geo_zoo").tap()
        XCTAssertTrue(element(app, "page.fox_001").waitForExistence(timeout: 10))
        element(app, "page.fox_001").tap()
        XCTAssertTrue(element(app, "region.head").waitForExistence(timeout: 15))
        let bar = app.tabBars.firstMatch
        XCTAssertTrue(!bar.exists || !bar.isHittable, "The tab bar should hide while coloring")
    }

    @MainActor
    func testMyArtFillsUpAfterColoring() throws {
        let app = ColoringUITests.launch(["--fake-store"], page: nil)
        tab(app, "My Art")
        XCTAssertTrue(element(app, "art.start").waitForExistence(timeout: 10))

        element(app, "art.start").tap()
        let surprise = element(app, "home.surprise")
        XCTAssertTrue(surprise.waitForExistence(timeout: 10))
        surprise.tap()
        XCTAssertTrue(element(app, "coloring.print").waitForExistence(timeout: 15), "Surprise me did not open a page")

        // Fill the page background, which every page has.
        ColoringUITests.tapCenter(element(app, "region.background"))
        element(app, "nav.back").tap()

        tab(app, "My Art")
        XCTAssertTrue(element(app, "art.start").waitForNonExistence(timeout: 10), "The colored page did not show in My Art")
    }

    @MainActor
    func testLockedPageSendsTheChildToAGrownUp() throws {
        let app = ColoringUITests.launch(["--fake-store", "--tab", "books"], page: nil)
        let book = element(app, "shelf.under_the_sea")
        XCTAssertTrue(book.waitForExistence(timeout: 15))
        book.tap()

        // The first page is a free preview; the others are locked.
        XCTAssertTrue(element(app, "page.octopus_001.print").waitForExistence(timeout: 10))
        XCTAssertTrue(element(app, "page.turtle_001").exists)
        XCTAssertFalse(element(app, "page.turtle_001.print").exists)

        element(app, "page.turtle_001").tap()
        XCTAssertTrue(element(app, "locked.message").waitForExistence(timeout: 10))
        XCTAssertFalse(element(app, "coloring.print").exists)

        element(app, "locked.ask").tap()
        XCTAssertTrue(element(app, "shop.open").waitForExistence(timeout: 10))
        XCTAssertFalse(element(app, "pack.ocean_pack.buy").exists)
    }

    @MainActor
    func testShopOpensOnlyForAGrownUp() throws {
        let app = ColoringUITests.launch(["--fake-store", "--tab", "shop"], page: nil)
        let open = element(app, "shop.open")
        XCTAssertTrue(open.waitForExistence(timeout: 15))
        open.tap()
        XCTAssertTrue(element(app, "gate.question").waitForExistence(timeout: 5))
        element(app, "gate.cancel").tap()
        XCTAssertTrue(element(app, "gate.question").waitForNonExistence(timeout: 5))
        XCTAssertFalse(element(app, "pack.ocean_pack.buy").exists)
        XCTAssertTrue(element(app, "shop.open").exists, "The shop stayed open without a grown-up")
    }

    @MainActor
    func testBuyingAPackUnlocksItsPages() throws {
        let app = ColoringUITests.launch(["--fake-store", "--skip-parental-gate", "--tab", "shop"], page: nil)
        let open = element(app, "shop.open")
        XCTAssertTrue(open.waitForExistence(timeout: 15))
        open.tap()

        let buy = element(app, "pack.ocean_pack.buy")
        XCTAssertTrue(buy.waitForExistence(timeout: 10))
        XCTAssertTrue(element(app, "pack.ocean_pack.sample").exists)
        XCTAssertTrue(element(app, "pack.space_pack.buy").exists)
        buy.tap()
        XCTAssertTrue(element(app, "pack.ocean_pack.owned").waitForExistence(timeout: 10))
        XCTAssertTrue(element(app, "shop.notice").exists)
        XCTAssertTrue(element(app, "pack.space_pack.buy").exists, "Buying one pack unlocked another")

        tab(app, "Books")
        element(app, "shelf.under_the_sea").tap()
        let turtle = element(app, "page.turtle_001.print")
        XCTAssertTrue(turtle.waitForExistence(timeout: 10), "Bought pages still show a lock")
        element(app, "page.turtle_001").tap()
        XCTAssertTrue(element(app, "region.shell").waitForExistence(timeout: 15))
    }

    @MainActor
    func testOwnedPackOpensAndUnownedStaysLocked() throws {
        let owned = ColoringUITests.launch(["--fake-store", "--owned", Self.space], page: "robot_001")
        XCTAssertTrue(ColoringUITests.element(owned, "region.head").waitForExistence(timeout: 15))
        owned.terminate()

        let locked = ColoringUITests.launch(["--fake-store", "--owned", Self.space], page: "jellyfish_001")
        XCTAssertTrue(ColoringUITests.element(locked, "locked.message").waitForExistence(timeout: 15))
        XCTAssertFalse(ColoringUITests.element(locked, "coloring.print").exists)
    }
}
