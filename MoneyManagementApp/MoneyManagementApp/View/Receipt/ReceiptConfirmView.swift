import SwiftUI

// MARK: - 確認画面に渡すデータ

/// 読み取り直後に確認画面を開くためのデータ(fullScreenCover(item:) 用)
struct ReceiptConfirmation: Identifiable {
    let id = UUID()
    let image: UIImage
    let result: ReceiptResult
}

/// 確認画面で「確定」したときにHomeへ渡す内容
struct ReceiptInput {
    var type: TransactionType
    var date: Date
    var amount: Int?
    var memo: String
    var image: UIImage
}

// MARK: - 確認画面

struct ReceiptConfirmView: View {
    
    @Environment(\.dismiss) private var dismiss
    
    private enum Field { case amount, memo }
    @FocusState private var focusedField: Field?
    
    // 自動で読み取る項目の設定(設定シートで切り替える)
    @AppStorage(ReceiptReadSettings.dateKey) private var autoReadDate = true
    @AppStorage(ReceiptReadSettings.amountKey) private var autoReadAmount = true
    @AppStorage(ReceiptReadSettings.memoKey) private var autoReadMemo = true
    
    // 撮ったままの元画像と、読み取る範囲(画像に対する割合)
    @State private var image: UIImage
    @State private var cropRect = ReceiptCropEditor.fullRect
    /// 最後に読み取りに使った範囲(cropRect と違うときに「読み取り直す」を出す)
    @State private var appliedCropRect = ReceiptCropEditor.fullRect
    @State private var isAdjustingCrop = false
    
    /// 最後の読み取り結果(設定を切り替えたときに、入れ直すために持っておく)
    @State private var lastResult: ReceiptResult
    
    // 編集できる値
    @State private var type: TransactionType
    @State private var date: Date
    @State private var amountText: String
    @State private var memo: String
    
    @State private var showCamera = false
    @State private var showSettings = false
    @State private var isReading = false
    @State private var showHint = false
    
    @State private var showDismissAlert = false
    
    // 読み取れなかった項目に入れておく値(Homeで入力済みの内容)
    private let fallbackDate: Date
    private let fallbackAmount: String
    private let fallbackMemo: String
    
    private let onConfirm: (ReceiptInput) -> Void
    
    init(
        image: UIImage,
        result: ReceiptResult,
        initialType: TransactionType,
        fallbackDate: Date,
        fallbackAmount: String,
        fallbackMemo: String,
        onConfirm: @escaping (ReceiptInput) -> Void
    ) {
        _image = State(initialValue: image)
        _lastResult = State(initialValue: result)
        _type = State(initialValue: initialType)
        
        // 自動で読み取る設定がオフの項目は、読み取り結果を使わない
        let useDate = ReceiptReadSettings.isOn(ReceiptReadSettings.dateKey)
        let useAmount = ReceiptReadSettings.isOn(ReceiptReadSettings.amountKey)
        let useMemo = ReceiptReadSettings.isOn(ReceiptReadSettings.memoKey)
        
        _date = State(initialValue: (useDate ? result.date : nil) ?? fallbackDate)
        _amountText = State(initialValue:
                                (useAmount ? result.amount : nil).map(String.init)
                            ?? (fallbackAmount.isEmpty ? "0" : fallbackAmount))
        _memo = State(initialValue: (useMemo ? result.storeName : nil) ?? fallbackMemo)
        
        self.fallbackDate = fallbackDate
        self.fallbackAmount = fallbackAmount
        self.fallbackMemo = fallbackMemo
        self.onConfirm = onConfirm
    }
    
    // 読み取れたかどうか(設定がオフの項目は「読み取れた」にならない)
    private var dateRead: Bool { autoReadDate && lastResult.date != nil }
    private var amountRead: Bool { autoReadAmount && lastResult.amount != nil }
    private var memoRead: Bool { autoReadMemo && lastResult.storeName != nil }
    
    var body: some View {
        NavigationStack {
            List {
                Section {
                    ReceiptCropEditor(
                        image: image,
                        cropRect: $cropRect,
                        isDragging: $isAdjustingCrop
                    )
                    .frame(height: 340)
                    
                    if cropRect != appliedCropRect {
                        Button {
                            rereadWithCropRect()
                        } label: {
                            Label("この範囲で読み取り直す", systemImage: "text.viewfinder")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                } header: {
                    hintHeader
                }
                
                Section {
                    typeRow
                    dateRow
                    amountRow
                    memoRow
                } footer: {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(Color.orange)
                        Text("の項目は読み取れませんでした。\n内容を確認して、必要なら入力してください。")
                    }
                }
            }
            .scrollDisabled(isAdjustingCrop)
            .scrollDismissesKeyboard(.interactively)
            .sheet(isPresented: $showHint) {
                ReceiptHintView()
                    .interactiveDismissDisabled(true)
            }
            .navigationTitle("読み取り結果の確認")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        showDismissAlert.toggle()
                    } label: {
                        Image(systemName: "xmark")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        focusedField = nil
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完了") { focusedField = nil }
                }
            }
            .alert("内容を破棄", isPresented: $showDismissAlert) {
                Button("キャンセル", role: .cancel) {}
                Button("破棄する", role: .destructive) { dismiss() }
            }
            .safeAreaInset(edge: .bottom) {
                bottomButtons
            }
            .overlay {
                if isReading {
                    ZStack {
                        Color.black.opacity(0.3).ignoresSafeArea()
                        ProgressView("読み取り中…")
                            .padding(24)
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                    }
                }
            }
            // 設定を切り替えた項目だけ、入れ直す(他の項目に手入力した内容は消さない)
            .onChange(of: autoReadDate) { applyDate() }
            .onChange(of: autoReadAmount) { applyAmount() }
            .onChange(of: autoReadMemo) { applyMemo() }
        }
        .sheet(isPresented: $showSettings) {
            ReceiptReadSettingsView()
                .presentationBackground(Color.white)
                .presentationDetents([.height(320)])
        }
        .fullScreenCover(isPresented: $showCamera) {
            ReceiptCameraView(
                onScan: { newImage in
                    showCamera = false
                    reread(newImage)
                },
                onCancel: { showCamera = false }
            )
        }
    }
    // MARK: ヒントの見出し
    
    /// 画像の上の「うまく読み取れない場合」(押すとヒント画面が開く)
    private var hintHeader: some View {
        Button {
            focusedField = nil
            showHint = true
        } label: {
            HStack(spacing: 6) {
                Text("うまく読み取れない場合")
                    .font(.subheadline)
                    .foregroundStyle(.gray)
                Image(systemName: "lightbulb")
                    .font(.subheadline)
                    .foregroundStyle(Color.orange)
            }
        }
        .buttonStyle(.plain)
        .textCase(nil)
        .accessibilityLabel("うまく読み取れない場合のヒントを見る")
    }
    
    // MARK: 各項目の行
    
    private var typeRow: some View {
        HStack {
            // 収支は、Homeで選んでいる状態から始まるので常にチェック
            statusIcon(isRead: true, isEnabled: true)
            Text("収支")
            Spacer()
            Picker("", selection: $type) {
                ForEach(TransactionType.allCases, id: \.self) { type in
                    Text(type.rawValue).tag(type)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
        }
    }
    
    private var dateRow: some View {
        HStack {
            statusIcon(isRead: dateRead, isEnabled: autoReadDate)
            DatePicker("日付", selection: $date, displayedComponents: .date)
        }
    }
    
    private var amountRow: some View {
        HStack {
            statusIcon(isRead: amountRead, isEnabled: autoReadAmount)
            Text("金額")
            Spacer()
            // 「¥」と数字は、間を空けずに1つのまとまりにする
            HStack(spacing: 0) {
                Text("¥")
                // 見えない文字で幅を数字の長さに合わせる
                Text(amountText.isEmpty ? "0" : amountText)
                    .opacity(0)
                    .padding(.trailing, 2)
                    .overlay {
                        TextField("0", text: $amountText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .focused($focusedField, equals: .amount)
                            .onChange(of: amountText) {
                                // 数字だけ(9桁まで)にして、先頭の0は取る(05 → 5)
                                let digits = String(amountText.filter(\.isNumber).prefix(9))
                                let normalized = digits.isEmpty ? "" : String(Int(digits) ?? 0)
                                if normalized != amountText { amountText = normalized }
                            }
                    }
            }
        }
    }
    
    private var memoRow: some View {
        HStack {
            statusIcon(isRead: memoRead, isEnabled: autoReadMemo)
            Text("メモ")
            TextField("店名など", text: $memo)
                .multilineTextAlignment(.trailing)
                .focused($focusedField, equals: .memo)
        }
    }
    
    /// 読み取れた: チェック / 読み取れなかった: 注意マーク / 自動読み取りをオフにした: グレーのマイナス
    @ViewBuilder
    private func statusIcon(isRead: Bool, isEnabled: Bool) -> some View {
        if !isEnabled {
            Image(systemName: "minus.circle.fill")
                .foregroundStyle(Color.secondary)
        } else if isRead {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Color.green)
        } else {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color.orange)
        }
    }
    
    // MARK: 下のボタン
    
    private var bottomButtons: some View {
        HStack(spacing: 12) {
            Button {
                focusedField = nil
                showCamera = true
            } label: {
                Label("もう一度撮る", systemImage: "camera")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            
            Button {
                confirm()
            } label: {
                Text("確定")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
        .controlSize(.large)
        .padding()
        .background(.bar)
    }
    
    // MARK: 処理
    
    private func confirm() {
        focusedField = nil
        onConfirm(ReceiptInput(
            type: type,
            date: date,
            amount: Int(amountText),
            memo: memo,
            image: croppedImage()
        ))
        dismiss()
    }
    
    /// 調整した範囲で切り出した画像(範囲を調整していなければ、撮ったままの画像)
    private func croppedImage() -> UIImage {
        guard cropRect != ReceiptCropEditor.fullRect else { return image }
        return image.cropped(toNormalized: cropRect) ?? image
    }
    
    /// もう一度撮った画像に入れ替えて、読み取る(範囲は元に戻す)
    private func reread(_ newImage: UIImage) {
        Task {
            isReading = true
            defer { isReading = false }
            
            image = newImage
            cropRect = ReceiptCropEditor.fullRect
            appliedCropRect = ReceiptCropEditor.fullRect
            await readText(from: newImage)
        }
    }
    
    /// 調整した範囲だけを切り出して、読み取り直す
    private func rereadWithCropRect() {
        focusedField = nil
        Task {
            isReading = true
            defer { isReading = false }
            
            let source = image
            let selectedRect = cropRect
            let target = await Task.detached(priority: .userInitiated) {
                source.cropped(toNormalized: selectedRect)
            }.value ?? source
            
            appliedCropRect = selectedRect
            await readText(from: target)
        }
    }
    
    /// 画像を読み取り、各項目を入れ替える(設定がオフの項目は、読み取り結果を使わない)
    private func readText(from target: UIImage) async {
        let lines = (try? await ReceiptTextRecognizer.recognize(target)) ?? []
        lastResult = ReceiptParser.parse(lines: lines)
        applyDate()
        applyAmount()
        applyMemo()
    }
    
    // 読み取り結果(または、読み取らない設定のときはHomeで入力済みの内容)を、各項目に入れる
    private func applyDate() {
        date = (autoReadDate ? lastResult.date : nil) ?? fallbackDate
    }
    
    private func applyAmount() {
        amountText = (autoReadAmount ? lastResult.amount : nil).map(String.init)
        ?? (fallbackAmount.isEmpty ? "0" : fallbackAmount)
    }
    
    private func applyMemo() {
        memo = (autoReadMemo ? lastResult.storeName : nil) ?? fallbackMemo
    }
}

#Preview("全部読み取れた") {
    ReceiptConfirmView(
        image: UIImage(systemName: "doc.text.image") ?? UIImage(),
        result: ReceiptResult(
            date: Date(),
            amount: 1280,
            storeName: "ローソン",
            rawText: ""
        ),
        initialType: .expense,
        fallbackDate: Date(),
        fallbackAmount: "",
        fallbackMemo: "",
        onConfirm: { _ in }
    )
}

#Preview("読み取れなかった") {
    ReceiptConfirmView(
        image: UIImage(systemName: "doc.text.image") ?? UIImage(),
        result: ReceiptResult(
            date: nil,
            amount: nil,
            storeName: nil,
            rawText: ""
        ),
        initialType: .expense,
        fallbackDate: Date(),
        fallbackAmount: "",
        fallbackMemo: "",
        onConfirm: { _ in }
    )
    .tint(.black)
}
