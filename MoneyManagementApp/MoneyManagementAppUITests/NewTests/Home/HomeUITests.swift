
import XCTest

@MainActor
final class HomeUITests: XCTestCase {
    
    private var app: XCUIApplication!
    
    private func launch(extraArguments: [String] = []) {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"] + extraArguments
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
        XCTAssertTrue(element.waitForExistence(timeout: 5), file: file, line: line)
        element.tap()
    }
    
    private func tapKeys(_ keys: String...) {
        for key in keys {
            tap(element("home.key.\(key)"))
        }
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
    
    /// 金額表示の数字だけを比べる(「¥1,000」→「1000」)
    private func assertAmount(_ expected: String, file: StaticString = #filePath, line: UInt = #line) {
        waitUntil(
            { self.element("home.amountText").label.filter(\.isNumber) == expected },
            file: file, line: line
        )
    }
    
    private func assertLabel(
        _ identifier: String,
        contains text: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        waitUntil({ self.element(identifier).label.contains(text) }, file: file, line: line)
    }
    
    // MARK: - 日付
    
    func testTodayButtonRestoresToday() {
        launch()
        let dateButton = element("home.dateButton")
        let todayLabel = dateButton.label
        
        // 今日以外の日を選ぶ
        let day = Calendar.current.component(.day, from: Date()) == 1 ? "2" : "1"
        tap(dateButton)
        tap(app.datePickers.staticTexts[day].firstMatch)
        waitUntil { dateButton.label != todayLabel }
        
        tap(dateButton)
        tap(app.buttons["今日"])
        waitUntil { dateButton.label == todayLabel }
    }
    
    // MARK: - カテゴリー・支払方法
    
    func testSelectedCategoryNameIsShown() {
        launch()
        
        tap(element("home.categoryCard"))
        tap(button(containing: "交通費"))
        
        assertLabel("home.categoryCard", contains: "交通費")
    }
    
    func testSelectedPaymentMethodNameIsShown() {
        launch()
        
        tap(element("home.paymentCard"))
        tap(button(containing: "メインカード"))
        
        assertLabel("home.paymentCard", contains: "メインカード")
    }
    
    // MARK: - いつもの収支
    
    func testUsualRecordIsAppliedToHome() {
        launch()
        
        // いつもの収支を登録する
        tap(element("home.usualListButton"))
        tap(element("home.usualRegisterButton"))
        
        tap(app.buttons.matching(
            NSPredicate(format: "label BEGINSWITH %@ AND identifier != %@", "カテゴリー", "home.categoryCard")
        ).firstMatch)
        tap(button(containing: "交通費"))
        tap(app.buttons.matching(
            NSPredicate(format: "label BEGINSWITH %@ AND identifier != %@", "支払方法", "home.paymentCard")
        ).firstMatch)
        tap(button(containing: "メインカード"))
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "収支")).firstMatch)
        tap(app.collectionViews.buttons["収入"])
        tap(element("usualEdit.titleField"))
        element("usualEdit.titleField").typeText("ランチ")
        tap(element("usualEdit.amountField"))
        element("usualEdit.amountField").typeText("800")
        tap(element("usualEdit.memoField"))
        element("usualEdit.memoField").typeText("社食")
        tap(element("usualEdit.saveButton"))
        
        // 一覧から選ぶ
        tap(button(containing: "ランチ"))
        
        assertAmount("800")
        assertLabel("home.categoryCard", contains: "交通費")
        assertLabel("home.paymentCard", contains: "メインカード")
        assertLabel("home.usualListButton", contains: "ランチ")
        XCTAssertEqual(element("home.memoField").value as? String, "社食")
        XCTAssertTrue(app.segmentedControls.buttons["収入"].isSelected)
    }
    
    // MARK: - 電卓
    
    func testCalculator() {
        launch()
        
        tapKeys("1", "00", "plus", "5", "0", "equals")
        assertAmount("150")
        
        tapKeys("minus", "3", "0", "equals")
        assertAmount("120")
        
        tapKeys("multiply", "2", "equals")
        assertAmount("240")
        
        tapKeys("divide", "4", "equals")
        assertAmount("60")
    }
    
    // MARK: - 確定・クリア
    
    func testConfirmResetsAmount() {
        launch()
        
        tapKeys("5", "00")
        assertAmount("500")
        
        tap(element("home.confirmButton"))
        assertAmount("0")
    }
    
    func testClearResetsAmountAndMemo() {
        launch()
        let memoField = element("home.memoField")
        let emptyValue = memoField.value as? String
        
        tapKeys("5", "00")
        tap(memoField)
        memoField.typeText("社食\n")
        XCTAssertEqual(memoField.value as? String, "社食")
        
        tap(element("home.clearButton"))
        
        assertAmount("0")
        waitUntil { memoField.value as? String == emptyValue }
    }
    
    // MARK: - レシート
    
    func testReceiptResultIsAppliedToHome() {
        launch(extraArguments: ["-uiTestingReceipt"])
        
        tap(element("home.receiptButton"))
        tap(app.buttons.matching(
            NSPredicate(format: "label == %@ AND identifier != %@", "確定", "home.confirmButton")
        ).firstMatch)
        
        assertAmount("1280")
        assertLabel("home.dateButton", contains: "2020")
        XCTAssertEqual(element("home.memoField").value as? String, "ローソン")
    }
}
