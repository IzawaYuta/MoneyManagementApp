
import Testing
import SwiftUI
@testable import MoneyManagementApp

// 範囲の枠(ReceiptCropEditor)の、四隅を動かす処理(moveHandle)のテスト。
// ハンドルの番号: 0 = 左上 / 1 = 右上 / 2 = 右下 / 3 = 左下
// 範囲(cropRect)は、画像に対する割合(0〜1)。最小サイズは 0.1。

@MainActor
struct ReceiptCropEditorTests {

    // MARK: - Helper

    /// 範囲の値を入れておく箱(Binding の読み書き先)
    private final class RectBox {
        var value: CGRect
        init(_ value: CGRect) { self.value = value }
    }

    private func makeEditor(rect: CGRect = ReceiptCropEditor.fullRect) -> (editor: ReceiptCropEditor, box: RectBox) {
        let box = RectBox(rect)
        let binding = Binding<CGRect>(get: { box.value }, set: { box.value = $0 })
        let editor = ReceiptCropEditor(
            image: UIImage(),
            cropRect: binding,
            isDragging: .constant(false)
        )
        return (editor, box)
    }

    private func isClose(_ a: CGFloat, _ b: CGFloat) -> Bool {
        abs(a - b) < 1e-9
    }

    /// 四辺の位置(左・上・右・下)が、期待どおりか
    private func edges(of rect: CGRect, minX: CGFloat, minY: CGFloat, maxX: CGFloat, maxY: CGFloat) -> Bool {
        isClose(rect.minX, minX) && isClose(rect.minY, minY)
            && isClose(rect.maxX, maxX) && isClose(rect.maxY, maxY)
    }

    // MARK: - 初期の範囲

    @Test("画像全体の範囲は、(0, 0, 1, 1)")
    func fullRectIsWholeImage() {
        #expect(ReceiptCropEditor.fullRect == CGRect(x: 0, y: 0, width: 1, height: 1))
    }

    // MARK: - 四隅を動かす

    @Test("左上を動かすと、右下の角は動かない")
    func moveTopLeft() {
        let (editor, box) = makeEditor()

        editor.moveHandle(0, to: CGPoint(x: 0.2, y: 0.3))

        #expect(edges(of: box.value, minX: 0.2, minY: 0.3, maxX: 1, maxY: 1))
    }

    @Test("右上を動かすと、左下の角は動かない")
    func moveTopRight() {
        let (editor, box) = makeEditor()

        editor.moveHandle(1, to: CGPoint(x: 0.7, y: 0.1))

        #expect(edges(of: box.value, minX: 0, minY: 0.1, maxX: 0.7, maxY: 1))
    }

    @Test("右下を動かすと、左上の角は動かない")
    func moveBottomRight() {
        let (editor, box) = makeEditor()

        editor.moveHandle(2, to: CGPoint(x: 0.6, y: 0.8))

        #expect(edges(of: box.value, minX: 0, minY: 0, maxX: 0.6, maxY: 0.8))
    }

    @Test("左下を動かすと、右上の角は動かない")
    func moveBottomLeft() {
        let (editor, box) = makeEditor()

        editor.moveHandle(3, to: CGPoint(x: 0.25, y: 0.75))

        #expect(edges(of: box.value, minX: 0.25, minY: 0, maxX: 1, maxY: 0.75))
    }

    @Test("続けて動かしても、前に動かした角は、そのまま残る")
    func movesAccumulate() {
        let (editor, box) = makeEditor()

        editor.moveHandle(0, to: CGPoint(x: 0.2, y: 0.2))
        editor.moveHandle(2, to: CGPoint(x: 0.8, y: 0.9))

        #expect(edges(of: box.value, minX: 0.2, minY: 0.2, maxX: 0.8, maxY: 0.9))
    }

    // MARK: - 画像の外へは出ない

    @Test("左上を、画像の外(マイナス)へ動かしても、0でとまる")
    func topLeftIsClampedToZero() {
        let (editor, box) = makeEditor(rect: CGRect(x: 0.3, y: 0.3, width: 0.5, height: 0.5))

        editor.moveHandle(0, to: CGPoint(x: -0.5, y: -0.5))

        #expect(isClose(box.value.minX, 0))
        #expect(isClose(box.value.minY, 0))
    }

    @Test("右下を、画像の外(1より大きい)へ動かしても、1でとまる")
    func bottomRightIsClampedToOne() {
        let (editor, box) = makeEditor(rect: CGRect(x: 0.2, y: 0.2, width: 0.5, height: 0.5))

        editor.moveHandle(2, to: CGPoint(x: 1.5, y: 1.5))

        #expect(isClose(box.value.maxX, 1))
        #expect(isClose(box.value.maxY, 1))
    }

    // MARK: - 最小サイズ

    @Test("左上を、右下の角に近づけすぎても、最小サイズ(0.1)でとまる")
    func topLeftStopsAtMinimumSize() {
        let (editor, box) = makeEditor()

        editor.moveHandle(0, to: CGPoint(x: 0.95, y: 0.95))

        #expect(isClose(box.value.width, 0.1))
        #expect(isClose(box.value.height, 0.1))
        #expect(isClose(box.value.maxX, 1))
        #expect(isClose(box.value.maxY, 1))
    }

    @Test("右下を、左上の角に近づけすぎても、最小サイズ(0.1)でとまる")
    func bottomRightStopsAtMinimumSize() {
        let (editor, box) = makeEditor()

        editor.moveHandle(2, to: CGPoint(x: 0.02, y: 0.02))

        #expect(isClose(box.value.width, 0.1))
        #expect(isClose(box.value.height, 0.1))
        #expect(isClose(box.value.minX, 0))
        #expect(isClose(box.value.minY, 0))
    }

    @Test("右上を、左下の角を越えて動かしても、最小サイズ(0.1)でとまる")
    func topRightStopsAtMinimumSize() {
        let (editor, box) = makeEditor()

        editor.moveHandle(1, to: CGPoint(x: -1, y: 2))

        #expect(isClose(box.value.width, 0.1))
        #expect(isClose(box.value.height, 0.1))
    }

    @Test("左下を、右上の角を越えて動かしても、最小サイズ(0.1)でとまる")
    func bottomLeftStopsAtMinimumSize() {
        let (editor, box) = makeEditor()

        editor.moveHandle(3, to: CGPoint(x: 2, y: -1))

        #expect(isClose(box.value.width, 0.1))
        #expect(isClose(box.value.height, 0.1))
    }
}
