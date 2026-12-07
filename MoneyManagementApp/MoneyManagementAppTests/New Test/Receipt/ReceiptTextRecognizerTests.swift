
import Testing
import Foundation
@testable import MoneyManagementApp

// 文字を行にまとめる処理(groupIntoRows)のテスト。
// Vision の文字認識そのもの(recognize)は、実機・シミュレーターで結果が変わりうるので、ここでは扱わない。

@MainActor
struct ReceiptTextRecognizerTests {

    private typealias Piece = ReceiptTextRecognizer.Piece

    @Test("同じ高さの文字は、左から右へつないで1行になる")
    func sameHeightBecomesOneRow() {
        let pieces: [Piece] = [
            (text: "¥1,280", minX: 0.7, midY: 0.50, height: 0.03),
            (text: "合計", minX: 0.2, midY: 0.50, height: 0.03)
        ]

        #expect(ReceiptTextRecognizer.groupIntoRows(pieces) == ["合計  ¥1,280"])
    }

    @Test("高さが少しずれていても、同じ行にまとめる")
    func slightlyShiftedIsSameRow() {
        let pieces: [Piece] = [
            (text: "合計", minX: 0.2, midY: 0.510, height: 0.03),
            (text: "¥1,280", minX: 0.7, midY: 0.500, height: 0.03)
        ]

        #expect(ReceiptTextRecognizer.groupIntoRows(pieces) == ["合計  ¥1,280"])
    }

    @Test("高さが離れていれば、別の行になる")
    func farApartIsDifferentRows() {
        let pieces: [Piece] = [
            (text: "A", minX: 0.1, midY: 0.50, height: 0.03),
            (text: "B", minX: 0.1, midY: 0.40, height: 0.03)
        ]

        #expect(ReceiptTextRecognizer.groupIntoRows(pieces) == ["A", "B"])
    }

    @Test("行は、画像の上から下の順に並ぶ(midY が大きいほうが上)")
    func rowsAreSortedTopToBottom() {
        let pieces: [Piece] = [
            (text: "下", minX: 0.1, midY: 0.30, height: 0.03),
            (text: "上", minX: 0.1, midY: 0.70, height: 0.03)
        ]

        #expect(ReceiptTextRecognizer.groupIntoRows(pieces) == ["上", "下"])
    }

    @Test("店名・合計・キャンペーンの3行が、順番どおりにまとまる")
    func threeRows() {
        let pieces: [Piece] = [
            (text: "キャンペーン", minX: 0.3, midY: 0.20, height: 0.03),
            (text: "¥1,280", minX: 0.7, midY: 0.50, height: 0.03),
            (text: "店名", minX: 0.4, midY: 0.90, height: 0.04),
            (text: "合計", minX: 0.2, midY: 0.50, height: 0.03)
        ]

        #expect(ReceiptTextRecognizer.groupIntoRows(pieces) == ["店名", "合計  ¥1,280", "キャンペーン"])
    }

    @Test("文字の大きさが違っても、中心が近ければ同じ行にまとめる")
    func differentHeightsButCloseCenters() {
        let pieces: [Piece] = [
            (text: "大", minX: 0.1, midY: 0.500, height: 0.05),
            (text: "小", minX: 0.6, midY: 0.495, height: 0.02)
        ]

        #expect(ReceiptTextRecognizer.groupIntoRows(pieces) == ["大  小"])
    }

    @Test("文字が1つなら、その1行だけ")
    func singlePiece() {
        let pieces: [Piece] = [(text: "ローソン", minX: 0.3, midY: 0.9, height: 0.04)]

        #expect(ReceiptTextRecognizer.groupIntoRows(pieces) == ["ローソン"])
    }

    @Test("文字がなければ、行もない")
    func noPieces() {
        #expect(ReceiptTextRecognizer.groupIntoRows([]) == [])
    }
}
