
import SwiftUI

// MARK: - 読み取りのコツ(ヒント画面)
// レシートに見立てた絵で、「必要な上の部分だけを撮る」ことを伝える

struct ReceiptHintView: View {

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                // タイトル
                VStack(spacing: 6) {
                    Text("うまく読み取るコツ")
                        .font(.title2.bold())
                    Text("レシートは、必要な部分だけを撮りましょう")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                // レシートの絵
                HintReceiptIllustration()
                    .frame(width: 200, height: 400)
                    .padding(.vertical, 12)

                // 説明
                VStack(alignment: .leading, spacing: 22) {
                    tipRow(
                        icon: "checkmark.circle.fill",
                        color: .green,
                        title: "撮るのは、上の部分だけ",
                        message: "店名・日付・合計金額が写っていれば十分です。"
                    )
                    tipRow(
                        icon: "xmark.circle.fill",
                        color: .red,
                        title: "下の部分は写さない",
                        message: "キャンペーンや広告、ポイントの案内などは、読み取りの邪魔になり、金額を間違える原因になります。"
                    )
                    tipRow(
                        icon: "crop",
                        color: .blue,
                        title: "写りすぎたときは",
                        message: "確認画面で、四隅の丸をドラッグして範囲をしぼり、「この範囲で読み取り直す」を押してください。"
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 16)
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                dismiss()
            } label: {
                Text("わかった")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .background(.bar)
        }
    }

    private func tipRow(icon: String, color: Color, title: String, message: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - レシートの絵(文字ははっきり書かず、波線で表す)

private struct HintReceiptIllustration: View {

    private let receiptColor = Color(white: 0.85)

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height

            ZStack {
                // レシート本体
                Rectangle()
                    .fill(receiptColor)
                    .shadow(color: .black.opacity(0.15), radius: 6, y: 3)

                // 店名(太い波線)
                WavyLine(waves: 1.0, amplitude: 0.5, lineWidth: 3.5)
                    .frame(width: w * 0.30, height: h * 0.025)
                    .position(x: w * 0.47, y: h * 0.05)

                // 明細・合計(波線4本)
                WavyLine(waves: 2.5, amplitude: 0.9, phase: 1.2)
                    .frame(width: w * 0.58, height: h * 0.035)
                    .position(x: w * 0.46, y: h * 0.22)
                WavyLine(waves: 2.2, amplitude: 0.9, phase: 0.2)
                    .frame(width: w * 0.52, height: h * 0.035)
                    .position(x: w * 0.45, y: h * 0.28)
                WavyLine(waves: 1.5, amplitude: 0.7, phase: 3.6)
                    .frame(width: w * 0.60, height: h * 0.035)
                    .position(x: w * 0.51, y: h * 0.33)
                WavyLine(waves: 2.8, amplitude: 0.9, phase: 4.4)
                    .frame(width: w * 0.51, height: h * 0.035)
                    .position(x: w * 0.57, y: h * 0.38)

                // 区切り線
                Rectangle()
                    .fill(Color.black)
                    .frame(width: w * 0.78, height: 1)
                    .position(x: w * 0.49, y: h * 0.50)

                // 下の部分の、関係ない情報
                Text("キャンペーン！")
                    .font(.caption2)
                    .foregroundStyle(.black)
                    .position(x: w * 0.42, y: h * 0.57)

                // 下の部分を白っぽくして、「使わない」ことを見せる
                Rectangle()
                    .fill(Color.white.opacity(0.65))
                    .frame(width: w, height: h * 0.5)
                    .position(x: w * 0.5, y: h * 0.75)

                // 必要な部分の枠(緑)
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.green.opacity(0.08))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.green, lineWidth: 3)
                    )
                    .frame(width: w + 12, height: h * 0.46)
                    .position(x: w * 0.5, y: h * 0.23)

                // ラベル: 必要な部分
                Label("ここだけ撮る", systemImage: "camera.fill")
                    .font(.caption.bold())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.green, in: Capsule())
                    .position(x: w * 0.5, y: 0)

                // ラベル: 不要な部分
                Label("写さない", systemImage: "xmark")
                    .font(.caption.bold())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.red, in: Capsule())
                    .position(x: w * 0.5, y: h * 0.76)
            }
        }
    }
}

// MARK: - 波線(文字の代わり)

private struct WavyLine: View {
    var waves: Double              // 波の数
    var amplitude: CGFloat = 0.8   // 波の高さ(0〜1)
    var phase: Double = 0          // 波の始まりの位置
    var lineWidth: CGFloat = 1.5

    var body: some View {
        GeometryReader { geo in
            Path { path in
                let steps = 80
                for i in 0...steps {
                    let t = Double(i) / Double(steps)
                    let x = geo.size.width * CGFloat(t)
                    let wave = CGFloat(sin(t * waves * 2 * .pi + phase))
                    let y = geo.size.height / 2 + wave * (geo.size.height / 2) * amplitude
                    if i == 0 {
                        path.move(to: CGPoint(x: x, y: y))
                    } else {
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                }
            }
            .stroke(
                Color(white: 0.25),
                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
            )
        }
    }
}

#Preview {
    ReceiptHintView()
}
