
import SwiftUI
import SwiftData

//MARK: - 収支記録上書き画面
struct OverwriteRecordView: View {
    
    let transaction: Transaction
    
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    
    @Query(sort: \Category.sortIndex)
    private var categories: [Category]
    
    @Query private var paymentMethods: [PaymentMethod]
    
    // 編集中の値(「上書きする」を押すまで元データには反映しない)
    @State private var type: TransactionType
    @State private var date: Date
    @State private var priceTextField: String
    @State private var selectedCategoryID: UUID?
    @State private var selectedPaymentMethodID: UUID?
    @State private var memoTextField: String
    
    @State private var showDeleteAlert: Bool = false
    @State private var showCancelAlert: Bool = false
    @State private var showDatePicker: Bool = false
    @State private var showCategorySelectionView: Bool = false
    @State private var showPaymentMethodSelectionView: Bool = false
    @State private var showZeroAmountAlert: Bool = false
    @State private var showNoCategoryAlert: Bool = false
    
    // レシート画像(「上書きする」を押すまで、保存はしない)
    @State private var receiptImage: UIImage?
    @State private var receiptChanged: Bool = false
    @State private var showReceiptEditor: Bool = false
    @State private var showReceiptCamera: Bool = false
    
    init(transaction: Transaction) {
        self.transaction = transaction
        _type = State(initialValue: transaction.type)
        _date = State(initialValue: transaction.date)
        _priceTextField = State(initialValue: Self.formatPrice(String(transaction.amount)))
        _selectedCategoryID = State(initialValue: transaction.categoryID)
        _selectedPaymentMethodID = State(initialValue: transaction.paymentMethodID)
        _memoTextField = State(initialValue: transaction.memo ?? "")
        _receiptImage = State(initialValue: transaction.receiptImage)
    }
    
    /// 入力文字列を「¥1,280」の形に整える(数字以外は無視、最大9桁)
    private static func formatPrice(_ text: String) -> String {
        let digits = text.filter(\.isNumber).prefix(9)
        guard let value = Int(digits) else { return "" }
        return "¥" + value.formatted(.number.locale(Locale(identifier: "ja_JP")))
    }
    
    private var selectedCategory: Category? {
        categories.first(where: { $0.id == selectedCategoryID })
    }
    
    /// 表示するカテゴリー名(収支を変えたときは、記録時の名前を出さない)
    private var categoryText: String? {
        selectedCategory?.name ?? (type == transaction.type ? transaction.categoryName : nil)
    }
    
    private var selectedPaymentMethod: PaymentMethod? {
        paymentMethods.first(where: { $0.id == selectedPaymentMethodID })
    }
    
    var body: some View {
        NavigationStack {
            VStack {
                List {
                    Section {
                        HStack {
                            Text("画像")
                            Spacer()
                            if let receiptImage {
                                // 画像がある: 押すと、トリミング・取り直しの画面
                                Button {
                                    showReceiptEditor = true
                                } label: {
                                    Image(uiImage: receiptImage)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 36, height: 36)
                                        .clipShape(RoundedRectangle(cornerRadius: 6))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 6)
                                                .strokeBorder(Color.black.opacity(0.15), lineWidth: 0.5)
                                        )
                                        .padding(.vertical, -7)
                                }
                                .accessibilityLabel("レシート画像を編集")
                                .accessibilityIdentifier("overwrite.receiptButton")
                            } else {
                                // 画像がない: 押すと、カメラが開く
                                Button {
                                    showReceiptCamera = true
                                } label: {
                                    Label("撮影する", systemImage: "camera")
                                        .foregroundStyle(.black)
                                        .lineLimit(1)
                                    //                                        .fixedSize()
                                }
                                .accessibilityIdentifier("overwrite.receiptCameraButton")
                            }
                        }
                    }
                    .padding(.horizontal, 7)
                    
                    Section {
                        Picker("種類", selection: $type) {
                            Text("収入").tag(TransactionType.income)
                            Text("支出").tag(TransactionType.expense)
                        }
                        .tint(.black)
                        .pickerStyle(.menu)
                        .accessibilityIdentifier("overwrite.typePicker")
                        
                        HStack {
                            Text("日付")
                            Spacer()
                            Button(action: {
                                showDatePicker.toggle()
                            }) {
                                Text(date.formattedDateJP)
                                    .tint(.black)
                            }
                            .accessibilityIdentifier("overwrite.dateButton")
                            .sheet(isPresented: $showDatePicker) {
                                DatePickerSheet(date: $date, isPresented: $showDatePicker)
                                    .presentationDetents([.medium])
                                    .presentationBackground(.white)
                                    .onChange(of: date) { _, _ in
                                        showDatePicker = false
                                    }
                            }
                        }
                        HStack {
                            Text("金額")
                            Spacer()
                            TextField("¥0", text: $priceTextField)
                                .multilineTextAlignment(.trailing)
                                .keyboardType(.numberPad)
                                .accessibilityIdentifier("overwrite.amountField")
                                .onChange(of: priceTextField) { _, newValue in
                                    let formatted = Self.formatPrice(newValue)
                                    if formatted != newValue {
                                        priceTextField = formatted
                                    }
                                }
                        }
                    }
                    .padding(.horizontal, 7)
                    
                    Section {
                        HStack {
                            Text("カテゴリー")
                            Spacer()
                            Button(action: {
                                showCategorySelectionView.toggle()
                            }) {
                                Text(categoryText ?? "未選択")
                                .tint(categoryText == nil ? .gray : .black)
                            }
                            .accessibilityIdentifier("overwrite.categoryButton")
                            .sheet(isPresented: $showCategorySelectionView) {
                                CategorySelectionView(
                                    selectedCategoryID: $selectedCategoryID,
                                    transactionType: type
                                )
                            }
                        }
                        HStack {
                            Text("支払方法")
                            Spacer()
                            Button(action: {
                                showPaymentMethodSelectionView.toggle()
                            }) {
                                Text(selectedPaymentMethod?.name ?? transaction.paymentMethodName ?? "未選択")
                                    .tint((transaction.paymentMethodName == nil) ? .gray : .black)
                            }
                            .accessibilityIdentifier("overwrite.paymentButton")
                            .sheet(isPresented: $showPaymentMethodSelectionView) {
                                PaymentMethodView(selectedPaymentMethodID: $selectedPaymentMethodID)
                            }
                        }
                    }
                    .padding(.horizontal, 7)
                    
                    Section {
                        TextField("メモ", text: $memoTextField)
                            .multilineTextAlignment(.leading)
                    }
                    .padding(.horizontal, 7)
                }
                .padding(.horizontal, 3)
                .listSectionSpacing(27)
                
                VStack(alignment: .center, spacing: 18) {
                    Button(action: {
                        requestSave()
                    }) {
                        Text("上書きする")
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .padding()
                    }
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 40))
                    .padding(.horizontal, 20)
                    .alert("金額が0円です", isPresented: $showZeroAmountAlert) {
                        Button("キャンセル", role: .cancel) {}
                        Button("0円で上書き") {
                            save()
                        }
                    } message: {
                        Text("0円のまま上書きしますか？")
                    }
                    
                    Button(action: {
                        showDeleteAlert.toggle()
                    }) {
                        Text("削除")
                            .foregroundColor(.red)
                    }
                    .alert("削除確認", isPresented: $showDeleteAlert) {
                        Button("キャンセル", role: .cancel) {}
                        Button("削除", role: .destructive) {
                            TransactionService.delete(transaction, in: modelContext)
                            dismiss()
                        }
                    } message: {
                        Text("記録を削除しますか？")
                    }
                }
                .padding(.bottom, 30)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .onChange(of: type) { _, newType in
                if newType == transaction.type {
                    // 元の収支に戻したら、元のカテゴリーに戻す
                    selectedCategoryID = transaction.categoryID
                } else if selectedCategory?.type != newType {
                    selectedCategoryID = categories.first { $0.type == newType }?.id
                }
            }
            .navigationTitle("上書き")
            .navigationBarTitleDisplayMode(.inline)
            .alert("カテゴリーを選択してください", isPresented: $showNoCategoryAlert) {
                Button("OK", role: .cancel) {}
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: {
                        showCancelAlert.toggle()
                    }) {
                        Image(systemName: "xmark")
                    }
                    .accessibilityIdentifier("overwrite.closeButton")
                }
            }
            .alert("変更を破棄", isPresented: $showCancelAlert) {
                Button("キャンセル", role: .cancel) {}
                Button("破棄", role: .destructive) { dismiss() }
            } message: {
                Text("変更を破棄しますか？")
            }
            .fullScreenCover(isPresented: $showReceiptEditor) {
                if let currentImage = receiptImage {
                    ReceiptEditView(image: currentImage) { newImage in
                        receiptImage = newImage
                        receiptChanged = true
                    }
                }
            }
        }
        .fullScreenCover(isPresented: $showReceiptCamera) {
            ReceiptCameraView(
                onScan: { image in
                    showReceiptCamera = false
                    receiptImage = image
                    receiptChanged = true
                },
                onCancel: { showReceiptCamera = false }
            )
        }
    }
    
    // MARK: - 上書き保存
    
    /// 金額が0円(空を含む)ならアラートを出して保留し、それ以外は上書きする
    private func requestSave() {
        if selectedCategory == nil {
            showNoCategoryAlert = true
        } else if TransactionService.isZeroAmount(priceTextField) {
            showZeroAmountAlert = true
        } else {
            save()
        }
    }
    
    private func save() {
        let saved = TransactionService.update(
            transaction,
            type: type,
            date: date,
            amountText: priceTextField,
            memo: memoTextField,
            category: selectedCategory,
            paymentMethod: selectedPaymentMethod,
            newReceiptImage: receiptChanged ? receiptImage : nil
        )
        if saved {
            dismiss()
        }
    }
}

extension Date {
    var formattedDateJP: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ja_JP")
        formatter.dateFormat = "yyyy/MM/dd"
        return formatter.string(from: self)
    }
}

#if DEBUG
#Preview("画像あり") {
    let container = try! ModelContainer(
        for: Transaction.self, Category.self, PaymentMethod.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    let transaction = Transaction()
    container.mainContext.insert(transaction)
    
    // この記録に、仮のレシート画像を付ける
    transaction.setReceiptImage(ReceiptImageStore.previewImage())
    
    return OverwriteRecordView(transaction: transaction)
        .modelContainer(container)
}

#Preview("画像なし") {
    let container = try! ModelContainer(
        for: Transaction.self, Category.self, PaymentMethod.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    let transaction = Transaction()
    container.mainContext.insert(transaction)
    
    return OverwriteRecordView(transaction: transaction)
        .modelContainer(container)
}
#endif
