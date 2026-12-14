
import SwiftUI
import SwiftData

// MARK: - いつもの収支 入力・編集画面
/// `record` が nil なら新規登録、渡されていれば編集。保存時に modelContext へ反映する。
struct UsualRecordEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @FocusState private var titleFocus: Bool
    
    @Query(sort: \Category.sortIndex) private var categories: [Category]
    @Query(sort: \PaymentMethod.sortIndex) private var paymentMethods: [PaymentMethod]
    
    @State var selectedCategoryID: UUID?
    @State var selectedPaymentMethodID: UUID?
    
    let record: UsualRecord?
    
    @State private var type: TransactionType
    @State private var title: String
    @State private var amountText: String
    @State private var memo: String
    @State private var categoryID: UUID?
    @State private var paymentMethodID: UUID?
    
    @State private var showCategorySelection = false
    @State private var showPaymentMethod = false
    
    init(record: UsualRecord? = nil) {
        self.record = record
        _type = State(initialValue: TransactionType(rawValue: record?.typeRaw ?? "") ?? .expense)
        _title = State(initialValue: record?.title ?? "")
        _amountText = State(initialValue: record.map { String($0.amount) } ?? "")
        _memo = State(initialValue: record?.memo ?? "")
        _categoryID = State(initialValue: record?.categoryID)
        _paymentMethodID = State(initialValue: record?.paymentMethodID)
    }
    
    private var selectedCategory: Category? {
        categories.first { $0.id == categoryID }
    }
    
    private var selectedPaymentMethod: PaymentMethod? {
        paymentMethods.first { $0.id == paymentMethodID }
    }
    
    private var canSave: Bool {
        (Int(amountText) ?? 0) > 0
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section("内容") {
                    TextField("タイトル", text: $title)
                        .focused($titleFocus)
                        .accessibilityIdentifier("usualEdit.titleField")
                }
                
                Section {
                    Picker("収支", selection: $type) {
                        Text("収入").tag(TransactionType.income)
                        Text("支出").tag(TransactionType.expense)
                    }
                    .pickerStyle(.menu)
                    
                    HStack {
                        Text("金額")
                        Spacer()
                        HStack(spacing: 2) {
                            Text("¥")
                            TextField("0", text: $amountText)
                                .keyboardType(.numberPad)
                                .multilineTextAlignment(.trailing)
                                .fixedSize()
                                .onChange(of: amountText) {
                                    let filtered = amountText.filter(\.isNumber)
                                    if filtered != amountText { amountText = filtered }
                                }
                                .accessibilityIdentifier("usualEdit.amountField")
                        }
                    }
                }
                
                Section {
                    LabeledContent("カテゴリー") {
                        Button(action: {
                            showCategorySelection = true
                        }) {
                            Text(selectedCategory?.name ?? "選択してください")
                                .foregroundStyle(Color.black)
                        }
                    }
                    
                    LabeledContent("支払方法") {
                        Button(action: {
                            showPaymentMethod = true
                        }) {
                            Text(selectedPaymentMethod?.name ?? "選択してください")
                                .foregroundStyle(Color.black)
                        }
                    }
                }
                
                TextField("メモ", text: $memo)
                    .accessibilityIdentifier("usualEdit.memoField")
            }
            .navigationTitle(record == nil ? "いつもの収支を登録" : "いつもの収支を編集")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { titleFocus = true }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(!canSave)
                        .accessibilityIdentifier("usualEdit.saveButton")
                }
            }
            .fullScreenCover(isPresented: $showCategorySelection) {
                CategorySelectionView(selectedCategoryID: $categoryID)
                    .interactiveDismissDisabled(true)
            }
            .fullScreenCover(isPresented: $showPaymentMethod) {
                PaymentMethodView(selectedPaymentMethodID: $paymentMethodID)
            }
            .onAppear {
                // 新規のときだけ、先頭のカテゴリー・支払方法を初期選択にする
                if categoryID == nil { categoryID = categories.first?.id }
                if paymentMethodID == nil { paymentMethodID = paymentMethods.first?.id }
            }
        }
    }
    
    private func save() {
        let trimmedTitle = title.trimmingCharacters(in: .whitespaces)
        let resolvedTitle = !trimmedTitle.isEmpty
            ? trimmedTitle
            : (!memo.isEmpty ? memo : (selectedCategory?.name ?? "いつもの"))
        
        let target = record ?? UsualRecord(
            title: resolvedTitle,
            amount: Int(amountText) ?? 0,
            typeRaw: type.rawValue,
            memo: memo
        )
        
        target.title = resolvedTitle
        target.amount = Int(amountText) ?? 0
        target.typeRaw = type.rawValue
        target.memo = memo
        target.categoryID = selectedCategory?.id
        target.categoryName = selectedCategory?.name
        target.categoryImageName = selectedCategory?.imageName
        target.categoryColorHex = selectedCategory?.colorHex
        target.paymentMethodID = selectedPaymentMethod?.id
        target.paymentMethodName = selectedPaymentMethod?.name
        
        if record == nil {
            modelContext.insert(target)
        }
        dismiss()
    }
}

#Preview {
    UsualRecordEditView()
        .modelContainer(
            for: [Category.self, PaymentMethod.self, UsualRecord.self],
            inMemory: true
        )
}
