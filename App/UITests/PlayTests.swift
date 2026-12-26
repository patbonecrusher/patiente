import XCTest

/// Plays a little Klondike by touch: turns the stock, undoes, asks for a hint, and visits the menus.
final class PlayTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func testTurnStockUndoAndHint() {
        let app = XCUIApplication()
        app.launchArguments = ["-demoGame", "klondike", "-demoOption", "1", "-demoSeed", "5", "-AppleLanguages", "(en)", "-winnableOnly", "NO"]
        app.launch()

        let undo = app.buttons["Undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        XCTAssertFalse(undo.isEnabled, "nothing to undo at the start")

        // Klondike's stock is pile 11, holding 24 cards; turning it puts a card on the waste, pile 12.
        app.descendants(matching: .any)["pile11-23"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["pile12-0"].waitForExistence(timeout: 2))
        XCTAssertTrue(undo.isEnabled)

        undo.tap()
        XCTAssertTrue(app.descendants(matching: .any)["pile11-23"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.descendants(matching: .any)["pile12-0"].exists)

        app.buttons["Hint"].tap()
        // The hint either plays out on the table or explains itself; either way the button comes back.
        let hint = app.buttons["Hint"]
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: hint)
        waitForExpectations(timeout: 5)

        app.buttons["Rules"].tap()
        XCTAssertTrue(app.staticTexts["Goal"].waitForExistence(timeout: 3))
        app.buttons["Done"].tap()

        app.buttons["All Games"].tap()
        XCTAssertTrue(app.staticTexts["FreeCell"].waitForExistence(timeout: 3))
    }

    func testDragToAFreeCell() {
        let app = XCUIApplication()
        app.launchArguments = ["-demoGame", "freecell", "-demoSeed", "3", "-AppleLanguages", "(en)", "-autoMove", "NO"]
        app.launch()
        // FreeCell's first column is pile 8, seven cards deep; the free cells are piles 0 to 3.
        let card = app.descendants(matching: .any)["pile8-6"]
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.press(forDuration: 0.1, thenDragTo: app.descendants(matching: .any)["spot1"])
        XCTAssertTrue(app.descendants(matching: .any)["pile1-0"].waitForExistence(timeout: 2), "the card lands in the cell")
        XCTAssertFalse(app.descendants(matching: .any)["pile8-6"].exists)
    }

    func testEveryGameOpens() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)"]
        app.launch()
        for name in ["Klondike", "Spider", "FreeCell", "Pyramid"] {
            let tile = app.buttons.containing(.staticText, identifier: name).firstMatch
            XCTAssertTrue(tile.waitForExistence(timeout: 5), name)
            tile.tap()
            XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 5), name)
            app.buttons["All Games"].tap()
        }
    }
}
