
import XCTest

@MainActor
final class CalendarUITests: XCTestCase {
    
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
    
    private func row(containing text: String) -> XCUIElement {
        app.buttons.matching(
            NSPredicate(format: "identifier == %@ AND label CONTAINS %@", "calendar.transactionRow", text)
        ).firstMatch
    }
    
    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 5), file: file, line: line)
        element.tap()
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
    
    /// 今日の枠の表示(金額の桁区切りを除く)
    private func todayCellText() -> String {
        element("calendar.day.\(today)").label.replacingOccurrences(of: ",", with: "")
    }
    
    /// ホーム画面で、今日の支出を記録する
    private func record(keys: [String], memo: String) {
        for key in keys {
            tap(element("home.key.\(key)"))
        }
        tap(element("home.memoField"))
        element("home.memoField").typeText("\(memo)\n")
        tap(element("home.confirmButton"))
        // 確定の表示が終わるまで待つ
        waitUntil { self.element("home.confirmButton").isEnabled }
    }
    
    private func openCalendar() {
        tap(app.tabBars.buttons["記録"])
    }
    
    // MARK: - 表示
    
    func testDetailIsShownOnSavedDate() {
        launch()
        record(keys: ["8", "00"], memo: "社食")
        openCalendar()
        
        XCTAssertTrue(row(containing: "社食").waitForExistence(timeout: 5))
        
        let otherDay = today == 1 ? 2 : 1
        tap(element("calendar.day.\(otherDay)"))
        waitUntil { !self.row(containing: "社食").exists }
        
        tap(element("calendar.day.\(today)"))
        XCTAssertTrue(row(containing: "社食").waitForExistence(timeout: 5))
    }
    
    func testSameDayAmountsAreSummed() {
        launch()
        record(keys: ["5", "00"], memo: "朝食")
        record(keys: ["7", "00"], memo: "昼食")
        openCalendar()
        
        waitUntil { self.todayCellText().contains("1200") }
    }
    
    func testDeletedRecordIsNotShown() {
        launch()
        record(keys: ["8", "00"], memo: "社食")
        openCalendar()
        
        tap(row(containing: "社食"))
        tap(app.buttons["削除"])
        tap(app.alerts.buttons["削除"])
        
        waitUntil { !self.row(containing: "社食").exists }
        XCTAssertTrue(app.staticTexts["この日の記録はありません"].waitForExistence(timeout: 5))
        waitUntil { !self.todayCellText().contains("800") }
    }
}
