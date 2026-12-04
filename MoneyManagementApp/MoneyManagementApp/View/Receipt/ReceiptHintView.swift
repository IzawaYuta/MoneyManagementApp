
import SwiftUI

// MARK: - 読み取りのコツ(アニメーションするヒント画面)
// 画面は変えずに、「撮るのは上の部分だけ」→「不要な部分は写さない」→「範囲をしぼる」へ、
// 「わかった」を押すたびに、アニメーションで切り替わる。
// レシートの画像は、Assets に「ReceiptMock」という名前で入れておく。

struct ReceiptHintView: View {
    
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    /// 説明の順番
    private enum Step: Int {
        case needed     // 撮るのは、上の部分だけ(緑の枠)
        case unneeded   // 不要な部分は写さない(赤の枠)
        case trimming   // 写りすぎたときは、範囲をしぼる(青のトリミング枠)
    }
    
    @State private var step: Step = .needed
    
    // 枠の濃さ、ラベルの濃さ(色を混ぜずに入れ替えるため)
    @State private var greenFrameOpacity = 1.0
    @State private var redFrameOpacity = 0.0
    @State private var trimFrameOpacity = 0.0
    @State private var greenLabelOpacity = 1.0
    @State private var redLabelOpacity = 0.0
    
    /// トリミング枠: false = 広い枠 / true = しぼった枠(アニメーションでくり返す)
    @State private var trimTight = false
    
    // MARK: 調整用の数字
    
    /// 切り替えのアニメーションの長さ(秒)。小さいほど速い
    private let switchDuration: Double = 0.5
    
    /// トリミング枠が、広い枠 ⇄ しぼった枠 に動く長さ(秒)と、それぞれで止まる時間(秒)
    private let trimMoveDuration: Double = 1.0   // 枠が動く長さ(秒)
    private let trimWideHold: Double = 0.6       // 広い枠で止まる時間(秒)
    private let trimTightHold: Double = 1.0      // しぼった枠で止まる時間(秒)
    
    // レシート画像の大きさ(300 × 450)と、枠の位置(画像の左上が基準、単位は pt)
    private struct FrameRect {
        let left: CGFloat
        let top: CGFloat
        let width: CGFloat
        let height: CGFloat
    }
    
    private let stageSize = CGSize(width: 300, height: 450)
    private let neededFrame = FrameRect(left: 44, top: 34, width: 208, height: 239)     // 緑: 店名〜合計
    private let unneededFrame = FrameRect(left: 44, top: 268, width: 208, height: 145)  // 赤: キャンペーンなど
    private let trimWideFrame = FrameRect(left: 26, top: 20, width: 248, height: 400)   // 青: 広い枠
    private var trimTightFrame: FrameRect { neededFrame }                               // 青: しぼった枠
    
    // 色
    private let backgroundColor = Color(.systemGroupedBackground)
    private let greenLine = Color(red: 29 / 255, green: 180 / 255, blue: 15 / 255)
    private let greenText = Color(red: 15 / 255, green: 122 / 255, blue: 5 / 255)
    private let redLine = Color(red: 232 / 255, green: 0, blue: 13 / 255)
    private let redText = Color(red: 200 / 255, green: 0, blue: 10 / 255)
    private let blueLine = Color(red: 0, green: 122 / 255, blue: 1)
    private let blueText = Color(red: 0, green: 90 / 255, blue: 200 / 255)
    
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
        // トリミングの説明になったら、枠を動かし続ける(別の説明に移ると止まる)
        .task(id: step) {
            await runTrimLoop()
        }
    }
    
    // MARK: レシートの画像と枠
    
    private var receiptStage: some View {
        ZStack(alignment: .topLeading) {
            // レシートの画像。説明していない部分を、白っぽいカバーで薄くする
            Image("ReceiptMock")
                .resizable()
                .scaledToFill()
                .brightness(-0.2)   // 全体を少し暗くして、文字を濃くする
                .contrast(1.8)      // 文字と紙の差を強くして、紙の白さを戻す
                .frame(width: stageSize.width, height: stageSize.height)
                .overlay(alignment: .topLeading) {
                    // 下の部分(緑の説明のとき薄くする): 緑の枠の下から、画像の下まで
                    let lowerTop = neededFrame.top + neededFrame.height
                    Rectangle()
                        .fill(backgroundColor.opacity(0.78))
                        .frame(height: max(stageSize.height - lowerTop, 0))
                        .offset(y: lowerTop)
                        .opacity(step == .needed ? 1 : 0)
                }
                .overlay(alignment: .topLeading) {
                    // 上の部分(赤の説明のとき薄くする): 画像の上から、赤の枠の上まで
                    Rectangle()
                        .fill(backgroundColor.opacity(0.78))
                        .frame(height: unneededFrame.top)
                        .opacity(step == .unneeded ? 1 : 0)
                }
                .overlay(alignment: .topLeading) {
                    trimDim
                }
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .shadow(color: .black.opacity(0.12), radius: 10, y: 6)
            
            // 緑の枠と赤の枠。同じ動きで移動しながら、色を混ぜずに入れ替わる
            highlightFrame(
                color: greenLine, labelColor: greenText, text: "ここだけ撮る",
                frameOpacity: greenFrameOpacity, labelOpacity: greenLabelOpacity,
                isOnTop: step == .needed
            )
            highlightFrame(
                color: redLine, labelColor: redText, text: "写さない",
                frameOpacity: redFrameOpacity, labelOpacity: redLabelOpacity,
                isOnTop: step == .unneeded
            )
            
            // トリミングの枠(動き続ける)
            trimFrameView
        }
        .frame(width: stageSize.width, height: stageSize.height, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("レシートの例")
    }
    
    /// 色つきの枠(左上のラベル付き)。位置と大きさは、緑も赤も同じ動きにする
    private func highlightFrame(
        color: Color, labelColor: Color, text: String,
        frameOpacity: Double, labelOpacity: Double, isOnTop: Bool
    ) -> some View {
        // 緑の説明のときは緑の位置、それ以外(赤・トリミングへ移るとき)は赤の位置に置く
        let rect = step == .needed ? neededFrame : unneededFrame
        
        return RoundedRectangle(cornerRadius: 10)
            .fill(color.opacity(0.06))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(color, lineWidth: 3)
            )
            .opacity(frameOpacity)   // 枠そのものの濃さ
            .frame(width: rect.width, height: rect.height)
            .overlay(alignment: .topLeading) {
                label(text, color: labelColor)
                    .offset(x: 12, y: -14)
                    .opacity(labelOpacity)   // ラベルの濃さ(枠とは別)
            }
            .offset(x: rect.left, y: rect.top)
            .zIndex(isOnTop ? 1 : 0)   // 切り替え先の枠を手前に重ねる
    }
    
    private func label(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(color, in: Capsule())
    }
    
    // MARK: トリミングの枠
    
    /// 今のトリミング枠(広い ⇄ しぼった)
    private var trimRect: FrameRect {
        trimTight ? trimTightFrame : trimWideFrame
    }
    
    /// 枠の外を暗くする(枠の中をくり抜く。枠に合わせて動く)
    private var trimDim: some View {
        let rect = trimRect
        return Rectangle()
            .fill(Color.black.opacity(0.45))
            .mask {
                ZStack(alignment: .topLeading) {
                    Rectangle()
                    Rectangle()
                        .frame(width: rect.width, height: rect.height)
                        .offset(x: rect.left, y: rect.top)
                        .blendMode(.destinationOut)
                }
                .compositingGroup()
            }
            .opacity(trimFrameOpacity)
    }
    
    /// 枠線と、四隅の丸いハンドル(確認画面の範囲の調整と同じ見た目)
    private var trimFrameView: some View {
        let rect = trimRect
        let corners = [
            CGPoint(x: rect.left, y: rect.top),
            CGPoint(x: rect.left + rect.width, y: rect.top),
            CGPoint(x: rect.left + rect.width, y: rect.top + rect.height),
            CGPoint(x: rect.left, y: rect.top + rect.height)
        ]
        
        return ZStack(alignment: .topLeading) {
            Rectangle()
                .strokeBorder(blueLine, lineWidth: 2)
                .frame(width: rect.width, height: rect.height)
                .offset(x: rect.left, y: rect.top)
            
            ForEach(0..<4, id: \.self) { i in
                Circle()
                    .fill(Color.white)
                    .overlay(Circle().stroke(blueLine, lineWidth: 3))
                    .frame(width: 24, height: 24)
                    .offset(x: corners[i].x - 12, y: corners[i].y - 12)
            }
        }
        .opacity(trimFrameOpacity)
        .zIndex(2)
    }
    
    // MARK: 説明文(重なっていて、切り替わると入れ替わる)
    
    private var hintTexts: some View {
        ZStack(alignment: .topLeading) {
            hintRow(
                .needed,
                icon: "checkmark",
                color: greenText,
                title: "撮るのは、上の部分だけ",
                message: "店名・日付・合計金額が写っていれば十分です。"
            )
            hintRow(
                .unneeded,
                icon: "xmark",
                color: redText,
                title: "不要な部分は写さない",
                message: "キャンペーンや広告、ポイントの案内などは、読み取りの邪魔になり、読み取りを間違える原因になります。"
            )
            hintRow(
                .trimming,
                icon: "crop",
                color: blueText,
                title: "撮りすぎたら、範囲を調節",
                message: "不要な部分まで写ったときは、確認画面で範囲を調節すると、読み取りの精度が上がります。"
            )
        }
        .frame(maxWidth: .infinity, minHeight: 124, alignment: .topLeading)
    }
    
    private func hintRow(_ row: Step, icon: String, color: Color, title: String, message: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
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
        .opacity(step == row ? 1 : 0)
        .offset(y: rowOffset(for: row))
        .accessibilityHidden(step != row)
    }
    
    /// 前の説明は少し上へ、次の説明は少し下から現れる
    private func rowOffset(for row: Step) -> CGFloat {
        if row.rawValue < step.rawValue { return -6 }
        if row.rawValue > step.rawValue { return 6 }
        return 0
    }
    
    // MARK: ページの点
    
    private var pageDots: some View {
        HStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { i in
                Capsule()
                    .fill(step.rawValue == i ? Color.primary : Color(.systemGray3))
                    .frame(width: step.rawValue == i ? 22 : 8, height: 8)
            }
        }
        .accessibilityHidden(true)
    }
    
    // MARK: ボタン
    
    private var bottomButtons: some View {
        HStack(spacing: 12) {
            // 2つ目以降の説明のときだけ、前の説明に戻るボタンを出す
            if step != .needed {
                Button {
                    go(to: Step(rawValue: step.rawValue - 1) ?? .needed)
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
                .buttonStyle(.plain)
            }
            
            Button {
                advance()
            } label: {
                Text(step == .trimming ? "完了" : "わかった")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Color(.systemBackground))
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(Color.primary, in: RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)
            .accessibilityHint(step == .trimming ? "この画面を閉じます" : "次の説明を表示します")
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(backgroundColor)
    }
    
    /// 「わかった」: 次の説明へ。最後の説明なら、画面を閉じる
    private func advance() {
        switch step {
        case .needed: go(to: .unneeded)
        case .unneeded: go(to: .trimming)
        case .trimming: dismiss()
        }
    }
    
    // MARK: 切り替え
    
    private func go(to newStep: Step) {
        let old = step
        
        // 枠の位置・説明文・カバーの切り替え
        withAnimation(.easeInOut(duration: switchDuration)) {
            step = newStep
        }
        
        // 枠: 切り替え先の枠を手前で先に濃くし、前の枠は、その後ろで消す
        let incoming = switchDuration * 0.4
        withAnimation(.easeOut(duration: incoming)) {
            setFrameOpacity(of: newStep, to: 1)
        }
        withAnimation(.easeIn(duration: switchDuration * 0.6).delay(incoming)) {
            setFrameOpacity(of: old, to: 0)
        }
        
        // ラベル: 前半で今のラベルが消え、後半で次のラベルが現れる
        let half = switchDuration * 0.5
        withAnimation(.easeIn(duration: half)) {
            setLabelOpacity(of: old, to: 0)
        }
        withAnimation(.easeOut(duration: half).delay(half)) {
            setLabelOpacity(of: newStep, to: 1)
        }
    }
    
    private func setFrameOpacity(of target: Step, to value: Double) {
        switch target {
        case .needed: greenFrameOpacity = value
        case .unneeded: redFrameOpacity = value
        case .trimming: trimFrameOpacity = value
        }
    }
    
    private func setLabelOpacity(of target: Step, to value: Double) {
        switch target {
        case .needed: greenLabelOpacity = value
        case .unneeded: redLabelOpacity = value
        case .trimming: break   // トリミングの枠には、ラベルがない
        }
    }
    
    // MARK: トリミング枠の動き
    
    /// 広い枠 → しぼった枠 → 広い枠 …… を、トリミングの説明の間くり返す
    private func runTrimLoop() async {
        guard step == .trimming else { return }
        
        // 広い枠から始める(動かさずに戻す)
        withAnimation(nil) { trimTight = false }
        
        // 「視差効果を減らす」がオンのときは、動かさずに広い枠のままにする
        guard !reduceMotion else { return }
        
        while !Task.isCancelled {
            guard (try? await Task.sleep(for: .seconds(trimWideHold))) != nil else { return }
            withAnimation(.easeInOut(duration: trimMoveDuration)) { trimTight = true }
            
            guard (try? await Task.sleep(for: .seconds(trimMoveDuration + trimTightHold))) != nil else { return }
            withAnimation(.easeInOut(duration: trimMoveDuration)) { trimTight = false }
            
            guard (try? await Task.sleep(for: .seconds(trimMoveDuration))) != nil else { return }
        }
    }
}

#Preview {
    ReceiptHintView()
}
