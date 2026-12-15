
import XCTest

@MainActor
final class FixedCostUITests: XCTestCase {
    
    private var app: XCUIApplication!
    private let today = Calendar.current.component(.day, from: Date())
    
    private func launch() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launch()
        XCTAssertTrue(element("home.confirmButton").waitForExistence(timeout: 10))
    }
    
    // MARK: - 部品
    
    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }
    
    private func button(containing text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }
    
    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 5), "\(element)", file: file, line: line)
        element.tap()
    }
    
    private func assertExists(
        _ element: XCUIElement,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertTrue(element.waitForExistence(timeout: 5), "\(element)", file: file, line: line)
    }
    
    private func waitUntil(
        _ condition: @escaping () -> Bool,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let predicate = NSPredicate { _, _ in condition() }
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: nil)
        XCTAssertEqual(XCTWaiter().wait(for: [expectation], timeout: 5), .completed, file: file, line: line)
    }
    
    /// 入力欄の中身を消して、新しい文字を入れる
    private func replaceText(in field: XCUIElement, with text: String) {
        tap(field)
        // カーソルを文字の末尾に移してから、消す
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 20))
        field.typeText(text)
    }
    
    private func openFixedCostList() {
        tap(app.tabBars.buttons["設定"])
        tap(app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS %@", "固定")
        ).firstMatch)
        assertExists(app.buttons["固定費を追加"])
    }
    
    /// 固定費を登録する(カテゴリー・支払方法は、先頭のものが自動で選ばれる)
    private func addFixedCost(title: String, amount: String) {
        tap(app.buttons["固定費を追加"])
        
        // キーボードで保存ボタンが隠れないように、数字キーボードの欄を先に入力する
        let amountField = app.textFields["¥0"]
        tap(amountField)
        amountField.typeText(amount)
        
        let titleField = app.textFields["例: 家賃"]
        tap(titleField)
        titleField.typeText("\(title)\n")
        
        tap(app.buttons["保存"])
    }
    
    private func assertListRow(
        title: String,
        frequency: String,
        amount: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        assertExists(app.staticTexts[title], file: file, line: line)
        assertExists(app.staticTexts[frequency], file: file, line: line)
        assertExists(app.staticTexts[amount], file: file, line: line)
    }
    
    // MARK: - 一覧の表示
    
    func testEmptyStateIsShown() {
        launch()
        openFixedCostList()
        
        assertExists(app.staticTexts["固定費がありません"])
    }
    
    func testRegisteredFixedCostIsShownInList() {
        launch()
        openFixedCostList()
        
        addFixedCost(title: "家賃", amount: "68000")
        
        assertListRow(title: "家賃", frequency: "毎月 \(today)日", amount: "¥68,000")
        XCTAssertFalse(app.staticTexts["固定費がありません"].exists)
    }
    
    func testOverwrittenFixedCostIsShownInList() {
        launch()
        openFixedCostList()
        addFixedCost(title: "家賃", amount: "68000")
        
        tap(button(containing: "家賃"))
        replaceText(in: app.textFields["例: 家賃"], with: "携帯電話")
        replaceText(in: app.textFields["¥0"], with: "4980")
        tap(button(containing: "頻度"))
        tap(app.buttons["毎日"])
        tap(app.buttons["保存"])
        
        assertListRow(title: "携帯電話", frequency: "毎日", amount: "¥4,980")
        waitUntil { !self.app.staticTexts["家賃"].exists }
    }
    
    func testDeletedFixedCostIsRemovedFromList() {
        launch()
        openFixedCostList()
        addFixedCost(title: "家賃", amount: "68000")
        
        tap(button(containing: "家賃"))
        let deleteButton = app.buttons["固定費を削除"]
        for _ in 0..<5 where !deleteButton.exists {
            app.swipeUp()
        }
        tap(deleteButton)
        tap(app.alerts.buttons["削除"])
        
        assertExists(app.staticTexts["固定費がありません"])
        waitUntil { !self.app.staticTexts["家賃"].exists }
    }
    
    // MARK: - 自動追加の表示
    
    func testAutoRecordedFixedCostIsShownInCalendar() {
        launch()
        openFixedCostList()
        addFixedCost(title: "家賃", amount: "68000")
        
        // ホーム画面を開くと、今日が予定日の固定費が記録される
        tap(app.tabBars.buttons["入力"])
        tap(app.tabBars.buttons["記録"])
        
        waitUntil {
            self.element("calendar.day.\(self.today)").label
                .replacingOccurrences(of: ",", with: "")
                .contains("68000")
        }
    }
}
