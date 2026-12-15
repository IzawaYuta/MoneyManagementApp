
import XCTest

@MainActor
final class MonthlyChartUITests: XCTestCase {
    
    private var app: XCUIApplication!
    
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
    
    /// ホーム画面で記録する(日付は今日)
    private func record(_ keys: String...) {
        for key in keys {
            tap(element("home.key.\(key)"))
        }
        tap(element("home.confirmButton"))
        // 確定の表示が終わるまで待つ
        waitUntil { self.element("home.confirmButton").isEnabled }
    }
    
    /// 食費に支出1,200円、交通費に支出300円、食費に収入5,000円を記録して、グラフを開く
    private func recordSamplesAndOpenChart() {
        record("5", "00")
        record("7", "00")
        
        tap(element("home.categoryCard"))
        tap(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "交通費")).firstMatch)
        record("3", "00")
        
        tap(element("home.categoryCard"))
        tap(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "食費")).firstMatch)
        tap(app.segmentedControls.buttons["収入"])
        record("5", "00", "0")
        
        openChart()
    }
    
    private func openChart() {
        tap(app.tabBars.buttons["グラフ"])
    }
    
    /// 合計欄の「収入」「支出」「合計」の金額を確認する(桁区切りは除く)
    private func assertTotal(
        _ title: String,
        _ amount: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let column = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier == %@ AND label BEGINSWITH %@", "chart.totalsCard", title)
        ).firstMatch
        waitUntil(
            { column.exists && column.label.replacingOccurrences(of: ",", with: "").hasSuffix(amount) },
            file: file, line: line
        )
    }
    
    /// 一覧の1行に、アイコン・カテゴリー名・金額が並んでいることを確認する
    private func assertRow(
        name: String,
        icon: String,
        amount: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let nameText = app.staticTexts[name]
        let iconImage = app.images[icon]
        let amountText = app.staticTexts[amount]
        
        XCTAssertTrue(nameText.waitForExistence(timeout: 5), file: file, line: line)
        XCTAssertTrue(iconImage.exists, file: file, line: line)
        XCTAssertTrue(amountText.exists, file: file, line: line)
        XCTAssertEqual(iconImage.frame.midY, nameText.frame.midY, accuracy: 10, file: file, line: line)
        XCTAssertEqual(amountText.frame.midY, nameText.frame.midY, accuracy: 10, file: file, line: line)
    }
    
    // MARK: - 表示
    
    func testCategoryIconAndTotalPerCategory() {
        launch()
        recordSamplesAndOpenChart()
        
        // 支出
        assertRow(name: "食費", icon: "fork.knife", amount: "-1,200")
        assertRow(name: "交通費", icon: "car", amount: "-300")
        
        // 収入
        tap(app.segmentedControls.buttons["収入"])
        assertRow(name: "食費", icon: "fork.knife", amount: "+5,000")
    }
    
    func testMonthlyTotals() {
        launch()
        recordSamplesAndOpenChart()
        
        assertTotal("収入", "¥5000")
        assertTotal("支出", "¥1500")
        assertTotal("合計", "+¥3500")
    }
    
    func testNegativeBalance() {
        launch()
        record("8", "00")
        openChart()
        
        assertTotal("収入", "¥0")
        assertTotal("支出", "¥800")
        assertTotal("合計", "-¥800")
    }
    
    func testRecordsAreShownOnlyInSavedMonth() {
        launch()
        record("8", "00")
        openChart()
        assertRow(name: "食費", icon: "fork.knife", amount: "-800")
        
        // 前の月には表示されない
        tap(app.buttons["chevron.left"])
        XCTAssertTrue(app.staticTexts["データがありません"].waitForExistence(timeout: 5))
        assertTotal("支出", "¥0")
        
        // 保存した月に戻ると表示される
        tap(app.buttons["chevron.right"])
        assertRow(name: "食費", icon: "fork.knife", amount: "-800")
        assertTotal("支出", "¥800")
    }
}
