
import SwiftUI
import SwiftData

// MARK: - 収支入力画面
struct Home: View {
    
    @Environment(\.modelContext) private var modelContext
    
    @Query(sort: \Category.sortIndex)
    private var categories: [Category]
    @Query private var paymentMethod: [PaymentMethod]
    @Query(sort: \UsualRecord.createdAt, order: .reverse)
    private var usualRecords: [UsualRecord]
    
    /// 選択中のカテゴリー
    private var selectedCategory: Category? {
        categories.first(where: { $0.id == selectedCategoryID })
    }
    
    /// 選択中の収支の、先頭のカテゴリー
    private var firstCategoryID: UUID? {
        categories.first { $0.type == selectedTransactionType }?.id
    }
    
    private var selectedPaymentMethod: PaymentMethod? {
        paymentMethod.first(where: { $0.id == selectedPaymentMethodID })
    }
    
    @FocusState private var focusedField: Field?
    
    @State private var selectedTransactionType: TransactionType = .expense
    @State private var selectedDate = Date()
    @State private var onTapDate: Bool = false
    @State private var priceTextField = ""
    @State private var calc = AmountCalculator()
    @State private var showZeroAmountAlert = false
    @State private var showNoCategoryAlert = false
    @State private var memoTextField = ""
    
    @State private var showCategorySelectionView: Bool = false
    @State var selectedCategoryID: UUID?
    @State private var showPaymentMethodView = false
    @State private var selectedPaymentMethodID: UUID?
    @State private var showUsualRecordSheet: Bool = false
    @State private var showReceiptCamera = false
    @State private var isReadingReceipt = false
    @State private var receiptConfirmation: ReceiptConfirmation?
    @State private var pendingReceiptImage: UIImage?
    
    /// ボタンのデザイン(.flat = 平ら / .sink = 沈み込む)
    private let buttonDesign: ButtonDesign = .flat
    
    // 追加するプロパティ
    @State private var selectedUsualRecordID: UUID?
    
    private var selectedUsualRecord: UsualRecord? {
        usualRecords.first { $0.id == selectedUsualRecordID }
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                VStack(spacing: 20) {
                    topSection
                    inputSheet
                    QuickAmountButtons(priceText: $priceTextField, calc: $calc)
                        .layoutPriority(1)
                    InputActionButtons(
                        accentColor: accentColor,
                        design: buttonDesign,
                        onConfirm: { requestSave() },
                        onClear: { clearButton() }
                    )
                    .padding(.horizontal, 20)
                    .padding(.bottom, 16)
                }
            }
            .background {
                Image("BackDesign")
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
            }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    transactionTypePicker
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        focusedField = nil
                        if UITestSupport.usesTestReceipt {
                            receiptConfirmation = UITestSupport.testReceipt()
                        } else {
                            showReceiptCamera = true
                        }
                    } label: {
                        Image(systemName: "camera.viewfinder")
                    }
                    .accessibilityIdentifier("home.receiptButton")
                }
            }
        }
        .alert("カテゴリーを選択してください", isPresented: $showNoCategoryAlert) {
            Button("OK", role: .cancel) {}
        }
        .alert("金額が0円です", isPresented: $showZeroAmountAlert) {
            Button("キャンセル", role: .cancel) {}
            Button("0円で記録") {
                saveTransaction()
            }
        } message: {
            Text("0円のまま記録しますか？")
        }
        .fullScreenCover(isPresented: $showReceiptCamera) {
            ReceiptCameraView(
                onScan: { image in
                    showReceiptCamera = false
                    readReceipt(image)
                },
                onCancel: { showReceiptCamera = false }
            )
        }
        .fullScreenCover(item: $receiptConfirmation) { confirmation in
            ReceiptConfirmView(
                image: confirmation.image,
                result: confirmation.result,
                initialType: .expense,   // レシートは支出
                fallbackDate: selectedDate,
                fallbackAmount: priceTextField,
                fallbackMemo: memoTextField,
                onConfirm: { applyReceiptInput($0) }
            )
        }
        .overlay {
            if isReadingReceipt {
                ZStack {
                    Color.black.opacity(0.3).ignoresSafeArea()
                    ProgressView("読み取り中…")
                        .padding(24)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                }
            }
        }
        .onAppear {
            selectDefaultsIfNeeded()
            syncRecordCopiesOnce()
            recordDueFixedCosts()
        }
        .onChange(of: categories.map { "\($0.id)\($0.typeRaw)" }) { selectDefaultsIfNeeded() }
        .onChange(of: selectedTransactionType) { selectDefaultsIfNeeded() }
        .onChange(of: paymentMethod.map(\.id)) { selectDefaultsIfNeeded() }
    }
    
    // MARK: 背景
    private var backgroundGradient: some View {
        //        LinearGradient(
        //            colors: selectedTransactionType == .expense
        //            ? [Color(red: 255.0 / 255.0, green: 137.0 / 255.0, blue: 114.0 / 255.0),
        //               Color(red: 241.0 / 255.0, green: 237.0 / 255.0, blue: 235.0 / 255.0)]
        //            : [Color(red: 139.0 / 255.0, green: 192.0 / 255.0, blue: 255.0 / 255.0),
        //               Color(red: 233.0 / 255.0, green: 241.0 / 255.0, blue: 255.0 / 255.0)],
        //            startPoint: .topLeading,
        //            endPoint: .center
        //        )
        //        .opacity(0.8)
        ZStack {
            Color.black
            //            RadialGradient(
            //                colors: [
            //                    .red.opacity(0.6),
            //                    .red.opacity(0.15),
            //                    .clear
            //                ],
            //                center: .topLeading,
            //                startRadius: 0,
            //                endRadius: 500
            //            )
            LinearGradient(
                colors: selectedTransactionType == .expense
                ? [Color(red: 255.0 / 255.0, green: 137.0 / 255.0, blue: 114.0 / 255.0),
                   Color(red: 241.0 / 255.0, green: 237.0 / 255.0, blue: 235.0 / 255.0)]
                : [Color(red: 139.0 / 255.0, green: 192.0 / 255.0, blue: 255.0 / 255.0),
                   Color(red: 233.0 / 255.0, green: 241.0 / 255.0, blue: 255.0 / 255.0)],
                startPoint: .topLeading,
                endPoint: .center
            )
            .opacity(0.8)
        }
        .ignoresSafeArea()
    }
    
    // MARK: ボタンの色
    /// 確定・クリアボタンの下に敷く色(背景グラデーションの2色目に合わせて、収入/支出で切り替える)
    private var accentColor: Color {
        selectedTransactionType == .expense ? Color(red: 241.0 / 255.0, green: 237.0 / 255.0, blue: 235.0 / 255.0) : Color(red: 233.0 / 255.0, green: 241.0 / 255.0, blue: 255.0 / 255.0)
    }
    
    // MARK: 上部(金額)
    private var topSection: some View {
        VStack(spacing: 10) {
            AmountDisplay(text: $priceTextField, color: amountColor, imageName: imageName)
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .padding(.top, -30)
    }
    
    // MARK: 金額の色
    /// 支出は赤、収入は青
    private var amountColor: Color {
        selectedTransactionType == .expense ? .red : .blue
    }
    
    private var imageName: String {
        selectedTransactionType == .expense ? "arrow.down.forward" : "arrow.up.forward"
    }
    
    // MARK: 白いシート(日付・カテゴリー・支払方法・メモ・いつもの収支)
    private var inputSheet: some View {
        VStack(spacing: 12) {
            SelectionDate(selectedDate: $selectedDate, onTapDatePicker: $onTapDate)
            HStack(spacing: 12) {
                SelectionCard(title: "カテゴリー", systemImage: "square.grid.2x2", value: selectedCategory?.name ?? "未設定", corners: .categoryCard) {
                    showCategorySelectionView.toggle()
                }
                .accessibilityIdentifier("home.categoryCard")
                .fullScreenCover(isPresented: $showCategorySelectionView) {
                    CategorySelectionView(
                        selectedCategoryID: $selectedCategoryID,
                        transactionType: selectedTransactionType
                    )
                    .interactiveDismissDisabled(true)
                }
                SelectionCard(title: "支払方法", systemImage: "creditcard", value: selectedPaymentMethod?.name ?? "あいうえおかきくけこさしすせそたちつてと", corners: .paymentCard) {
                    showPaymentMethodView.toggle()
                }
                .accessibilityIdentifier("home.paymentCard")
                .fullScreenCover(isPresented: $showPaymentMethodView) {
                    PaymentMethodView(selectedPaymentMethodID: $selectedPaymentMethodID)
                }
            }
            
            MemoCard(text: $memoTextField, focus: $focusedField)
            
            UsualRecordCard(
                selectedTitle: selectedUsualRecord?.title,
                onOpenList: { showUsualRecordSheet = true },
            )
            .fullScreenCover(isPresented: $showUsualRecordSheet) {
                UsualRecordCardSheet(
                    records: usualRecords,
                    onApply: { applyUsualRecord($0) },
                    onDelete: { modelContext.delete($0) }
                )
            }
        }
        .padding(20)
        .background {
            RoundedRectangle(cornerRadius: 40)
                .fill(.white)
                .shadow(color: .black.opacity(0.05), radius: 10, y: 2)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, -10)
    }
    
    // MARK: 収入/支出の切り替え
    private var transactionTypePicker: some View {
        Picker("", selection: $selectedTransactionType) {
            ForEach(TransactionType.allCases, id: \.self) { type in
                Text(type.rawValue)
                    .tag(type)
            }
        }
        .pickerStyle(.segmented)
        .frame(width: 160)
        .padding(.vertical, 5)
    }
    
    // MARK: 収支確定
    /// 金額が0円(空を含む)ならアラートを出して保留し、それ以外は保存する
    /// - Returns: 保存したら true、アラートを出して保留したら false
    private func requestSave() -> Bool {
        // 「＝」を押していない入力があるときは、何もしない
        if calc.isPending { return false }
        focusedField = nil
        if selectedCategory == nil {
            showNoCategoryAlert = true
            return false
        }
        if TransactionService.isZeroAmount(priceTextField) {
            showZeroAmountAlert = true
            return false
        }
        return saveTransaction()
    }
    
    /// 予定日になった固定費を、収支として自動で記録する
    private func recordDueFixedCosts() {
        Task {
            if !UITestSupport.isUITesting {
                await JapaneseHolidayCalendar.refreshIfNeeded()
            }
            do {
                try FixedCostService.recordDue(in: modelContext)
            } catch {
                print("固定費の自動記録に失敗しました: \(error)")
            }
        }
    }
    
    @discardableResult
    private func saveTransaction() -> Bool {
        focusedField = nil
        do {
            try TransactionService.save(
                date: selectedDate,
                amountText: priceTextField,
                type: selectedTransactionType,
                memo: memoTextField,
                category: selectedCategory,
                paymentMethod: selectedPaymentMethod,
                receiptImage: pendingReceiptImage,
                in: modelContext
            )
            priceTextField = ""
            memoTextField = ""
            pendingReceiptImage = nil
            return true
        } catch {
            print("保存に失敗しました: \(error)")
            return false
        }
    }
    
    private func clearButton() {
        calc = AmountCalculator()
        selectedDate = Date()
        pendingReceiptImage = nil
        priceTextField = ""
        selectedCategoryID = firstCategoryID
        memoTextField = ""
        selectedPaymentMethodID = paymentMethod.sorted { $0.sortIndex < $1.sortIndex }.first?.id
    }
    
    /// 未選択、または選択中のものが削除されたときは、先頭のカテゴリー・支払方法を選ぶ
    private func selectDefaultsIfNeeded() {
        // 未選択、削除済み、または収支が違うカテゴリーのときは、選び直す
        if selectedCategory?.type != selectedTransactionType {
            selectedCategoryID = firstCategoryID
        }
        if selectedPaymentMethod == nil {
            selectedPaymentMethodID = paymentMethod.sorted { $0.sortIndex < $1.sortIndex }.first?.id
        }
    }
    
    /// 過去に変更したカテゴリー・支払方法を、記録済みのコピーへ反映する(アップデート後の初回だけ)
    private func syncRecordCopiesOnce() {
        let key = "didSyncRecordCopies"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        do {
            try RecordSyncService.syncAll(in: modelContext)
            try modelContext.save()
            UserDefaults.standard.set(true, forKey: key)   // 成功したときだけ記録する
        } catch {
            print("記録の同期に失敗しました: \(error)")
        }
    }
    
    private func applyUsualRecord(_ record: UsualRecord) {
        selectedUsualRecordID = record.id
        calc = AmountCalculator()
        priceTextField = String(record.amount)
        memoTextField = record.memo
        if let type = TransactionType(rawValue: record.typeRaw) {
            selectedTransactionType = type
        }
        // 削除済みのカテゴリー・支払方法は反映しない(現在の選択のまま)
        if let id = record.categoryID,
           categories.contains(where: { $0.id == id && $0.type == selectedTransactionType }) {
            selectedCategoryID = id
        }
        if let id = record.paymentMethodID, paymentMethod.contains(where: { $0.id == id }) {
            selectedPaymentMethodID = id
        }
    }
    
    /// レシート画像を読み取り、確認画面を開く(Homeにはまだ反映しない)
    private func readReceipt(_ image: UIImage) {
        Task {
            isReadingReceipt = true
            defer { isReadingReceipt = false }
            let lines = (try? await ReceiptTextRecognizer.recognize(image)) ?? []
            let result = ReceiptParser.parse(lines: lines)
            receiptConfirmation = ReceiptConfirmation(image: image, result: result)
        }
    }
    
    /// 確認画面で「確定」されたときに、入力欄へ反映する
    private func applyReceiptInput(_ input: ReceiptInput) {
        calc = AmountCalculator()          
        selectedTransactionType = input.type
        selectedDate = input.date
        priceTextField = input.amount.map(String.init) ?? ""
        memoTextField = input.memo
        pendingReceiptImage = input.image
    }
}

#Preview {
    Home()
}
