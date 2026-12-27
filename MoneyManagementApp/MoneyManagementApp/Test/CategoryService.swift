import Foundation
import SwiftData

@MainActor
enum CategoryService {
    
    /// 名前の前後の空白・改行(全角スペース、タブを含む)を取り除く。途中の空白は残す
    static func trimmedName(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    /// 保存ボタンを押せる条件(AddCategoryView.canSave と同じ)
    static func isValid(name: String, imageName: String?, colorHex: String?) -> Bool {
        !trimmedName(name).isEmpty
        && imageName != nil
        && colorHex != nil
    }
    
    /// 末尾(最大sortIndex + 1)にカテゴリーを追加する(名前の前後の空白は削除して保存)
    @discardableResult
    static func add(
        name: String,
        imageName: String,
        colorHex: String,
        type: TransactionType = .expense,
        in context: ModelContext
    ) throws -> Category {
        let all = try context.fetch(FetchDescriptor<Category>())
        let newSortIndex = (all.map(\.sortIndex).max() ?? -1) + 1
        
        let category = Category(
            name: trimmedName(name),
            imageName: imageName,
            colorHex: colorHex,
            sortIndex: newSortIndex,
            type: type
        )
        context.insert(category)
        return category
    }
    
    /// 名前・アイコン・色を更新する(名前の前後の空白は削除して保存。sortIndexは変えない)
    /// - 記録済みの収支・いつもの収支のコピーも、同じ内容に更新する
    static func update(
        _ category: Category,
        name: String,
        imageName: String,
        colorHex: String,
        type: TransactionType? = nil,   // nilなら収支は変えない
        in context: ModelContext,
        now: Date = Date(),
        calendar: Calendar = .current
    ) throws {
        category.name = trimmedName(name)
        category.imageName = imageName
        category.colorHex = colorHex
        if let type {
            // 支出から収入に変わるときは、今月以降の予算を削除する(過去の月は残す)
            if category.type == .expense && type == .income {
                try BudgetService.removeBudgets(
                    categoryID: category.id,
                    fromMonth: YearMonth.make(from: now, calendar: calendar),
                    context: context
                )
            }
            category.type = type
        }
        
        try RecordSyncService.sync(category, in: context)
    }
    
    /// 指定IDのカテゴリーを削除し、残りのsortIndexを0から詰め直す
    /// - 削除するカテゴリーの予算は、今月以降を削除する(過去の月は残す)
    static func delete(
        ids: Set<UUID>,
        in context: ModelContext,
        now: Date = Date(),
        calendar: Calendar = .current
    ) throws {
        let all = try context.fetch(
            FetchDescriptor<Category>(sortBy: [SortDescriptor(\.sortIndex)])
        )
        let currentMonth = YearMonth.make(from: now, calendar: calendar)
        
        for category in all where ids.contains(category.id) {
            try BudgetService.removeBudgets(
                categoryID: category.id, fromMonth: currentMonth, context: context
            )
            context.delete(category)
        }
        
        let remaining = all.filter { !ids.contains($0.id) }
        for (index, category) in remaining.enumerated() {
            category.sortIndex = index
        }
    }
}
