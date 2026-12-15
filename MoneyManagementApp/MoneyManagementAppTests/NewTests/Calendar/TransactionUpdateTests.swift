
import Foundation
import SwiftData
import Testing
import UIKit
@testable import MoneyManagementApp

@MainActor
struct TransactionUpdateTests {
    
    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }
    private let category: SchemaV1.Category
    private let newCategory: SchemaV1.Category
    private let paymentMethod: SchemaV1.PaymentMethod
    private let newPaymentMethod: SchemaV1.PaymentMethod
    
    init() throws {
        let schema = Schema(versionedSchema: SchemaV2.self)
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,
            cloudKitDatabase: .none
        )
        container = try ModelContainer(for: schema, configurations: [configuration])
        
        category = SchemaV1.Category(name: "食費", imageName: "fork.knife", colorHex: "#FF6B6B")
        newCategory = SchemaV1.Category(name: "交通費", imageName: "car", colorHex: "#FFD43B")
        paymentMethod = SchemaV1.PaymentMethod(name: "現金", type: .cash)
        newPaymentMethod = SchemaV1.PaymentMethod(name: "PayPay", type: .qrCode)
        container.mainContext.insert(category)
        container.mainContext.insert(newCategory)
        container.mainContext.insert(paymentMethod)
        container.mainContext.insert(newPaymentMethod)
    }
    
    private func addSample() throws -> SchemaV2.Transaction {
        try TransactionService.save(
            date: Date(), amountText: "800", type: .expense, memo: "社食",
            category: category, paymentMethod: paymentMethod, in: context
        )
    }
    
    private func makeImage(_ color: UIColor) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 20, height: 20)).image { context in
            color.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 20, height: 20))
        }
    }
    
    // MARK: - 画像
    
    @Test("画像がnilでも上書きされる")
    func updatesWithoutImage() throws {
        let transaction = try addSample()
        
        let saved = TransactionService.update(
            transaction, type: .expense, date: Date(), amountText: "¥900", memo: "",
            category: category, paymentMethod: paymentMethod, newReceiptImage: nil
        )
        
        #expect(saved)
        #expect(transaction.amount == 900)
        #expect(transaction.receiptImageData == nil)
    }
    
    @Test("撮影した画像で上書きされる")
    func updatesImage() throws {
        let transaction = try addSample()
        transaction.setReceiptImage(makeImage(.gray))
        let oldData = try #require(transaction.receiptImageData)
        
        TransactionService.update(
            transaction, type: .expense, date: Date(), amountText: "¥800", memo: "",
            category: category, paymentMethod: paymentMethod, newReceiptImage: makeImage(.red)
        )
        
        #expect(transaction.receiptImageData != nil)
        #expect(transaction.receiptImageData != oldData)
        #expect(transaction.receiptThumbnailData != nil)
    }
    
    // MARK: - タイプ・日付・金額
    
    @Test("選択した収支のタイプで上書きされる")
    func updatesType() throws {
        let transaction = try addSample()
        
        for type in TransactionType.allCases {
            TransactionService.update(
                transaction, type: type, date: Date(), amountText: "¥800", memo: "",
                category: category, paymentMethod: paymentMethod
            )
            #expect(transaction.type == type)
        }
    }
    
    @Test("選択した日付で上書きされる")
    func updatesDate() throws {
        let transaction = try addSample()
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        
        TransactionService.update(
            transaction, type: .expense, date: date, amountText: "¥800", memo: "",
            category: category, paymentMethod: paymentMethod
        )
        
        #expect(transaction.date == date)
    }
    
    @Test("入力した金額と¥0が上書きされる", arguments: [("¥1,280", 1280), ("¥0", 0), ("", 0)])
    func updatesAmount(amountText: String, expected: Int) throws {
        let transaction = try addSample()
        
        TransactionService.update(
            transaction, type: .expense, date: Date(), amountText: amountText, memo: "",
            category: category, paymentMethod: paymentMethod
        )
        
        #expect(transaction.amount == expected)
    }
    
    // MARK: - カテゴリー・支払方法
    
    @Test("選択したカテゴリー・支払方法で上書きされる")
    func updatesCategoryAndPaymentMethod() throws {
        let transaction = try addSample()
        
        TransactionService.update(
            transaction, type: .expense, date: Date(), amountText: "¥800", memo: "",
            category: newCategory, paymentMethod: newPaymentMethod
        )
        
        #expect(transaction.categoryID == newCategory.id)
        #expect(transaction.categoryName == "交通費")
        #expect(transaction.paymentMethodID == newPaymentMethod.id)
        #expect(transaction.paymentMethodName == "PayPay")
    }
    
    @Test("カテゴリーが未選択だと上書きされない")
    func rejectsNilCategory() throws {
        let transaction = try addSample()
        
        let saved = TransactionService.update(
            transaction, type: .expense, date: Date(), amountText: "¥999", memo: "",
            category: nil, paymentMethod: paymentMethod
        )
        
        #expect(!saved)
        #expect(transaction.amount == 800)
        #expect(transaction.categoryID == category.id)
    }
    
    @Test("支払方法が未選択だと上書きされない")
    func rejectsNilPaymentMethod() throws {
        let transaction = try addSample()
        
        let saved = TransactionService.update(
            transaction, type: .expense, date: Date(), amountText: "¥999", memo: "",
            category: category, paymentMethod: nil
        )
        
        #expect(!saved)
        #expect(transaction.amount == 800)
        #expect(transaction.paymentMethodID == paymentMethod.id)
    }
    
    // MARK: - メモ
    
    @Test("入力したメモで上書きされる")
    func updatesMemo() throws {
        let transaction = try addSample()
        
        TransactionService.update(
            transaction, type: .expense, date: Date(), amountText: "¥800", memo: "会食",
            category: category, paymentMethod: paymentMethod
        )
        
        #expect(transaction.memo == "会食")
    }
    
    @Test("メモが未入力・空白のみならnilで上書きされる", arguments: ["", " ", "　", " 　\t\n"])
    func updatesBlankMemoAsNil(memo: String) throws {
        let transaction = try addSample()
        
        TransactionService.update(
            transaction, type: .expense, date: Date(), amountText: "¥800", memo: memo,
            category: category, paymentMethod: paymentMethod
        )
        
        #expect(transaction.memo == nil)
    }
    
    // MARK: - 削除
    
    @Test("削除した記録だけが消える")
    func deletesTransaction() throws {
        let target = try addSample()
        let other = try addSample()
        let otherID = other.id
        
        TransactionService.delete(target, in: context)
        
        let ids = try context.fetch(FetchDescriptor<SchemaV2.Transaction>()).map(\.id)
        #expect(ids == [otherID])
    }
}
