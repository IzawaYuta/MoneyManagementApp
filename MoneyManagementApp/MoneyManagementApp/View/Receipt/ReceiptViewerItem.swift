
import SwiftUI

// MARK: - レシートの画像だけを見る画面
// 編集はできない。できるのは、2本指で拡大・縮小することと、拡大したあとに指で動かして見ることだけ。

/// sheet(item:) に渡すためのデータ
struct ReceiptViewerItem: Identifiable {
    let id = UUID()
    let image: UIImage
}

struct ReceiptViewerView: View {
    let image: UIImage

    var body: some View {
        ZoomableImageView(image: image)
            .background(Color.white)
            .ignoresSafeArea()
            .presentationDragIndicator(.visible)   // 下にスワイプで閉じられることを示す
            .accessibilityLabel("レシートの画像")
    }
}

// MARK: - 2本指で拡大できる画像(UIScrollView)

struct ZoomableImageView: UIViewRepresentable {
    let image: UIImage

    func makeUIView(context: Context) -> FittingScrollView {
        let scrollView = FittingScrollView()
        scrollView.delegate = context.coordinator
        scrollView.minimumZoomScale = 1      // 元の大きさより小さくはしない
        scrollView.maximumZoomScale = 5      // 最大5倍まで
        scrollView.bouncesZoom = true
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.backgroundColor = .clear

        let imageView = UIImageView(image: image)
        imageView.contentMode = .scaleAspectFit
        scrollView.addSubview(imageView)
        scrollView.imageView = imageView
        return scrollView
    }

    func updateUIView(_ uiView: FittingScrollView, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, UIScrollViewDelegate {
        func viewForZooming(in scrollView: UIScrollView) -> UIView? {
            (scrollView as? FittingScrollView)?.imageView
        }
    }
}

/// 画像を、画面いっぱいに収めた大きさから始める UIScrollView(ダブルタップでの拡大などは付けない)
final class FittingScrollView: UIScrollView {
    var imageView: UIImageView?
    private var lastSize: CGSize = .zero

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let imageView, bounds.size != lastSize else { return }

        // 最初と、画面の大きさが変わったとき(向きの変更など)に、元の大きさに戻す
        lastSize = bounds.size
        zoomScale = 1
        imageView.frame = CGRect(origin: .zero, size: bounds.size)
        contentSize = bounds.size
    }
}

#Preview {
    ReceiptViewerView(image: UIImage(systemName: "doc.text.image") ?? UIImage())
}
