
import UIKit

// MARK: - レシート画像を、保存用のデータにする
// 画像そのものは SwiftData の Transaction に保存する(receiptImageData / receiptThumbnailData)。
// ここでは、保存用の JPEG データを作るだけ。
//   ・大きい画像: 長辺 2000px まで(拡大して見る用)
//   ・小さい画像: 長辺 160px まで(一覧に出す用)

enum ReceiptImageStore {
    
    /// 保存用のデータを作る(失敗したら nil)
    static func encode(_ image: UIImage) -> (full: Data, thumbnail: Data)? {
        guard let full = image.resized(maxDimension: 2000).jpegData(compressionQuality: 0.8),
              let thumbnail = image.resized(maxDimension: 160).jpegData(compressionQuality: 0.7) else {
            return nil
        }
        return (full, thumbnail)
    }
}

// MARK: - 画像を小さくする

extension UIImage {
    /// 長辺が maxDimension を超えるときだけ、縦横比を保って小さくする
    func resized(maxDimension: CGFloat) -> UIImage {
        let longSide = max(size.width, size.height)
        guard longSide > maxDimension, longSide > 0 else { return self }
        
        let ratio = maxDimension / longSide
        let newSize = CGSize(width: size.width * ratio, height: size.height * ratio)
        
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: newSize, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}

#if DEBUG
extension ReceiptImageStore {
    /// Preview 用の仮のレシート画像(Assets に ReceiptMock があればそれ。なければ簡単な絵)
    static func previewImage() -> UIImage {
        if let image = UIImage(named: "ReceiptMock") { return image }
        
        let size = CGSize(width: 400, height: 600)
        return UIGraphicsImageRenderer(size: size).image { context in
            UIColor.systemGray5.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            UIColor.darkGray.setFill()
            for i in 0..<6 {
                context.fill(CGRect(x: 60, y: 80 + i * 70, width: 280, height: 6))
            }
        }
    }
}
#endif
