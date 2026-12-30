
import XCTest

@MainActor
final class CategoryUITests: XCTestCase {
    
    private var app: XCUIApplication!
    
    private func launch(extraArguments: [String] = []) {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"] + extraArguments
        app.launch()
        XCTAssertTrue(element("home.confirmButton").waitForExistence(timeout: 10))
    }
    
    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }
    
    private func button(containing text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }
    
    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 5), file: file, line: line)
        element.tap()
    }
    
    func testExpenseShowsOnlyExpenseCategories() {
        launch()
        
        tap(element("home.categoryCard"))
        
        XCTAssertTrue(button(containing: "交通費").waitForExistence(timeout: 5))
        XCTAssertFalse(button(containing: "給与").exists)
    }
    
    func testIncomeShowsOnlyIncomeCategories() {
        launch()
        
        tap(app.segmentedControls.buttons["収入"])
        tap(element("home.categoryCard"))
        
        XCTAssertTrue(button(containing: "給与").waitForExistence(timeout: 5))
        XCTAssertFalse(button(containing: "交通費").exists)
    }
    
    func testAddFromIncomeSelectsIncome() {
        launch()
        
        tap(app.segmentedControls.buttons["収入"])
        tap(element("home.categoryCard"))
        tap(element("category.menuButton"))
        tap(app.buttons["追加"])
        
        let picker = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "収支")).firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        XCTAssertTrue(picker.label.contains("収入") || (picker.value as? String) == "収入")
    }
    
    func testConfirmWithoutCategoryShowsAlert() {
        launch(extraArguments: ["-uiTestingNoSeed"])
        
        tap(element("home.confirmButton"))
        
        XCTAssertTrue(app.alerts["カテゴリーを選択してください"].waitForExistence(timeout: 5))
    }
    
    // MARK: - 収支の切り替え
    
    func testSwitchingTypeReselectsCategory() {
        launch()
        let card = element("home.categoryCard")
        
        func waitForCard(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
            let expectation = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "label CONTAINS %@", name), object: card
            )
            XCTAssertEqual(XCTWaiter().wait(for: [expectation], timeout: 5), .completed, file: file, line: line)
        }
        
        waitForCard("食費")
        tap(app.segmentedControls.buttons["収入"])
        waitForCard("給与")
        tap(element("home.clearButton"))
        waitForCard("給与")
        tap(app.segmentedControls.buttons["支出"])
        waitForCard("食費")
    }
    
    // MARK: - 予算
    
    func testBudgetSetupShowsOnlyExpenseCategories() {
        launch()
        
        tap(app.tabBars.buttons["予算"])
        tap(app.buttons["予算を設定"])
        
        XCTAssertTrue(button(containing: "食費").waitForExistence(timeout: 5))
        XCTAssertFalse(button(containing: "給与").exists)
    }
}
