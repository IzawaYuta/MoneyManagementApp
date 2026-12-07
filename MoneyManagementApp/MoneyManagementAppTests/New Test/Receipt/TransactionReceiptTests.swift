
import Testing
import UIKit
@testable import MoneyManagementApp

// Transaction のレシート画像(setReceiptImage / receiptImage / receiptThumbnail)のテスト

@MainActor
struct TransactionReceiptTests {

    @Test("新しい記録には、レシート画像がない")
    func newTransactionHasNoReceipt() {
        let t = SchemaV2.Transaction()

        #expect(t.receiptImageData == nil)
        #expect(t.receiptThumbnailData == nil)
        #expect(t.receiptImage == nil)
        #expect(t.receiptThumbnail == nil)
    }

    @Test("画像を設定すると、大きい画像・小さい画像の両方が入る")
    func setStoresBothImages() {
        let t = SchemaV2.Transaction()

        t.setReceiptImage(TestImages.striped(width: 400, height: 600))

        #expect(t.receiptImageData != nil)
        #expect(t.receiptThumbnailData != nil)
        #expect(t.receiptImage != nil)
        #expect(t.receiptThumbnail != nil)
    }

    @Test("小さい画像は、大きい画像より小さい")
    func thumbnailIsSmallerThanFullImage() throws {
        let t = SchemaV2.Transaction()

        t.setReceiptImage(TestImages.striped(width: 3000, height: 1500))

        let full = try #require(t.receiptImage)
        let thumbnail = try #require(t.receiptThumbnail)
        #expect(max(full.size.width, full.size.height) > max(thumbnail.size.width, thumbnail.size.height))
        #expect(max(thumbnail.size.width, thumbnail.size.height) <= 161)
    }

    @Test("nil を設定すると、画像が消える")
    func setNilRemovesImages() {
        let t = SchemaV2.Transaction()
        t.setReceiptImage(TestImages.striped(width: 100, height: 50))

        t.setReceiptImage(nil)

        #expect(t.receiptImageData == nil)
        #expect(t.receiptThumbnailData == nil)
        #expect(t.receiptImage == nil)
        #expect(t.receiptThumbnail == nil)
    }

    @Test("別の画像を設定すると、入れ替わる")
    func setReplacesImage() throws {
        let t = SchemaV2.Transaction()
        t.setReceiptImage(TestImages.striped(width: 100, height: 50))

        t.setReceiptImage(TestImages.striped(width: 200, height: 100))

        let image = try #require(t.receiptImage)
        #expect(image.size == CGSize(width: 200, height: 100))
    }

    @Test("データにできない画像を設定しても、今の画像はそのまま残る")
    func setUnencodableImageKeepsCurrent() throws {
        let t = SchemaV2.Transaction()
        t.setReceiptImage(TestImages.striped(width: 100, height: 50))

        t.setReceiptImage(UIImage())

        let image = try #require(t.receiptImage)
        #expect(image.size == CGSize(width: 100, height: 50))
    }

    @Test("レシート画像を設定しても、ほかの項目は変わらない")
    func setDoesNotChangeOtherFields() {
        let t = SchemaV2.Transaction(amount: 1280, type: .expense, memo: "ランチ")

        t.setReceiptImage(TestImages.striped(width: 100, height: 50))

        #expect(t.amount == 1280)
        #expect(t.type == .expense)
        #expect(t.memo == "ランチ")
    }
}
