import XCTest

/// The app around the coloring screen: Home, books, the parent area and
/// printing behind the parental gate.
final class AppFlowUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        ColoringUITests.element(app, identifier)
    }

    @MainActor
    func testHomeShowsBooksAndOpensAPage() throws {
        let app = ColoringUITests.launch(page: nil)
        let book = element(app, "book.animal_friends")
        XCTAssertTrue(book.waitForExistence(timeout: 15), "Home did not show the books")
        // The grid is lazy: scroll until each book has been on screen.
        for id in ["geo_zoo", "garden_and_sky", "lets_go", "first_shapes", "under_the_sea", "space_explorers"] {
            let card = element(app, "book.\(id)")
            var swipes = 0
            while !card.exists, swipes < 8 {
                app.swipeUp()
                swipes += 1
            }
            XCTAssertTrue(card.exists, id)
        }
        for _ in 0 ..< 10 where !book.isHittable {
            app.swipeDown()
        }
        book.tap()

        let cat = element(app, "page.cat_001")
        XCTAssertTrue(cat.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Animal Friends"].exists)
        cat.tap()

        XCTAssertTrue(element(app, "region.head").waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["Happy Cat"].exists)

        // Back to the book, then Home.
        element(app, "nav.back").tap()
        XCTAssertTrue(element(app, "page.cat_001").waitForExistence(timeout: 10))
        element(app, "nav.back").tap()
        XCTAssertTrue(element(app, "book.animal_friends").waitForExistence(timeout: 10))
    }

    /// Free name pages are generated on first launch and open for coloring
    /// with one region per letter (ADR 014).
    @MainActor
    func testFreeNamePageOpensWithLetterRegions() throws {
        let app = ColoringUITests.launch(page: nil)
        let dima = element(app, "name.name_free_dima")
        // The first test on a cold simulator can wait a long time for the app to settle.
        XCTAssertTrue(dima.waitForExistence(timeout: 90), "Home did not show the free name pages")
        XCTAssertTrue(element(app, "name.name_free_eyad").exists)
        XCTAssertTrue(element(app, "name.name_free_layan").exists)
        dima.tap()
        // This is the first tap of the whole run. A simulator that is still
        // starting up can lose it and stay on Home, so tap once more then.
        let firstLetter = element(app, "region.name1_letter_01")
        if !firstLetter.waitForExistence(timeout: 20), dima.exists, dima.isHittable { dima.tap() }
        XCTAssertTrue(firstLetter.waitForExistence(timeout: 40), "The name page did not open")
        XCTAssertTrue(element(app, "region.name1_letter_04").exists)
        XCTAssertTrue(app.staticTexts["Dima"].exists)
    }

    /// A grown-up makes a page with a custom name: refused words show a
    /// message, a good name shows the page, and buying opens it (ADR 014).
    @MainActor
    func testNameMakerBuysAndOpensACustomPage() throws {
        let app = ColoringUITests.launch(["--fake-store", "--skip-parental-gate"], page: nil)
        let make = element(app, "names.make")
        XCTAssertTrue(make.waitForExistence(timeout: 20))
        make.tap()

        let field = element(app, "maker.name1")
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("Sam7")
        XCTAssertTrue(element(app, "maker.problem").waitForExistence(timeout: 10), "A digit should be refused")
        XCTAssertFalse(element(app, "maker.buy").isEnabled)

        field.typeText(XCUIKeyboardKey.delete.rawValue)
        field.typeText("\n") // hide the keyboard so it does not cover the buy button
        XCTAssertTrue(element(app, "maker.preview").waitForExistence(timeout: 10))
        // Pick the pattern style: its preview is built too.
        let patterns = element(app, "maker.template.name_patterns")
        XCTAssertTrue(patterns.waitForExistence(timeout: 5))
        if !patterns.isHittable { element(app, "maker.template.name_balloon_letters").swipeLeft() }
        patterns.tap()
        XCTAssertTrue(patterns.isSelected)
        // And a different font for the letters.
        let font = element(app, "maker.font.lemonada")
        XCTAssertTrue(font.waitForExistence(timeout: 5))
        font.tap()
        XCTAssertTrue(font.isSelected)
        XCTAssertTrue(element(app, "maker.preview").waitForExistence(timeout: 10))
        let buy = element(app, "maker.buy")
        XCTAssertTrue(buy.isEnabled)
        buy.tap()

        XCTAssertTrue(element(app, "region.name1_letter_03").waitForExistence(timeout: 15))
        XCTAssertTrue(element(app, "region.name1_letter_01_part_01").exists, "Pattern pieces are colorable regions")
        XCTAssertTrue(app.staticTexts["Sam"].exists)
    }

    @MainActor
    func testSplashHandsOverToHome() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--reset-artworks", "--language", "en"] + ColoringUITests.quiet
        app.launch()
        XCTAssertTrue(element(app, "book.animal_friends").waitForExistence(timeout: 15))
        // The splash now plays on every launch (PR #9), over Home, and then
        // hands over by itself.
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: element(app, "splash"))
        XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: 10), .completed)
    }

    /// The full Rino splash plays over Home and a tap skips it. `--splash-hold`
    /// keeps it up until the tap, so the test does not race the 2 s timeline.
    @MainActor
    func testTapSkipsTheRinoSplash() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--reset-artworks", "--language", "en", "--splash", "full", "--splash-hold"] + ColoringUITests.quiet
        app.launch()
        let splash = element(app, "splash")
        XCTAssertTrue(splash.waitForExistence(timeout: 15), "The splash did not show")
        splash.tap()
        XCTAssertTrue(splash.waitForNonExistence(timeout: 5), "A tap did not skip the splash")
        XCTAssertTrue(element(app, "book.animal_friends").waitForExistence(timeout: 10))
    }

    /// Reduce Motion's still frame also hands over to Home.
    @MainActor
    func testStillSplashHandsOverToHome() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--reset-artworks", "--language", "ar", "--splash", "still"] + ColoringUITests.quiet
        app.launch()
        XCTAssertTrue(element(app, "book.animal_friends").waitForExistence(timeout: 15))
        // The splash now plays on every launch (PR #9), over Home, and then
        // hands over by itself.
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: element(app, "splash"))
        XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: 10), .completed)
    }

    /// With "Opening animation" off in the parent area, the app goes straight to
    /// Home: the splash is gone long before the 3.25 s show would have ended.
    @MainActor
    func testOpeningAnimationOffGoesStraightToHome() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--reset-artworks", "--language", "en", "-colorino.openingAnimation", "NO"] + ColoringUITests.quiet
        app.launch()
        XCTAssertTrue(element(app, "book.animal_friends").waitForExistence(timeout: 15))
        XCTAssertTrue(element(app, "splash").waitForNonExistence(timeout: 1), "The splash played although it was turned off")
    }

    /// Printing and sharing leave the child area, so a grown-up must answer first.
    @MainActor
    func testPrintAsksForAGrownUpFirst() throws {
        let app = ColoringUITests.launch()
        let print = element(app, "coloring.print")
        XCTAssertTrue(print.waitForExistence(timeout: 15))
        print.tap()
        XCTAssertTrue(element(app, "gate.question").waitForExistence(timeout: 5))
        XCTAssertFalse(element(app, "print.sheet").exists)
        element(app, "gate.cancel").tap()
        XCTAssertTrue(element(app, "gate.question").waitForNonExistence(timeout: 5))
        XCTAssertFalse(element(app, "print.sheet").exists)
    }

    /// After the gate: print or share the page as colored or blank, from the
    /// coloring screen (after) and from the book (before opening the page).
    @MainActor
    func testPrintSheetOffersColoredAndBlankPages() throws {
        let app = ColoringUITests.launch(["--skip-parental-gate"])
        let print = element(app, "coloring.print")
        XCTAssertTrue(print.waitForExistence(timeout: 15))
        print.tap()
        for id in ["print.colored", "print.blank", "share.colored", "share.blank"] {
            XCTAssertTrue(element(app, id).waitForExistence(timeout: 5), id)
        }
        element(app, "print.done").tap()
        XCTAssertTrue(element(app, "print.colored").waitForNonExistence(timeout: 5))

        element(app, "nav.back").tap()
        let badge = element(app, "page.fish_001.print")
        XCTAssertTrue(badge.waitForExistence(timeout: 10))
        badge.tap()
        XCTAssertTrue(element(app, "print.blank").waitForExistence(timeout: 10))
    }

    /// Language lives in the parent area now; it applies at once and is remembered.
    @MainActor
    func testLanguageIsChosenInTheParentAreaAndRemembered() throws {
        let app = ColoringUITests.launch(["--skip-parental-gate"], page: nil)
        let settings = element(app, "home.settings")
        XCTAssertTrue(settings.waitForExistence(timeout: 15))
        XCTAssertEqual(settings.label, "For grown-ups")
        settings.tap()

        let arabic = element(app, "language.ar")
        XCTAssertTrue(arabic.waitForExistence(timeout: 5))
        arabic.tap()
        XCTAssertEqual(element(app, "settings.done").label, "تم")
        element(app, "settings.done").tap()

        XCTAssertEqual(element(app, "home.settings").label, "للكبار")
        element(app, "book.animal_friends").tap()
        element(app, "page.dinosaur_001").tap()
        XCTAssertTrue(element(app, "region.head").waitForExistence(timeout: 15))
        XCTAssertEqual(element(app, "region.head").label, "الرأس")

        // Relaunch without forcing a language: the saved choice wins.
        app.terminate()
        let again = ColoringUITests.launch(["--skip-parental-gate"], page: nil, reset: false, language: nil)
        let gear = element(again, "home.settings")
        XCTAssertTrue(gear.waitForExistence(timeout: 15))
        XCTAssertEqual(gear.label, "للكبار")

        // Leave the simulator in English for other tests.
        gear.tap()
        let english = element(again, "language.en")
        XCTAssertTrue(english.waitForExistence(timeout: 5))
        english.tap()
        element(again, "settings.done").tap()
        XCTAssertEqual(element(again, "home.settings").label, "For grown-ups")
    }

    /// Sound effects are switched in the parent area only, and the choice
    /// is remembered across launches.
    @MainActor
    func testSoundSwitchLivesInTheParentAreaAndIsRemembered() throws {
        let app = ColoringUITests.launch(["--skip-parental-gate"], page: nil, sound: true)
        let gear = element(app, "home.settings")
        XCTAssertTrue(gear.waitForExistence(timeout: 15))
        gear.tap()
        let soundSwitch = app.switches["settings.sound"]
        // Tap the switch knob at the trailing end of the row.
        func flip(_ toggle: XCUIElement) { toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap() }
        XCTAssertTrue(soundSwitch.waitForExistence(timeout: 5))
        if soundSwitch.value as? String == "0" { flip(soundSwitch) }
        XCTAssertEqual(soundSwitch.value as? String, "1")
        flip(soundSwitch)
        XCTAssertEqual(soundSwitch.value as? String, "0")
        element(app, "settings.done").tap()
        app.terminate()

        let again = ColoringUITests.launch(["--skip-parental-gate"], page: nil, reset: false, sound: true)
        let gearAgain = element(again, "home.settings")
        XCTAssertTrue(gearAgain.waitForExistence(timeout: 15))
        gearAgain.tap()
        let after = again.switches["settings.sound"]
        XCTAssertTrue(after.waitForExistence(timeout: 5))
        XCTAssertEqual(after.value as? String, "0", "sound off was not remembered")
        flip(after) // leave sound on for other runs
        XCTAssertEqual(after.value as? String, "1")
        element(again, "settings.done").tap()
    }

    /// Parent settings sit behind the gate too.
    @MainActor
    func testParentAreaIsBehindTheGate() throws {
        let app = ColoringUITests.launch(page: nil)
        let settings = element(app, "home.settings")
        XCTAssertTrue(settings.waitForExistence(timeout: 15))
        settings.tap()
        XCTAssertTrue(element(app, "gate.question").waitForExistence(timeout: 5))
        XCTAssertFalse(element(app, "language.ar").exists)
        // A wrong answer keeps the gate closed: 0 then 0 is never a product of 3–9 and 4–9.
        element(app, "gate.key.0").tap()
        element(app, "gate.key.0").tap()
        XCTAssertTrue(element(app, "gate.question").exists)
        XCTAssertFalse(element(app, "language.ar").exists)
    }

    /// A grown-up can delete a coloring from My Art (behind the gate, with a
    /// confirmation): the page leaves My Art.
    @MainActor
    func testAGrownUpCanDeleteAColoringFromMyArt() throws {
        let app = ColoringUITests.launch(["--skip-parental-gate"], page: nil)
        func myArt() {
            // iPadOS 18 draws the tabs as a floating bar that may not report itself as a tab bar.
            let inBar = app.tabBars.buttons["My Art"]
            let button = inBar.waitForExistence(timeout: 15) ? inBar : app.buttons["My Art"].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 5), "No My Art tab")
            button.tap()
        }
        myArt()
        let start = element(app, "art.start")
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        start.tap()
        let surprise = element(app, "home.surprise")
        XCTAssertTrue(surprise.waitForExistence(timeout: 10))
        surprise.tap()
        XCTAssertTrue(element(app, "coloring.print").waitForExistence(timeout: 15), "Surprise me did not open a page")
        ColoringUITests.tapCenter(element(app, "region.background"))
        element(app, "nav.back").tap()

        myArt()
        XCTAssertTrue(start.waitForNonExistence(timeout: 10), "The colored page did not show in My Art")
        element(app, "art.deleteColorings").tap()
        let badge = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'art.delete.'")).firstMatch
        XCTAssertTrue(badge.waitForExistence(timeout: 5), "No delete badge on the page")
        badge.tap()
        let confirm = app.alerts.buttons["Delete"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "No confirmation before deleting")
        confirm.tap()
        XCTAssertTrue(start.waitForExistence(timeout: 10), "The coloring was not deleted")
    }
}
