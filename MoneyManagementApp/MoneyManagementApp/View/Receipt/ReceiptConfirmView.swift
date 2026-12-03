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
}

// MARK: - 確認画面

struct ReceiptConfirmView: View {
    
    @Environment(\.dismiss) private var dismiss
    
    private enum Field { case amount, memo }
    @FocusState private var focusedField: Field?
    
    // 撮ったままの元画像と、読み取る範囲(画像に対する割合)
    @State private var image: UIImage
    @State private var cropRect = ReceiptCropEditor.fullRect
    /// 最後に読み取りに使った範囲(cropRect と違うときに「読み取り直す」を出す)
    @State private var appliedCropRect = ReceiptCropEditor.fullRect
    @State private var isAdjustingCrop = false
    
    // 読み取れたかどうか(チェック / 注意マークの切り替え用)
    @State private var dateRead: Bool
    @State private var amountRead: Bool
    @State private var memoRead: Bool
    
    // 編集できる値
    @State private var type: TransactionType
    @State private var date: Date
    @State private var amountText: String
    @State private var memo: String
    
    @State private var showCamera = false
    @State private var isReading = false
    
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
        _type = State(initialValue: initialType)
        _dateRead = State(initialValue: result.date != nil)
        _amountRead = State(initialValue: result.amount != nil)
        _memoRead = State(initialValue: result.storeName != nil)
        _date = State(initialValue: result.date ?? fallbackDate)
        _amountText = State(initialValue: result.amount.map(String.init) ?? fallbackAmount)
        _memo = State(initialValue: result.storeName ?? fallbackMemo)
        self.fallbackDate = fallbackDate
        self.fallbackAmount = fallbackAmount
        self.fallbackMemo = fallbackMemo
        self.onConfirm = onConfirm
    }
    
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
                } footer: {
                    Text("四隅の丸をドラッグして、レシートの範囲に合わせられます。")
                }
                
                Section {
                    typeRow
                    dateRow
                    amountRow
                    memoRow
                } footer: {
                    Text("注意マークの項目は読み取れませんでした。内容を確認して、必要なら入力してください。")
                }
            }
            .scrollDisabled(isAdjustingCrop)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("読み取り結果の確認")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完了") { focusedField = nil }
                }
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
    
    // MARK: 各項目の行
    
    private var typeRow: some View {
        HStack {
            // 収支は、Homeで選んでいる状態から始まるので常にチェック
            statusIcon(true)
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
            statusIcon(dateRead)
            DatePicker("日付", selection: $date, displayedComponents: .date)
        }
    }
    
    private var amountRow: some View {
        HStack {
            statusIcon(amountRead)
            Text("金額")
            Spacer()
            Text("¥")
            TextField("0", text: $amountText)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 140)
                .focused($focusedField, equals: .amount)
                .onChange(of: amountText) {
                    // 数字以外は入れさせない
                    let digits = amountText.filter(\.isNumber)
                    if digits != amountText { amountText = digits }
                }
        }
    }
    
    private var memoRow: some View {
        HStack {
            statusIcon(memoRead)
            Text("メモ")
            TextField("店名など", text: $memo)
                .multilineTextAlignment(.trailing)
                .focused($focusedField, equals: .memo)
        }
    }
    
    private func statusIcon(_ isRead: Bool) -> some View {
        Image(systemName: isRead ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
            .foregroundStyle(isRead ? Color.green : Color.orange)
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
            memo: memo
        ))
        dismiss()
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
    
    /// 画像を読み取り、各項目と、チェック / 注意マークを入れ替える
    private func readText(from target: UIImage) async {
        let lines = (try? await ReceiptTextRecognizer.recognize(target)) ?? []
        let result = ReceiptParser.parse(lines: lines)
        
        dateRead = result.date != nil
        amountRead = result.amount != nil
        memoRead = result.storeName != nil
        // 読み取れなかった項目は、前の内容ではなくHomeで入力済みの内容に戻す
        date = result.date ?? fallbackDate
        amountText = result.amount.map(String.init) ?? fallbackAmount
        memo = result.storeName ?? fallbackMemo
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
}
