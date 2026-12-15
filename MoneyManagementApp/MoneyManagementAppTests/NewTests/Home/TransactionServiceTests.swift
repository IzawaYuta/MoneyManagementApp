
import Foundation
import SwiftData
import Testing
import UIKit
@testable import MoneyManagementApp

@MainActor
struct TransactionServiceTests {
    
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
    
    private func fetchTransactions() throws -> [SchemaV2.Transaction] {
        try context.fetch(FetchDescriptor<SchemaV2.Transaction>())
    }
    
    @discardableResult
    private func save(
        date: Date = Date(),
        amountText: String = "1000",
        type: TransactionType = .expense,
        memo: String = "",
        image: UIImage? = nil
    ) throws -> SchemaV2.Transaction {
        try TransactionService.save(
            date: date,
            amountText: amountText,
            type: type,
            memo: memo,
            category: category,
            paymentMethod: paymentMethod,
            receiptImage: image,
            in: context
        )
    }
    
    // MARK: - タイプ・金額・日付
    
    @Test("選択した収支のタイプで保存される")
    func savesType() throws {
        for type in TransactionType.allCases {
            let transaction = try save(type: type)
            #expect(transaction.type == type)
        }
        #expect(try fetchTransactions().count == TransactionType.allCases.count)
    }
    
    @Test("入力した金額が保存される")
    func savesAmount() throws {
        try save(amountText: "1280")
        
        #expect(try fetchTransactions().first?.amount == 1280)
    }
    
    @Test("¥0でも保存される", arguments: ["0", ""])
    func savesZeroAmount(amountText: String) throws {
        try save(amountText: amountText)
        
        let transactions = try fetchTransactions()
        #expect(transactions.count == 1)
        #expect(transactions.first?.amount == 0)
    }
    
    @Test("選択した日付で保存される")
    func savesDate() throws {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        
        try save(date: date)
        
        #expect(try fetchTransactions().first?.date == date)
    }
    
    // MARK: - カテゴリー・支払方法
    
    @Test("選択したカテゴリー・支払方法が保存される")
    func savesCategoryAndPaymentMethod() throws {
        try save()
        
        let transaction = try #require(try fetchTransactions().first)
        #expect(transaction.categoryID == category.id)
        #expect(transaction.categoryName == "食費")
        #expect(transaction.paymentMethodID == paymentMethod.id)
        #expect(transaction.paymentMethodName == "現金")
    }
    
    @Test("カテゴリーが未選択だと保存されない")
    func rejectsNilCategory() throws {
        _ = try? TransactionService.save(
            date: Date(), amountText: "1000", type: .expense, memo: "",
            category: nil, paymentMethod: paymentMethod, in: context
        )
        
        #expect(try fetchTransactions().isEmpty)
    }
    
    @Test("支払方法が未選択だと保存されない")
    func rejectsNilPaymentMethod() throws {
        _ = try? TransactionService.save(
            date: Date(), amountText: "1000", type: .expense, memo: "",
            category: category, paymentMethod: nil, in: context
        )
        
        #expect(try fetchTransactions().isEmpty)
    }
    
    // MARK: - メモ
    
    @Test("入力したメモが保存される")
    func savesMemo() throws {
        try save(memo: "社食")
        
        #expect(try fetchTransactions().first?.memo == "社食")
    }
    
    @Test("メモが未入力・空白のみならnilで保存される", arguments: ["", " ", "　", " 　\t\n"])
    func savesBlankMemoAsNil(memo: String) throws {
        try save(memo: memo)
        
        let transactions = try fetchTransactions()
        #expect(transactions.count == 1)
        #expect(transactions.first?.memo == nil)
    }
    
    // MARK: - 画像
    
    @Test("画像が保存される")
    func savesImage() throws {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 20, height: 20)).image { context in
            UIColor.gray.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 20, height: 20))
        }
        
        try save(image: image)
        
        let transaction = try #require(try fetchTransactions().first)
        #expect(transaction.receiptImageData != nil)
        #expect(transaction.receiptThumbnailData != nil)
    }
    
    @Test("画像がなくても保存される")
    func savesWithoutImage() throws {
        try save()
        
        let transactions = try fetchTransactions()
        #expect(transactions.count == 1)
        #expect(transactions.first?.receiptImageData == nil)
    }
}
