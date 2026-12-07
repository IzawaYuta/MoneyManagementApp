
import Testing
import UIKit
@testable import MoneyManagementApp

// 画像の加工(小さくする・切り出す)と、保存用のデータにする処理のテスト

@MainActor
struct ReceiptImageTests {

    // MARK: - 小さくする(resized)

    @Test("長辺が上限以下なら、そのままの大きさ")
    func resizedKeepsSmallImage() {
        let image = TestImages.striped(width: 100, height: 50)

        #expect(image.resized(maxDimension: 200).size == CGSize(width: 100, height: 50))
    }

    @Test("長辺がちょうど上限なら、そのままの大きさ")
    func resizedKeepsImageAtLimit() {
        let image = TestImages.striped(width: 100, height: 50)

        #expect(image.resized(maxDimension: 100).size == CGSize(width: 100, height: 50))
    }

    @Test("横長の画像は、縦横比を保って小さくなる")
    func resizedLandscape() {
        let image = TestImages.striped(width: 400, height: 200)

        #expect(image.resized(maxDimension: 100).size == CGSize(width: 100, height: 50))
    }

    @Test("縦長の画像は、縦横比を保って小さくなる")
    func resizedPortrait() {
        let image = TestImages.striped(width: 200, height: 400)

        #expect(image.resized(maxDimension: 100).size == CGSize(width: 50, height: 100))
    }

    @Test("中身のない画像(大きさ0)は、そのまま返す")
    func resizedEmptyImage() {
        #expect(UIImage().resized(maxDimension: 100).size == .zero)
    }

    // MARK: - 割合で切り出す(cropped(toNormalized:))

    @Test("全体の範囲なら、同じ大きさで返る")
    func cropFullRect() throws {
        let image = TestImages.striped(width: 200, height: 100)

        let cropped = try #require(image.cropped(toNormalized: CGRect(x: 0, y: 0, width: 1, height: 1)))

        #expect(cropped.size == CGSize(width: 200, height: 100))
    }

    @Test("左上の4分の1を切り出せる")
    func cropTopLeftQuarter() throws {
        let image = TestImages.striped(width: 200, height: 100)

        let cropped = try #require(image.cropped(toNormalized: CGRect(x: 0, y: 0, width: 0.5, height: 0.5)))

        #expect(cropped.size == CGSize(width: 100, height: 50))
    }

    @Test("右下の4分の1を切り出せる")
    func cropBottomRightQuarter() throws {
        let image = TestImages.striped(width: 200, height: 100)

        let cropped = try #require(image.cropped(toNormalized: CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5)))

        #expect(cropped.size == CGSize(width: 100, height: 50))
    }

    @Test("範囲が画像の外にはみ出したときは、画像の中だけを切り出す")
    func cropOutsideImageIsClipped() throws {
        let image = TestImages.striped(width: 200, height: 100)

        let cropped = try #require(image.cropped(toNormalized: CGRect(x: 0.5, y: 0, width: 1, height: 1)))

        #expect(cropped.size == CGSize(width: 100, height: 100))
    }

    @Test("大きさが0の範囲は、nil")
    func cropEmptyRectIsNil() {
        let image = TestImages.striped(width: 200, height: 100)

        #expect(image.cropped(toNormalized: CGRect(x: 0.5, y: 0.5, width: 0, height: 0)) == nil)
    }

    @Test("上の半分を切り出すと、上の色(赤)になる(上下が逆になっていない)")
    func cropTopHalfIsRed() throws {
        let image = TestImages.topRedBottomBlue(width: 200, height: 100)

        let cropped = try #require(image.cropped(toNormalized: CGRect(x: 0, y: 0, width: 1, height: 0.5)))
        let color = try #require(TestImages.averageColor(of: cropped))

        #expect(color.red > 200)
        #expect(color.blue < 60)
    }

    @Test("下の半分を切り出すと、下の色(青)になる")
    func cropBottomHalfIsBlue() throws {
        let image = TestImages.topRedBottomBlue(width: 200, height: 100)

        let cropped = try #require(image.cropped(toNormalized: CGRect(x: 0, y: 0.5, width: 1, height: 0.5)))
        let color = try #require(TestImages.averageColor(of: cropped))

        #expect(color.blue > 200)
        #expect(color.red < 60)
    }

    // MARK: - 保存用のデータにする(ReceiptImageStore.encode)

    @Test("保存用のデータが、大きい画像・小さい画像の両方できる")
    func encodeReturnsBothData() throws {
        let image = TestImages.striped(width: 400, height: 600)

        let encoded = try #require(ReceiptImageStore.encode(image))

        #expect(!encoded.full.isEmpty)
        #expect(!encoded.thumbnail.isEmpty)
    }

    @Test("できたデータは、画像として読み込める")
    func encodedDataCanBeDecoded() throws {
        let image = TestImages.striped(width: 400, height: 600)

        let encoded = try #require(ReceiptImageStore.encode(image))

        #expect(UIImage(data: encoded.full) != nil)
        #expect(UIImage(data: encoded.thumbnail) != nil)
    }

    @Test("大きい画像は、長辺が2000pxにおさまる")
    func encodedFullImageIsLimitedTo2000() throws {
        let image = TestImages.striped(width: 3000, height: 1500)

        let encoded = try #require(ReceiptImageStore.encode(image))
        let decoded = try #require(UIImage(data: encoded.full))

        let longSide = max(decoded.size.width, decoded.size.height)
        #expect(longSide >= 1999 && longSide <= 2001)
    }

    @Test("小さい画像は、長辺が160pxにおさまる")
    func encodedThumbnailIsLimitedTo160() throws {
        let image = TestImages.striped(width: 3000, height: 1500)

        let encoded = try #require(ReceiptImageStore.encode(image))
        let decoded = try #require(UIImage(data: encoded.thumbnail))

        let longSide = max(decoded.size.width, decoded.size.height)
        #expect(longSide >= 159 && longSide <= 161)
    }

    @Test("小さい画像は、大きい画像よりデータが小さい")
    func thumbnailDataIsSmallerThanFull() throws {
        let image = TestImages.striped(width: 3000, height: 1500)

        let encoded = try #require(ReceiptImageStore.encode(image))

        #expect(encoded.thumbnail.count < encoded.full.count)
    }

    @Test("もともと小さい画像は、大きくしない")
    func encodeDoesNotEnlarge() throws {
        let image = TestImages.striped(width: 100, height: 50)

        let encoded = try #require(ReceiptImageStore.encode(image))
        let full = try #require(UIImage(data: encoded.full))
        let thumbnail = try #require(UIImage(data: encoded.thumbnail))

        #expect(full.size == CGSize(width: 100, height: 50))
        #expect(thumbnail.size == CGSize(width: 100, height: 50))
    }

    @Test("中身のない画像は、データにできず nil")
    func encodeEmptyImageIsNil() {
        #expect(ReceiptImageStore.encode(UIImage()) == nil)
    }
}
