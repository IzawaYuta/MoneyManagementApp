
import Foundation
import SwiftData
import Testing
@testable import MoneyManagementApp

@MainActor
struct CategoryServiceTests {
    
    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }
    
    init() throws {
        let schema = Schema(versionedSchema: SchemaV3.self)
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,
            cloudKitDatabase: .none
        )
        container = try ModelContainer(for: schema, configurations: [configuration])
    }
    
    private func fetchCategories() throws -> [SchemaV3.Category] {
        try context.fetch(FetchDescriptor<SchemaV3.Category>())
    }
    
    /// 上書き・削除のテストで使う、登録済みのカテゴリー
    private func addSample(name: String = "食費") throws -> SchemaV3.Category {
        try CategoryService.add(
            name: name,
            imageName: "fork.knife",
            colorHex: "#FF6B6B",
            in: context
        )
    }
    
    // MARK: - 新規登録
    
    @Test("新規登録: 名前の前後の空白が消えている")
    func addTrimsName() throws {
        try CategoryService.add(
            name: " 　食費　 \n",
            imageName: "fork.knife",
            colorHex: "#FF6B6B",
            in: context
        )
        
        let categories = try fetchCategories()
        #expect(categories.count == 1)
        #expect(categories.first?.name == "食費")
    }
    
    @Test("新規登録: 名前が空白だと登録できない", arguments: ["", " ", "　", " 　\t\n"])
    func addRejectsBlankName(name: String) {
        #expect(!CategoryService.isValid(name: name, imageName: "fork.knife", colorHex: "#FF6B6B"))
    }
    
    @Test("新規登録: アイコンが未選択だと登録できない")
    func addRejectsNilIcon() {
        #expect(!CategoryService.isValid(name: "食費", imageName: nil, colorHex: "#FF6B6B"))
    }
    
    @Test("新規登録: カラーが未選択だと登録できない")
    func addRejectsNilColor() {
        #expect(!CategoryService.isValid(name: "食費", imageName: "fork.knife", colorHex: nil))
    }
    
    // MARK: - 上書き
    
    @Test("上書き: 名前の前後の空白が消えている")
    func updateTrimsName() throws {
        let category = try addSample()
        
        try CategoryService.update(
            category,
            name: " 　日用品　 \n",
            imageName: "basket",
            colorHex: "#69DB7C",
            in: context
        )
        
        let categories = try fetchCategories()
        #expect(categories.count == 1)
        #expect(categories.first?.name == "日用品")
        #expect(categories.first?.imageName == "basket")
        #expect(categories.first?.colorHex == "#69DB7C")
    }
    
    @Test("上書き: 名前が空白だと上書きできない", arguments: ["", " ", "　", " 　\t\n"])
    func updateRejectsBlankName(name: String) {
        #expect(!CategoryService.isValid(name: name, imageName: "basket", colorHex: "#69DB7C"))
    }
    
    @Test("上書き: アイコンが未選択だと上書きできない")
    func updateRejectsNilIcon() {
        #expect(!CategoryService.isValid(name: "日用品", imageName: nil, colorHex: "#69DB7C"))
    }
    
    @Test("上書き: カラーが未選択だと上書きできない")
    func updateRejectsNilColor() {
        #expect(!CategoryService.isValid(name: "日用品", imageName: "basket", colorHex: nil))
    }
    
    // MARK: - 削除
    
    @Test("削除: 選択したカテゴリーだけが削除される")
    func deleteRemovesSelectedCategory() throws {
        let target = try addSample(name: "食費")
        let other = try addSample(name: "日用品")
        let targetID = target.id
        let otherID = other.id
        
        try CategoryService.delete(ids: [targetID], in: context)
        
        let ids = try fetchCategories().map(\.id)
        #expect(ids == [otherID])
    }
    
    // MARK: - 収支
    
    @Test("新規登録: 収支を指定しないと支出になる")
    func addDefaultsToExpense() throws {
        let category = try addSample()
        
        #expect(category.type == .expense)
    }
    
    @Test("新規登録: 選択した収支で保存される", arguments: TransactionType.allCases)
    func addSavesType(type: TransactionType) throws {
        try CategoryService.add(
            name: "給与", imageName: "house", colorHex: "#4DABF7",
            type: type, in: context
        )
        
        #expect(try fetchCategories().first?.type == type)
    }
    
    @Test("上書き: 選択した収支で保存される")
    func updateSavesType() throws {
        let category = try addSample()
        
        for type in [TransactionType.income, .expense] {
            try CategoryService.update(
                category, name: "食費", imageName: "fork.knife", colorHex: "#FF6B6B",
                type: type, in: context
            )
            #expect(category.type == type)
        }
    }
    
    @Test("支出から収入に変えると、過去の月を含めて予算がすべて削除される")
    func changingToIncomeDeletesBudgets() throws {
        let target = try addSample(name: "食費")
        let other = try addSample(name: "日用品")
        let otherID = other.id
        for (id, month) in [(target.id, 202001), (target.id, 209901), (otherID, 202001)] {
            context.insert(SchemaV2.Budget(categoryID: id, type: .expense, amount: 1000, startMonth: month))
        }
        
        try CategoryService.update(
            target, name: "食費", imageName: "fork.knife", colorHex: "#FF6B6B",
            type: .income, in: context
        )
        
        let budgets = try context.fetch(FetchDescriptor<SchemaV2.Budget>())
        #expect(budgets.map(\.categoryID) == [otherID])
    }
}
