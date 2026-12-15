
import Foundation
import SwiftData
import Testing
@testable import MoneyManagementApp

@MainActor
struct BudgetServiceTests {
    
    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }
    private let categoryID = UUID()
    private let otherCategoryID = UUID()
    
    private let november = 202611
    private let december = 202612
    private let january = 202701
    
    init() throws {
        let schema = Schema(versionedSchema: SchemaV2.self)
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,
            cloudKitDatabase: .none
        )
        container = try ModelContainer(for: schema, configurations: [configuration])
    }
    
    private func apply(
        _ amount: Int,
        month: Int,
        scope: BudgetScope,
        categoryID: UUID? = nil
    ) throws {
        try BudgetService.apply(
            amount: amount,
            categoryID: categoryID ?? self.categoryID,
            type: .expense,
            month: month,
            scope: scope,
            context: context
        )
    }
    
    private func allBudgets() throws -> [SchemaV2.Budget] {
        try context.fetch(FetchDescriptor<SchemaV2.Budget>())
    }
    
    /// 指定した月に適用される予算の金額(なければ nil)
    private func appliedAmount(month: Int, categoryID: UUID? = nil) throws -> Int? {
        let id = categoryID ?? self.categoryID
        let budgets = try allBudgets().filter { $0.categoryID == id }
        return BudgetService.applied(in: budgets, type: .expense, month: month)?.amount
    }
    
    // MARK: - 金額
    
    @Test("選択した月に、選択したカテゴリーの金額が保存される")
    func savesAmountForCategoryAndMonth() throws {
        try apply(30000, month: november, scope: .thisMonthOnly)
        try apply(10000, month: november, scope: .thisMonthOnly, categoryID: otherCategoryID)
        
        #expect(try appliedAmount(month: november) == 30000)
        #expect(try appliedAmount(month: november, categoryID: otherCategoryID) == 10000)
        
        let budget = try #require(try allBudgets().first { $0.categoryID == categoryID })
        #expect(budget.startMonth == november)
        #expect(budget.type == .expense)
    }
    
    @Test("¥0では保存されない", arguments: [0, -1])
    func doesNotSaveZeroAmount(amount: Int) throws {
        try apply(amount, month: november, scope: .thisMonthOnly)
        try apply(amount, month: november, scope: .fromThisMonth)
        
        #expect(try allBudgets().isEmpty)
    }
    
    @Test("設定済みの予算を¥0にしても、¥0の予算は保存されない")
    func doesNotKeepZeroAmountBudget() throws {
        try apply(30000, month: november, scope: .fromThisMonth)
        
        try apply(0, month: december, scope: .thisMonthOnly)
        try apply(0, month: january, scope: .fromThisMonth)
        
        #expect(try allBudgets().allSatisfy { $0.amount > 0 })
    }
    
    // MARK: - 適用範囲
    
    @Test("この月のみ: 選択した月だけに保存される")
    func thisMonthOnlySavesOnlySelectedMonth() throws {
        try apply(20000, month: december, scope: .thisMonthOnly)
        
        #expect(try appliedAmount(month: november) == nil)
        #expect(try appliedAmount(month: december) == 20000)
        #expect(try appliedAmount(month: january) == nil)
    }
    
    @Test("この月のみ: 設定済みの予算があっても、他の月は元の金額のまま")
    func thisMonthOnlyKeepsOtherMonths() throws {
        try apply(10000, month: november, scope: .fromThisMonth)
        
        try apply(20000, month: december, scope: .thisMonthOnly)
        
        #expect(try appliedAmount(month: november) == 10000)
        #expect(try appliedAmount(month: december) == 20000)
        #expect(try appliedAmount(month: january) == 10000)
    }
    
    @Test("この月以降すべて: 選択した月以降に保存される")
    func fromThisMonthSavesFromSelectedMonth() throws {
        try apply(20000, month: december, scope: .fromThisMonth)
        
        #expect(try appliedAmount(month: november) == nil)
        #expect(try appliedAmount(month: december) == 20000)
        #expect(try appliedAmount(month: january) == 20000)
        #expect(try appliedAmount(month: 203012) == 20000)
    }
    
    @Test("この月以降すべて: 選択した月より前は元の金額のまま")
    func fromThisMonthKeepsEarlierMonths() throws {
        try apply(10000, month: november, scope: .fromThisMonth)
        
        try apply(20000, month: december, scope: .fromThisMonth)
        
        #expect(try appliedAmount(month: november) == 10000)
        #expect(try appliedAmount(month: december) == 20000)
        #expect(try appliedAmount(month: january) == 20000)
    }
}
