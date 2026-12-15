
import Foundation
import SwiftData

@MainActor
enum UsualRecordService {
    
    /// 前後の空白・改行(全角スペース、タブを含む)を取り除く
    static func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    /// 保存できる条件(金額は¥0でも可。未入力は¥0として扱う)
    static func canSave(
        title: String,
        amountText: String,
        category: Category?,
        paymentMethod: PaymentMethod?
    ) -> Bool {
        !trimmed(title).isEmpty
        && (amountText.isEmpty || Int(amountText) != nil)
        && category != nil
        && paymentMethod != nil
    }
    
    /// いつもの収支を保存する(`record` が nil なら新規登録、渡されていれば上書き)
    /// - 保存できない内容のときは、何も変えず nil を返す
    @discardableResult
    static func save(
        _ record: UsualRecord? = nil,
        title: String,
        amountText: String,
        type: TransactionType,
        memo: String,
        category: Category?,
        paymentMethod: PaymentMethod?,
        in context: ModelContext
    ) -> UsualRecord? {
        guard canSave(
            title: title,
            amountText: amountText,
            category: category,
            paymentMethod: paymentMethod
        ) else { return nil }
        
        let resolvedTitle = trimmed(title)
        let resolvedMemo = trimmed(memo).isEmpty ? "" : memo
        
        let target = record ?? UsualRecord(
            title: resolvedTitle,
            amount: Int(amountText) ?? 0,
            typeRaw: type.rawValue,
            memo: resolvedMemo
        )
        
        target.title = resolvedTitle
        target.amount = Int(amountText) ?? 0
        target.typeRaw = type.rawValue
        target.memo = resolvedMemo
        target.categoryID = category?.id
        target.categoryName = category?.name
        target.categoryImageName = category?.imageName
        target.categoryColorHex = category?.colorHex
        target.paymentMethodID = paymentMethod?.id
        target.paymentMethodName = paymentMethod?.name
        
        if record == nil {
            context.insert(target)
        }
        return target
    }
}
