
import SwiftUI

// MARK: - 読み取りのコツ(アニメーションするヒント画面)
// 画面は変えずに、「撮るのは上の部分だけ」→「不要な部分は写さない」へ、アニメーションで切り替わる。
// レシートの画像は、Assets に「ReceiptMock」という名前で入れておく。

struct ReceiptHintView: View {

    @Environment(\.dismiss) private var dismiss

    /// false: 「撮るのは、上の部分だけ」 / true: 「不要な部分は写さない」
    @State private var showsUnneeded = false

    // レシート画像の大きさと、枠の位置
    private let stageSize = CGSize(width: 300, height: 450)
    private let frameLeft: CGFloat = 44
    private let frameWidth: CGFloat = 208
    private let neededFrame = (top: CGFloat(34), height: CGFloat(239)) /// 店名〜合計
    private let unneededFrame = (top: CGFloat(268), height: CGFloat(145)) /// キャンペーンなど

    // 色
    private let backgroundColor = Color(.systemGroupedBackground)
    private let greenLine = Color(red: 29 / 255, green: 180 / 255, blue: 15 / 255)
    private let greenText = Color(red: 15 / 255, green: 122 / 255, blue: 5 / 255)
    private let redLine = Color(red: 232 / 255, green: 0, blue: 13 / 255)
    private let redText = Color(red: 200 / 255, green: 0, blue: 10 / 255)

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Text("うまく読み取るコツ")
                    .font(.title2.bold())
                Text("レシートは、必要な部分だけを撮りましょう")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.top, 8)

                receiptStage
                    .padding(.top, 26)

                hintTexts
                    .padding(.top, 22)

                pageDots
                    .padding(.top, 10)
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 16)
        }
        .background(backgroundColor.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            bottomButtons
        }
    }

    // MARK: レシートの画像と枠

    private var receiptStage: some View {
        ZStack(alignment: .topLeading) {
            // レシートの画像。使わない部分を、白っぽいカバーで薄くする
            Image("ReceiptMock")
                .resizable()
                .scaledToFill()
                .brightness(-0.2)   // 全体を少し暗くして、文字を濃くする
                .contrast(1.8)      // 文字と紙の差を強くして、紙の白さを戻す
                .frame(width: stageSize.width, height: stageSize.height)
                .overlay(alignment: .topLeading) {
                    // 下の部分(最初の状態で薄くする)
                    Rectangle()
                        .fill(backgroundColor.opacity(0.78))
                        .frame(height: stageSize.height - 265)
                        .offset(y: 265)
                        .opacity(showsUnneeded ? 0 : 1)
                }
                .overlay(alignment: .topLeading) {
                    // 上の部分(切り替わったあとで薄くする)
                    Rectangle()
                        .fill(backgroundColor.opacity(0.78))
                        .frame(height: 266)
                        .opacity(showsUnneeded ? 1 : 0)
                }
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .shadow(color: .black.opacity(0.12), radius: 10, y: 6)

            // 必要な部分(緑)→ 不要な部分(赤)へ動く枠
            RoundedRectangle(cornerRadius: 10)
                .fill((showsUnneeded ? redLine : greenLine).opacity(0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(showsUnneeded ? redLine : greenLine, lineWidth: 3)
                )
                .frame(
                    width: frameWidth,
                    height: showsUnneeded ? unneededFrame.height : neededFrame.height
                )
                .overlay(alignment: .topLeading) {
                    frameLabels
                }
                .offset(
                    x: frameLeft,
                    y: showsUnneeded ? unneededFrame.top : neededFrame.top
                )
        }
        .frame(width: stageSize.width, height: stageSize.height, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("レシートの例。店名から合計金額までの上の部分を撮り、キャンペーンなどの下の部分は写さない")
    }

    /// 枠の左上のラベル
    private var frameLabels: some View {
        ZStack(alignment: .leading) {
            label("ここだけ撮る", color: greenText)
                .opacity(showsUnneeded ? 0 : 1)
            label("写さない", color: redText)
                .opacity(showsUnneeded ? 1 : 0)
        }
        .offset(x: 12, y: -14)
    }

    private func label(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(color, in: Capsule())
    }

    // MARK: 説明文(2つが重なっていて、切り替わると入れ替わる)

    private var hintTexts: some View {
        ZStack(alignment: .topLeading) {
            hintRow(
                icon: "checkmark",
                color: greenText,
                title: "撮るのは、上の部分だけ",
                message: "店名・日付・合計金額が写っていれば十分です。"
            )
            .opacity(showsUnneeded ? 0 : 1)
            .offset(y: showsUnneeded ? -6 : 0)
            .accessibilityHidden(showsUnneeded)

            hintRow(
                icon: "xmark",
                color: redText,
                title: "不要な部分は写さない",
                message: "キャンペーンや広告、ポイントの案内などは、読み取りの邪魔になり、読み取りを間違える原因になります。"
            )
            .opacity(showsUnneeded ? 1 : 0)
            .offset(y: showsUnneeded ? 0 : 6)
            .accessibilityHidden(!showsUnneeded)
        }
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
    }

    private func hintRow(icon: String, color: Color, title: String, message: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title2.weight(.semibold))
                .foregroundStyle(color)
                .frame(width: 28)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(size: 19, weight: .bold))
                Text(message)
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: ページの点

    private var pageDots: some View {
        HStack(spacing: 6) {
            Capsule()
                .fill(showsUnneeded ? Color(.systemGray3) : Color.primary)
                .frame(width: showsUnneeded ? 8 : 22, height: 8)
            Capsule()
                .fill(showsUnneeded ? Color.primary : Color(.systemGray3))
                .frame(width: showsUnneeded ? 22 : 8, height: 8)
        }
        .accessibilityHidden(true)
    }

    // MARK: ボタン
    
    private var bottomButtons: some View {
        HStack(spacing: 12) {
            // 2つ目の説明のときだけ、1つ目の説明に戻るボタンを出す
            if showsUnneeded {
                Button {
                    switchHint(toUnneeded: false)
                } label: {
                    Text("戻る")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Color.primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Color(.systemGray5), in: RoundedRectangle(cornerRadius: 14))
                }
                .frame(width: 110)
                .transition(.opacity)
            }
            
            Button {
                if showsUnneeded {
                    dismiss()   // 2つ目の説明で押したら、画面を閉じる
                } else {
                    switchHint(toUnneeded: true)   // 1つ目の説明で押したら、次の説明へ
                }
            } label: {
                Text("わかった")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Color(.systemBackground))
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(Color.primary, in: RoundedRectangle(cornerRadius: 14))
            }
            .accessibilityHint(showsUnneeded ? "この画面を閉じます" : "次の説明を表示します")
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(backgroundColor)
    }
    
    /// 枠・説明・ボタンを、アニメーションで切り替える
    private func switchHint(toUnneeded: Bool) {
        withAnimation(.easeInOut(duration: 0.5)) {
            showsUnneeded = toUnneeded
        }
    }
}

#Preview {
    ReceiptHintView()
}
