
import SwiftUI

// MARK: - 上書き画面から遷移、レシート画像の編集画面(トリミングと取り直し)
// 上書き画面の「画像」から開く。「完了」を押したときに、変更があれば onDone で画像を返す。
// 画像の保存は、上書き画面の「上書きする」を押したときに行う。

struct ReceiptEditView: View {

    @Environment(\.dismiss) private var dismiss

    /// 変更して「完了」を押したときだけ呼ばれる(変更がなければ呼ばれない)
    private let onDone: (UIImage) -> Void

    @State private var image: UIImage
    @State private var cropRect = ReceiptCropEditor.fullRect
    @State private var isAdjustingCrop = false
    @State private var isRetaken = false
    @State private var showCamera = false

    init(image: UIImage, onDone: @escaping (UIImage) -> Void) {
        _image = State(initialValue: image)
        self.onDone = onDone
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // 画像と、範囲を調節する枠
                ReceiptCropEditor(
                    image: image,
                    cropRect: $cropRect,
                    isDragging: $isAdjustingCrop
                )
                .frame(maxHeight: .infinity)

                Text("四隅の丸をドラッグして、残したい範囲に合わせます。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 8)

                bottomButtons
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("レシート画像")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()   // 変更は反映しない
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("閉じる")
                }
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            ReceiptCameraView(
                onScan: { newImage in
                    showCamera = false
                    image = newImage
                    cropRect = ReceiptCropEditor.fullRect   // 取り直したら、範囲は元に戻す
                    isRetaken = true
                },
                onCancel: { showCamera = false }
            )
        }
    }

    // MARK: ボタン

    private var bottomButtons: some View {
        HStack(spacing: 12) {
            Button {
                showCamera = true
            } label: {
                Label("もう一度撮る", systemImage: "camera")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)

            Button {
                finish()
            } label: {
                Text("完了")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
        .controlSize(.large)
        .padding()
        .background(.bar)
    }

    // MARK: 処理

    /// 変更があれば、範囲を切り出した画像を返して閉じる
    private func finish() {
        let hasCrop = cropRect != ReceiptCropEditor.fullRect

        if hasCrop || isRetaken {
            let result = hasCrop ? (image.cropped(toNormalized: cropRect) ?? image) : image
            onDone(result)
        }
        dismiss()
    }
}

#Preview {
    ReceiptEditView(
        image: UIImage(named: "ReceiptMock") ?? UIImage(systemName: "doc.text.image") ?? UIImage(),
        onDone: { _ in }
    )
}
