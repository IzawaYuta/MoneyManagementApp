
import Foundation
import SwiftData
import Testing
@testable import MoneyManagementApp

@MainActor
struct CategoryServiceTests {
    
    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }
    
    init() throws {
        let schema = Schema(versionedSchema: SchemaV2.self)
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,
            cloudKitDatabase: .none
        )
        container = try ModelContainer(for: schema, configurations: [configuration])
    }
    
    private func fetchCategories() throws -> [SchemaV1.Category] {
        try context.fetch(FetchDescriptor<SchemaV1.Category>())
    }
    
    /// 上書き・削除のテストで使う、登録済みのカテゴリー
    private func addSample(name: String = "食費") throws -> SchemaV1.Category {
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
}
