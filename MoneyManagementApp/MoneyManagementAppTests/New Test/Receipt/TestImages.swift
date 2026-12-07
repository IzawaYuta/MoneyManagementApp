
import UIKit

// MARK: - テスト用の画像を作る部品(レシート関連のテストで共通して使う)

enum TestImages {

    /// 縞模様の画像(白地に黒い横線)。ピクセル数 = 大きさ(scale 1)
    static func striped(width: Int, height: Int) -> UIImage {
        let size = CGSize(width: width, height: height)
        return UIGraphicsImageRenderer(size: size, format: format()).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            UIColor.black.setFill()
            var y = 0
            while y < height {
                context.fill(CGRect(x: 0, y: y, width: width, height: 4))
                y += 12
            }
        }
    }

    /// 上半分が赤、下半分が青の画像(切り出す位置が合っているかを、色で確かめるため)
    static func topRedBottomBlue(width: Int, height: Int) -> UIImage {
        let size = CGSize(width: width, height: height)
        let half = CGFloat(height) / 2
        return UIGraphicsImageRenderer(size: size, format: format()).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: CGFloat(width), height: half))
            UIColor.blue.setFill()
            context.fill(CGRect(x: 0, y: half, width: CGFloat(width), height: half))
        }
    }

    /// 画像全体の平均の色(0〜255)。単色の画像なら、その色になる
    static func averageColor(of image: UIImage) -> (red: Int, green: Int, blue: Int)? {
        guard let cgImage = image.cgImage else { return nil }
        var pixel: [UInt8] = [0, 0, 0, 0]
        var drawn = false

        pixel.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: 1,
                height: 1,
                bitsPerComponent: 8,
                bytesPerRow: 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            drawn = true
        }

        guard drawn else { return nil }
        return (Int(pixel[0]), Int(pixel[1]), Int(pixel[2]))
    }

    /// 1ピクセル = 1pt にするための設定
    private static func format() -> UIGraphicsImageRendererFormat {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return format
    }
}
