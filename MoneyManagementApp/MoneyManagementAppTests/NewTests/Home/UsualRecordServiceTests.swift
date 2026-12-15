
import Foundation
import SwiftData
import Testing
@testable import MoneyManagementApp

@MainActor
struct UsualRecordServiceTests {
    
    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }
    private let category: SchemaV1.Category
    private let paymentMethod: SchemaV1.PaymentMethod
    
    init() throws {
        let schema = Schema(versionedSchema: SchemaV2.self)
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,
            cloudKitDatabase: .none
        )
        container = try ModelContainer(for: schema, configurations: [configuration])
        
        category = SchemaV1.Category(name: "食費", imageName: "fork.knife", colorHex: "#FF6B6B")
        paymentMethod = SchemaV1.PaymentMethod(name: "現金", type: .cash)
        container.mainContext.insert(category)
        container.mainContext.insert(paymentMethod)
    }
    
    private func fetchRecords() throws -> [SchemaV2.UsualRecord] {
        try context.fetch(FetchDescriptor<SchemaV2.UsualRecord>())
    }
    
    /// 上書きのテストで使う、登録済みのいつもの収支
    private func addSample() throws -> SchemaV2.UsualRecord {
        try #require(UsualRecordService.save(
            title: "ランチ", amountText: "800", type: .expense, memo: "社食",
            category: category, paymentMethod: paymentMethod, in: context
        ))
    }
    
    // MARK: - 新規登録
    
    @Test("新規登録: タイトルの前後の空白が削除される")
    func addTrimsTitle() throws {
        UsualRecordService.save(
            title: " 　ランチ　 \n", amountText: "800", type: .expense, memo: "",
            category: category, paymentMethod: paymentMethod, in: context
        )
        
        #expect(try fetchRecords().first?.title == "ランチ")
    }
    
    @Test("新規登録: タイトルが空白だと保存されない", arguments: ["", " ", "　", " 　\t\n"])
    func addRejectsBlankTitle(title: String) throws {
        UsualRecordService.save(
            title: title, amountText: "800", type: .expense, memo: "",
            category: category, paymentMethod: paymentMethod, in: context
        )
        
        #expect(try fetchRecords().isEmpty)
    }
    
    @Test("新規登録: 選択したタイプで保存される")
    func addSavesType() throws {
        for type in TransactionType.allCases {
            let record = try #require(UsualRecordService.save(
                title: "ランチ", amountText: "800", type: type, memo: "",
                category: category, paymentMethod: paymentMethod, in: context
            ))
            #expect(record.typeRaw == type.rawValue)
        }
    }
    
    @Test("新規登録: 入力した金額と¥0が保存される", arguments: [("800", 800), ("0", 0)])
    func addSavesAmount(amountText: String, expected: Int) throws {
        #expect(UsualRecordService.canSave(
            title: "ランチ", amountText: amountText,
            category: category, paymentMethod: paymentMethod
        ))
        
        UsualRecordService.save(
            title: "ランチ", amountText: amountText, type: .expense, memo: "",
            category: category, paymentMethod: paymentMethod, in: context
        )
        
        #expect(try fetchRecords().first?.amount == expected)
    }
    
    @Test("新規登録: 選択したカテゴリー・支払方法が保存される")
    func addSavesCategoryAndPaymentMethod() throws {
        _ = try addSample()
        
        let record = try #require(try fetchRecords().first)
        #expect(record.categoryID == category.id)
        #expect(record.paymentMethodID == paymentMethod.id)
    }
    
    @Test("新規登録: カテゴリーが未選択だと保存されない")
    func addRejectsNilCategory() throws {
        UsualRecordService.save(
            title: "ランチ", amountText: "800", type: .expense, memo: "",
            category: nil, paymentMethod: paymentMethod, in: context
        )
        
        #expect(try fetchRecords().isEmpty)
    }
    
    @Test("新規登録: 支払方法が未選択だと保存されない")
    func addRejectsNilPaymentMethod() throws {
        UsualRecordService.save(
            title: "ランチ", amountText: "800", type: .expense, memo: "",
            category: category, paymentMethod: nil, in: context
        )
        
        #expect(try fetchRecords().isEmpty)
    }
    
    @Test("新規登録: メモが保存され、未入力・空白は空文字になる",
          arguments: [("社食", "社食"), ("", ""), (" 　\t\n", "")])
    func addSavesMemo(memo: String, expected: String) throws {
        UsualRecordService.save(
            title: "ランチ", amountText: "800", type: .expense, memo: memo,
            category: category, paymentMethod: paymentMethod, in: context
        )
        
        #expect(try fetchRecords().first?.memo == expected)
    }
    
    // MARK: - 上書き
    
    @Test("上書き: タイトルの前後の空白が削除される")
    func updateTrimsTitle() throws {
        let record = try addSample()
        
        UsualRecordService.save(
            record, title: " 　夕食　 \n", amountText: "800", type: .expense, memo: "",
            category: category, paymentMethod: paymentMethod, in: context
        )
        
        #expect(try fetchRecords().count == 1)
        #expect(record.title == "夕食")
    }
    
    @Test("上書き: タイトルが空白だと上書きされない", arguments: ["", " ", "　", " 　\t\n"])
    func updateRejectsBlankTitle(title: String) throws {
        let record = try addSample()
        
        UsualRecordService.save(
            record, title: title, amountText: "800", type: .expense, memo: "",
            category: category, paymentMethod: paymentMethod, in: context
        )
        
        #expect(record.title == "ランチ")
    }
    
    @Test("上書き: 選択したタイプで保存される")
    func updateSavesType() throws {
        let record = try addSample()
        
        for type in TransactionType.allCases {
            UsualRecordService.save(
                record, title: "ランチ", amountText: "800", type: type, memo: "",
                category: category, paymentMethod: paymentMethod, in: context
            )
            #expect(record.typeRaw == type.rawValue)
        }
    }
    
    @Test("上書き: 入力した金額と¥0が保存される", arguments: [("1200", 1200), ("0", 0)])
    func updateSavesAmount(amountText: String, expected: Int) throws {
        let record = try addSample()
        #expect(UsualRecordService.canSave(
            title: "ランチ", amountText: amountText,
            category: category, paymentMethod: paymentMethod
        ))
        
        UsualRecordService.save(
            record, title: "ランチ", amountText: amountText, type: .expense, memo: "",
            category: category, paymentMethod: paymentMethod, in: context
        )
        
        #expect(record.amount == expected)
    }
    
    @Test("上書き: 選択したカテゴリー・支払方法が保存される")
    func updateSavesCategoryAndPaymentMethod() throws {
        let record = try addSample()
        let newCategory = SchemaV1.Category(name: "交通費", imageName: "car", colorHex: "#FFD43B")
        let newMethod = SchemaV1.PaymentMethod(name: "PayPay", type: .qrCode)
        context.insert(newCategory)
        context.insert(newMethod)
        
        UsualRecordService.save(
            record, title: "ランチ", amountText: "800", type: .expense, memo: "",
            category: newCategory, paymentMethod: newMethod, in: context
        )
        
        #expect(record.categoryID == newCategory.id)
        #expect(record.paymentMethodID == newMethod.id)
    }
    
    @Test("上書き: カテゴリーが未選択だと上書きされない")
    func updateRejectsNilCategory() throws {
        let record = try addSample()
        
        UsualRecordService.save(
            record, title: "ランチ", amountText: "800", type: .expense, memo: "",
            category: nil, paymentMethod: paymentMethod, in: context
        )
        
        #expect(record.categoryID == category.id)
    }
    
    @Test("上書き: 支払方法が未選択だと上書きされない")
    func updateRejectsNilPaymentMethod() throws {
        let record = try addSample()
        
        UsualRecordService.save(
            record, title: "ランチ", amountText: "800", type: .expense, memo: "",
            category: category, paymentMethod: nil, in: context
        )
        
        #expect(record.paymentMethodID == paymentMethod.id)
    }
    
    @Test("上書き: メモが保存され、未入力・空白は空文字になる",
          arguments: [("会食", "会食"), ("", ""), (" 　\t\n", "")])
    func updateSavesMemo(memo: String, expected: String) throws {
        let record = try addSample()
        
        UsualRecordService.save(
            record, title: "ランチ", amountText: "800", type: .expense, memo: memo,
            category: category, paymentMethod: paymentMethod, in: context
        )
        
        #expect(record.memo == expected)
    }
}
