
import SwiftUI
import SwiftData

// MARK: - いつもの収支一覧シート
/// 行をタップすると入力欄に反映して閉じる。左スワイプで削除。
struct UsualRecordCardSheet: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var showUsualRecordEditView: Bool = false
    @State private var editingRecord: UsualRecord?
    @State private var deletingRecord: UsualRecord?
    @State private var showDeleteAlert = false
    
    let records: [UsualRecord]
    let onApply: (UsualRecord) -> Void
    let onDelete: (UsualRecord) -> Void
    
    var body: some View {
        NavigationStack {
            List {
                if records.isEmpty {
                    ContentUnavailableView {
                        Label("", systemImage: "")
                    } description: {
                        Text("いつもの収支がありません")
                    } actions: {
                        Button(action: {
                            showUsualRecordEditView.toggle()
                        }) {
                            HStack(spacing: 3) {
                                Image(systemName: "plus")
                                Text("登録する")
                            }
                            .padding(10)
                            .tint(.blue)
                        }
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.blue.opacity(0.2))
                        )
                    }
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(records) { item in
                        Section {
                            Button {
                                onApply(item)
                                dismiss()
                            } label: {
                                UsualRecordRow(record: item)
                            }
                            .buttonStyle(.plain)
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button("削除") {
                                    deletingRecord = item
                                    showDeleteAlert = true
                                }
                                .tint(.red)
                                
                                Button("編集") {
                                    editingRecord = item
                                }
                                .tint(.blue)
                            }
                        }
                    }
                }
            }
            .navigationTitle("いつもの収支")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("閉じる") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: {
                        showUsualRecordEditView.toggle()
                    }) {
                        Text("登録")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(.black)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("home.usualRegisterButton")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $showUsualRecordEditView) {
            UsualRecordEditView()
        }
        .sheet(item: $editingRecord) { record in
            UsualRecordEditView(record: record)
        }
        .alert("削除しますか?", isPresented: $showDeleteAlert, presenting: deletingRecord) { record in
            Button("削除", role: .destructive) {
                onDelete(record)
            }
            Button("キャンセル", role: .cancel) {}
        } message: { record in
            Text("「\(record.title)」を削除します。")
        }
    }
}

#Preview {
    UsualRecordCardSheet(
        records: [],
        onApply: { _ in },
        onDelete: { _ in }
    )
    .modelContainer(
        for: [Category.self, PaymentMethod.self, UsualRecord.self],
        inMemory: true
    )
}

#Preview("ダミー") {
    let container = try! ModelContainer(
        for: Category.self, PaymentMethod.self, UsualRecord.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    
    let lunch = UsualRecord(
        title: "ランチ",
        amount: 800,
        typeRaw: TransactionType.expense.rawValue,
        memo: "会社の近く"
    )
    lunch.categoryName = "食費"
    lunch.categoryImageName = "fork.knife"
    lunch.categoryColorHex = "#FF6B6B"
    lunch.paymentMethodName = "現金"
    
    let salary = UsualRecord(
        title: "給料",
        amount: 250000,
        typeRaw: TransactionType.income.rawValue,
        memo: ""
    )
    salary.categoryName = "給与"
    salary.categoryImageName = "yensign.circle"
    salary.categoryColorHex = "#4ECDC4"
    salary.paymentMethodName = "銀行振込"
    
    container.mainContext.insert(lunch)
    container.mainContext.insert(salary)
    
    return UsualRecordCardSheet(
        records: [lunch, salary],
        onApply: { _ in },
        onDelete: { _ in }
    )
    .modelContainer(container)
}
