
import Foundation
import SwiftData

@MainActor
enum FixedCostService {
    
    /// 予定日になった固定費を、収支(Transaction)として記録する
    /// - 有効な固定費だけが対象
    /// - 固定費を登録した日より前の予定日は記録しない
    /// - アプリを開かなかった間の分も、すべて記録する(予定日ごとに1件)
    /// - 記録した予定日(調整前)を lastRecordedDate に残し、同じ回を二重に記録しない
    /// - 土日祝の設定に合わせて、記録する日をずらす
    /// - 終了日を過ぎた予定日は記録しない
    /// - Returns: 記録した件数
    @discardableResult
    static func recordDue(
        in context: ModelContext,
        now: Date = Date(),
        calendar: Calendar = .current,
        businessDays: BusinessDayChecking? = nil
    ) throws -> Int {
        let businessDays = businessDays ?? JapaneseBusinessDays()
        let today = calendar.startOfDay(for: now)
        
        let costs = try context.fetch(FetchDescriptor<FixedCost>()).filter(\.isEnabled)
        guard !costs.isEmpty else { return 0 }
        
        let methods = Dictionary(
            try context.fetch(FetchDescriptor<PaymentMethod>()).map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        let transactions = try context.fetch(FetchDescriptor<SchemaV2.Transaction>())
        var nextSortIndex = (transactions.map(\.sortIndex).max() ?? -1) + 1
        var recorded = 0
        
        for cost in costs {
            var schedule = FixedCostDraft()
            schedule.frequency = cost.frequency
            schedule.customInterval = cost.customInterval
            schedule.customUnit = cost.customUnit
            schedule.startDate = cost.startDate
            schedule.endDate = cost.endDate
            schedule.holidayRule = cost.holidayRule
            
            let registered = calendar.startOfDay(for: cost.createdAt)
            let first = schedule.startIndex(for: registered, calendar: calendar)
            
            for n in first..<(first + 5000) {
                guard let base = schedule.occurrence(n, calendar: calendar) else { break }
                if let end = cost.endDate, base > end { break }
                
                let actual = schedule.adjusted(base, calendar: calendar, businessDays: businessDays)
                // まだ記録する日になっていない
                if calendar.startOfDay(for: actual) > today { break }
                // 登録した日より前の分は記録しない
                if calendar.startOfDay(for: base) < registered { continue }
                // すでに記録した回
                if let last = cost.lastRecordedDate,
                   calendar.startOfDay(for: base) <= calendar.startOfDay(for: last) { continue }
                
                let method = cost.paymentMethodID.flatMap { methods[$0] }
                context.insert(SchemaV2.Transaction(
                    date: actual,
                    amount: cost.amount,
                    type: cost.type,
                    memo: cost.memo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : cost.memo,
                    sortIndex: nextSortIndex,
                    categoryID: cost.categoryID,
                    categoryName: cost.categoryName,
                    categoryImageName: cost.categoryImageName,
                    categoryColorHex: cost.categoryColorHex,
                    paymentMethodID: cost.paymentMethodID,
                    paymentMethodName: cost.paymentMethodName,
                    paymentMethodType: method?.type,
                    paymentMethodMemo: method?.memo
                ))
                nextSortIndex += 1
                cost.lastRecordedDate = base
                recorded += 1
            }
        }
        
        if recorded > 0 {
            try context.save()
        }
        return recorded
    }
}
