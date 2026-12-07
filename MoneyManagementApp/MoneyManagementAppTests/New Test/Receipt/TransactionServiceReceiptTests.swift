
import Testing
import Foundation
import SwiftData
import UIKit
@testable import MoneyManagementApp

// TransactionService の、レシート画像まわり(save / update / delete)のテスト

@MainActor
struct TransactionServiceReceiptTests {

    // MARK: - Helper

    private func makeContext() throws -> ModelContext {
        let schema = Schema(versionedSchema: SchemaV2.self)
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: config)
        return ModelContext(container)
    }

    private func fetchAll(_ context: ModelContext) throws -> [SchemaV2.Transaction] {
        try context.fetch(FetchDescriptor<SchemaV2.Transaction>())
    }

    /// 画像を指定して、支出1000円を保存する(画像を省略すると、画像なし)
    @discardableResult
    private func save(in context: ModelContext, receiptImage: UIImage? = nil) throws -> SchemaV2.Transaction {
        try TransactionService.save(
            date: Date(),
            amountText: "1000",
            type: .expense,
            memo: "",
            category: nil,
            paymentMethod: nil,
            receiptImage: receiptImage,
            in: context
        )
    }

    /// 画像だけを指定して、上書きする(ほかの項目は、同じ内容のまま)
    @discardableResult
    private func update(
        _ transaction: SchemaV2.Transaction,
        amountText: String = "1000",
        newReceiptImage: UIImage? = nil
    ) -> Bool {
        TransactionService.update(
            transaction,
            type: .expense,
            date: Date(),
            amountText: amountText,
            memo: "",
            category: nil,
            paymentMethod: nil,
            newReceiptImage: newReceiptImage
        )
    }

    // MARK: - save

    @Test("画像をつけて保存すると、記録にレシート画像が入る")
    func saveWithReceiptImage() throws {
        let context = try makeContext()

        let t = try save(in: context, receiptImage: TestImages.striped(width: 400, height: 600))

        #expect(t.receiptImage != nil)
        #expect(t.receiptThumbnail != nil)
    }

    @Test("画像をつけずに保存すると、レシート画像はない")
    func saveWithoutReceiptImage() throws {
        let context = try makeContext()

        let t = try save(in: context)

        #expect(t.receiptImage == nil)
        #expect(t.receiptThumbnail == nil)
    }

    @Test("画像つきで保存した記録は、保存して取り出し直しても、画像が残っている")
    func receiptImageSurvivesSave() throws {
        let context = try makeContext()
        try save(in: context, receiptImage: TestImages.striped(width: 400, height: 600))
        try context.save()

        let otherContext = ModelContext(context.container)
        let fetched = try #require(try fetchAll(otherContext).first)

        #expect(fetched.receiptImage != nil)
        #expect(fetched.receiptThumbnail != nil)
    }

    @Test("画像のあり・なしが、記録ごとに別々に保存される")
    func receiptImageIsPerTransaction() throws {
        let context = try makeContext()

        let withImage = try save(in: context, receiptImage: TestImages.striped(width: 100, height: 50))
        let withoutImage = try save(in: context)

        #expect(withImage.receiptImage != nil)
        #expect(withoutImage.receiptImage == nil)
    }

    // MARK: - update

    @Test("画像を指定せずに上書きすると、今の画像のまま")
    func updateWithoutImageKeepsCurrent() throws {
        let context = try makeContext()
        let t = try save(in: context, receiptImage: TestImages.striped(width: 100, height: 50))

        update(t, newReceiptImage: nil)

        let image = try #require(t.receiptImage)
        #expect(image.size == CGSize(width: 100, height: 50))
    }

    @Test("新しい画像を指定して上書きすると、画像が入れ替わる")
    func updateWithImageReplaces() throws {
        let context = try makeContext()
        let t = try save(in: context, receiptImage: TestImages.striped(width: 100, height: 50))

        update(t, newReceiptImage: TestImages.striped(width: 200, height: 100))

        let image = try #require(t.receiptImage)
        #expect(image.size == CGSize(width: 200, height: 100))
    }

    @Test("画像がなかった記録に、上書きで画像をつけられる")
    func updateAddsImageToTransactionWithoutOne() throws {
        let context = try makeContext()
        let t = try save(in: context)

        update(t, newReceiptImage: TestImages.striped(width: 100, height: 50))

        #expect(t.receiptImage != nil)
        #expect(t.receiptThumbnail != nil)
    }

    @Test("画像と一緒に上書きしても、金額など、ほかの項目も更新される")
    func updateWithImageAlsoUpdatesOtherFields() throws {
        let context = try makeContext()
        let t = try save(in: context)

        update(t, amountText: "2500", newReceiptImage: TestImages.striped(width: 100, height: 50))

        #expect(t.amount == 2500)
        #expect(t.receiptImage != nil)
    }

    // MARK: - delete

    @Test("画像のある記録を削除すると、記録がなくなる(画像も、記録と一緒に消える)")
    func deleteRemovesTransactionWithImage() throws {
        let context = try makeContext()
        let t = try save(in: context, receiptImage: TestImages.striped(width: 100, height: 50))

        TransactionService.delete(t, in: context)

        #expect(try fetchAll(context).isEmpty)
    }
}
