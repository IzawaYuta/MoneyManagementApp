
import SwiftUI

// MARK: - 設定の保存先
// オン = 自動で読み取る(初期値) / オフ = 読み取らず、Homeで入力済みの内容のままにする

enum ReceiptReadSettings {
    static let dateKey = "receiptAutoReadDate"
    static let amountKey = "receiptAutoReadAmount"
    static let memoKey = "receiptAutoReadMemo"

    /// 保存がまだないときはオン(読み取る)
    static func isOn(_ key: String) -> Bool {
        UserDefaults.standard.object(forKey: key) as? Bool ?? true
    }
}

// MARK: - 設定のシート

struct ReceiptReadSettingsView: View {

    @Environment(\.dismiss) private var dismiss

    @AppStorage(ReceiptReadSettings.dateKey) private var autoReadDate = true
    @AppStorage(ReceiptReadSettings.amountKey) private var autoReadAmount = true
    @AppStorage(ReceiptReadSettings.memoKey) private var autoReadMemo = true

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("日付", isOn: $autoReadDate)
                    Toggle("金額", isOn: $autoReadAmount)
                    Toggle("メモ", isOn: $autoReadMemo)
                } header: {
                    Text("自動で読み取る項目")
                } footer: {
                    Text("オフにした項目は、レシートから読み取られなくなります。")
                }
            }
            .navigationTitle("読み取りの設定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完了") { dismiss() }
                }
            }
        }
    }
}

#Preview {
    ReceiptReadSettingsView()
}
