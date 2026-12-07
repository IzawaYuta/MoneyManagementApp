
import Testing
import Foundation
import UIKit
@testable import MoneyManagementApp

// 確認画面(ReceiptConfirmView)の、croppedImage のテスト。
// 範囲(cropRect)は @State で、外から変えられないので、ここで確かめるのは
// 「範囲を調整していないときは、撮ったままの画像を返す」こと。
// 範囲で切り出す部分は、ReceiptImageTests の cropped(toNormalized:) のテストで確かめている。
// (画面の外で @State を読むと、コンソールに警告が出ることがあるが、テストの結果には影響しない)

@MainActor
struct ReceiptConfirmViewTests {

    private func makeView(image: UIImage) -> ReceiptConfirmView {
        ReceiptConfirmView(
            image: image,
            result: ReceiptResult(date: nil, amount: nil, storeName: nil, rawText: ""),
            initialType: .expense,
            fallbackDate: Date(),
            fallbackAmount: "",
            fallbackMemo: "",
            onConfirm: { _ in }
        )
    }

    @Test("範囲を調整していないときは、撮ったままの画像(同じ大きさ)を返す")
    func croppedImageWithoutAdjustmentKeepsSize() {
        let image = TestImages.striped(width: 300, height: 450)

        let result = makeView(image: image).croppedImage()

        #expect(result.size == CGSize(width: 300, height: 450))
    }

    @Test("範囲を調整していないときは、切り出さずに、画像そのものを返す")
    func croppedImageWithoutAdjustmentReturnsSameImage() {
        let image = TestImages.striped(width: 300, height: 450)

        let result = makeView(image: image).croppedImage()

        #expect(result === image)
    }
}
