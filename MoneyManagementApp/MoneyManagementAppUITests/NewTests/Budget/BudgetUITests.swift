
import XCTest

@MainActor
final class BudgetUITests: XCTestCase {
    
    private var app: XCUIApplication!
    private let monthNumber = Calendar.current.component(.month, from: Date())
    private var monthLabel: String {
        let components = Calendar.current.dateComponents([.year, .month], from: Date())
        return "\(components.year ?? 0)年\(components.month ?? 0)月"
    }
    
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
        XCTAssertTrue(element.waitForExistence(timeout: 5), file: file, line: line)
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
    
    /// ホーム画面で、今日の支出を記録する
    private func record(keys: [String], memo: String? = nil) {
        for key in keys {
            tap(element("home.key.\(key)"))
        }
        if let memo {
            tap(element("home.memoField"))
            element("home.memoField").typeText("\(memo)\n")
        }
        tap(element("home.confirmButton"))
        // 確定の表示が終わるまで待つ
        waitUntil { self.element("home.confirmButton").isEnabled }
    }
    
    /// 金額の入力欄を、指定した金額に書き換える
    private func replaceAmount(with amount: String) {
        let field = app.textFields.firstMatch
        tap(field)
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 10))
        field.typeText(amount)
    }
    
    /// 予算設定シートで、カテゴリーの予算を設定する(適用範囲は初期値の「この月以降すべて」)
    private func setBudget(category: String, amount: String) {
        tap(button(containing: category))
        replaceAmount(with: amount)
        tap(app.buttons["保存"])
    }
    
    /// 食費の支出12,345円(メモ付き)、交通費の支出2,000円を記録し、
    /// 食費30,000円・交通費10,000円の予算を設定して、予算画面を開く
    private func prepareData() {
        record(keys: ["1", "2", "3", "4", "5"], memo: "社食")
        
        tap(element("home.categoryCard"))
        tap(button(containing: "交通費"))
        record(keys: ["2", "00", "0"])
        
        tap(app.tabBars.buttons["予算"])
        tap(app.buttons["予算を設定"])
        setBudget(category: "食費", amount: "30000")
        setBudget(category: "交通費", amount: "10000")
    }
    
    private func closeSetupSheet() {
        tap(app.buttons["完了"])
    }
    
    /// カテゴリーのカードを返す
    private func card(_ name: String) -> XCUIElement {
        button(containing: name)
    }
    
    private func assertCategoryCard(
        _ name: String,
        icon: String,
        budget: String,
        spent: String,
        remaining: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let card = card(name)
        assertExists(card, file: file, line: line)
        assertExists(card.images[icon], file: file, line: line)
        assertExists(card.staticTexts[name], file: file, line: line)
        assertExists(card.staticTexts[budget], file: file, line: line)
        assertExists(card.staticTexts[spent], file: file, line: line)
        assertExists(card.staticTexts[remaining], file: file, line: line)
    }
    
    // MARK: - 総予算画面
    
    func testTotalBudgetAndSpent() {
        launch()
        prepareData()
        
        // 設定シートの総予算
        assertExists(app.staticTexts["\(monthNumber)月の総予算"])
        assertExists(app.staticTexts["¥40,000"])
        
        closeSetupSheet()
        
        // 予算画面の総予算・使用済み
        assertExists(app.staticTexts["総予算"])
        assertExists(app.staticTexts["¥40,000"])
        assertExists(app.staticTexts["¥14,345"])
    }
    
    func testCategoryCards() {
        launch()
        prepareData()
        closeSetupSheet()
        
        assertCategoryCard("食費", icon: "fork.knife", budget: "¥30,000", spent: "¥12,345", remaining: "¥17,655")
        assertCategoryCard("交通費", icon: "car", budget: "¥10,000", spent: "¥2,000", remaining: "¥8,000")
    }
    
    func testBudgetChangeIsRecalculatedOnList() {
        launch()
        prepareData()
        closeSetupSheet()
        
        // 食費の予算を30,000円から20,000円に変更する
        tap(card("食費"))
        tap(button(containing: "予算を変更"))
        replaceAmount(with: "20000")
        tap(app.buttons["保存"])
        tap(app.navigationBars.buttons.element(boundBy: 0))
        
        assertExists(app.staticTexts["¥30,000"])
        assertExists(app.staticTexts["¥14,345"])
        assertCategoryCard("食費", icon: "fork.knife", budget: "¥20,000", spent: "¥12,345", remaining: "¥7,655")
        assertCategoryCard("交通費", icon: "car", budget: "¥10,000", spent: "¥2,000", remaining: "¥8,000")
    }
    
    // MARK: - カテゴリーごとの予算画面
    
    func testCategoryDetail() {
        launch()
        prepareData()
        closeSetupSheet()
        
        tap(card("食費"))
        
        assertExists(app.navigationBars["食費の予算"])
        assertExists(app.images["fork.knife"])
        assertExists(app.staticTexts[monthLabel])
        assertExists(app.staticTexts["¥30,000"])
        assertExists(app.staticTexts["¥17,655"])
        assertExists(app.staticTexts["この月の支出(1件)"])
        
        // その月のメモと金額が、同じ行に表示される
        let memo = app.staticTexts["社食"]
        assertExists(memo)
        let amounts = app.staticTexts.matching(identifier: "¥12,345").allElementsBoundByIndex
        XCTAssertTrue(amounts.contains { abs($0.frame.midY - memo.frame.midY) < 10 })
    }
    
    func testBudgetChangeIsRecalculatedOnDetail() {
        launch()
        prepareData()
        closeSetupSheet()
        
        tap(card("食費"))
        tap(button(containing: "予算を変更"))
        replaceAmount(with: "20000")
        tap(app.buttons["保存"])
        
        assertExists(app.staticTexts["¥20,000"])
        assertExists(app.staticTexts["¥7,655"])
    }
}
