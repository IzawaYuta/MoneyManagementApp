
import SwiftUI

// MARK: - 画像と範囲の調整(長方形のまま大きさを変える)

/// cropRect は、画像に対する割合(0〜1)。原点は左上。
/// 四隅のハンドルをドラッグすると、反対側の角は動かずに、長方形のまま大きさが変わる
struct ReceiptCropEditor: View {
    let image: UIImage
    @Binding var cropRect: CGRect
    /// ハンドルをドラッグしている間は true(外側のスクロールを止めるために使う)
    @Binding var isDragging: Bool

    private let margin: CGFloat = 24       // ハンドルが端に隠れないための余白
    private let minSize: CGFloat = 0.1     // 範囲の最小サイズ(画像に対する割合)

    var body: some View {
        GeometryReader { geo in
            let rect = fittedRect(in: geo.size)
            let crop = screenRect(of: cropRect, in: rect)

            ZStack {
                Image(uiImage: image)
                    .resizable()
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)

                // 範囲の外を暗くする
                Path { path in
                    path.addRect(rect)
                    path.addRect(crop)
                }
                .fill(Color.black.opacity(0.45), style: FillStyle(eoFill: true))

                // 範囲の枠線
                Rectangle()
                    .stroke(Color.accentColor, lineWidth: 2)
                    .frame(width: crop.width, height: crop.height)
                    .position(x: crop.midX, y: crop.midY)

                // 四隅のハンドル(左上・右上・右下・左下)
                ForEach(0..<4, id: \.self) { i in
                    Circle()
                        .fill(Color.white)
                        .overlay(Circle().stroke(Color.accentColor, lineWidth: 3))
                        .frame(width: 26, height: 26)
                        .frame(width: 44, height: 44)   // 触れる範囲を広げる
                        .contentShape(Circle())
                        .position(handlePoint(i, of: crop))
                        .gesture(
                            DragGesture(minimumDistance: 0, coordinateSpace: .named("crop"))
                                .onChanged { value in
                                    isDragging = true
                                    guard rect.width > 0, rect.height > 0 else { return }
                                    let x = (value.location.x - rect.minX) / rect.width
                                    let y = (value.location.y - rect.minY) / rect.height
                                    moveHandle(i, to: CGPoint(x: x, y: y))
                                }
                                .onEnded { _ in
                                    isDragging = false
                                }
                        )
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .coordinateSpace(name: "crop")
        }
    }

    // MARK: 計算

    /// 画像を、余白を残して枠に収めたときの位置と大きさ
    private func fittedRect(in size: CGSize) -> CGRect {
        guard image.size.width > 0, image.size.height > 0 else { return .zero }
        let availableWidth = max(size.width - margin * 2, 1)
        let availableHeight = max(size.height - margin * 2, 1)
        let scale = min(availableWidth / image.size.width, availableHeight / image.size.height)
        let width = image.size.width * scale
        let height = image.size.height * scale
        return CGRect(
            x: (size.width - width) / 2,
            y: (size.height - height) / 2,
            width: width,
            height: height
        )
    }

    /// 割合の範囲を、画面上の位置に直す
    private func screenRect(of crop: CGRect, in image: CGRect) -> CGRect {
        CGRect(
            x: image.minX + crop.minX * image.width,
            y: image.minY + crop.minY * image.height,
            width: crop.width * image.width,
            height: crop.height * image.height
        )
    }

    private func handlePoint(_ i: Int, of crop: CGRect) -> CGPoint {
        switch i {
        case 0: return CGPoint(x: crop.minX, y: crop.minY)   // 左上
        case 1: return CGPoint(x: crop.maxX, y: crop.minY)   // 右上
        case 2: return CGPoint(x: crop.maxX, y: crop.maxY)   // 右下
        default: return CGPoint(x: crop.minX, y: crop.maxY)  // 左下
        }
    }

    /// 動かした角だけを移し、反対側の角は固定のままにする(長方形が保たれる)
    private func moveHandle(_ i: Int, to point: CGPoint) {
        let x = min(max(point.x, 0), 1)
        let y = min(max(point.y, 0), 1)
        var minX = cropRect.minX
        var minY = cropRect.minY
        var maxX = cropRect.maxX
        var maxY = cropRect.maxY

        switch i {
        case 0:
            minX = min(x, maxX - minSize); minY = min(y, maxY - minSize)
        case 1:
            maxX = max(x, minX + minSize); minY = min(y, maxY - minSize)
        case 2:
            maxX = max(x, minX + minSize); maxY = max(y, minY + minSize)
        default:
            minX = min(x, maxX - minSize); maxY = max(y, minY + minSize)
        }
        cropRect = CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }
}

// MARK: - 画像の切り出し

extension ReceiptCropEditor {
    /// 画像全体(切り出さない状態)
    static let fullRect = CGRect(x: 0, y: 0, width: 1, height: 1)
}

extension UIImage {
    /// 割合(0〜1・左上原点)の範囲を切り出す。向きがそろった画像(.up)が前提
    nonisolated func cropped(toNormalized rect: CGRect) -> UIImage? {
        guard let cg = cgImage else { return nil }
        let width = CGFloat(cg.width)
        let height = CGFloat(cg.height)
        let pixelRect = CGRect(
            x: rect.minX * width,
            y: rect.minY * height,
            width: rect.width * width,
            height: rect.height * height
        )
        .integral
        .intersection(CGRect(x: 0, y: 0, width: width, height: height))

        guard !pixelRect.isEmpty, let output = cg.cropping(to: pixelRect) else { return nil }
        return UIImage(cgImage: output, scale: 1, orientation: .up)
    }
}
