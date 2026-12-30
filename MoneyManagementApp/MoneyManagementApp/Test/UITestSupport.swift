
import Foundation
import SwiftData
import UIKit

/// UIテスト用の起動設定。起動引数 "-uiTesting" があるときだけ有効になる
enum UITestSupport {
    static let isUITesting = ProcessInfo.processInfo.arguments.contains("-uiTesting")
    /// "-uiTestingNoSeed" を付けると、テスト用データを入れずに起動する
    static let usesSeedData = !ProcessInfo.processInfo.arguments.contains("-uiTestingNoSeed")
    
    /// "-uiTestingReceipt" を付けると、カメラの代わりにテスト用の読み取り結果を開く
    static let usesTestReceipt = isUITesting
    && ProcessInfo.processInfo.arguments.contains("-uiTestingReceipt")
    
    static func testReceipt() -> ReceiptConfirmation {
        let date = Calendar.current.date(from: DateComponents(year: 2020, month: 1, day: 15))
        return ReceiptConfirmation(
            image: UIImage(systemName: "doc.text.image") ?? UIImage(),
            result: ReceiptResult(date: date, amount: 1280, storeName: "ローソン", rawText: "")
        )
    }

    /// テスト用のカテゴリー・支払方法(記録は入れない)
    @MainActor
    static func seed(_ context: ModelContext) {
        guard usesSeedData else { return }

        context.insert(Category(name: "食費", imageName: "fork.knife", colorHex: "#FF6B6B", sortIndex: 0))
        context.insert(Category(name: "交通費", imageName: "car", colorHex: "#FFD43B", sortIndex: 1))
        context.insert(Category(name: "給与", imageName: "house", colorHex: "#4DABF7", sortIndex: 2, type: .income))
        
        context.insert(PaymentMethod(name: "現金", type: .cash, sortIndex: 0))
        context.insert(PaymentMethod(name: "メインカード", type: .creditCard, memo: "毎月27日引き落とし", sortIndex: 1))

        try? context.save()
    }
}
