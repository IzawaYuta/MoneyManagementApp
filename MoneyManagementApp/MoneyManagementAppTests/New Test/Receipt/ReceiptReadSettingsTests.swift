
import Testing
import Foundation
@testable import MoneyManagementApp

// 「自動で読み取る項目」の設定(ReceiptReadSettings)のテスト。
// UserDefaults.standard を書き換えるので、1つずつ順番に実行する(.serialized)。
// 各テストの前後で、この設定のキーを消して、元の状態に戻す。

@MainActor
@Suite(.serialized)
struct ReceiptReadSettingsTests {

    private let keys = [
        ReceiptReadSettings.dateKey,
        ReceiptReadSettings.amountKey,
        ReceiptReadSettings.memoKey
    ]

    private func resetKeys() {
        for key in keys {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    @Test("保存がないときは、3つとも「読み取る」(オン)")
    func defaultsAreOn() {
        resetKeys()
        defer { resetKeys() }

        #expect(ReceiptReadSettings.isOn(ReceiptReadSettings.dateKey))
        #expect(ReceiptReadSettings.isOn(ReceiptReadSettings.amountKey))
        #expect(ReceiptReadSettings.isOn(ReceiptReadSettings.memoKey))
    }

    @Test("オフにして保存した項目は、「読み取らない」になる")
    func savedOffIsOff() {
        resetKeys()
        defer { resetKeys() }

        UserDefaults.standard.set(false, forKey: ReceiptReadSettings.dateKey)

        #expect(!ReceiptReadSettings.isOn(ReceiptReadSettings.dateKey))
    }

    @Test("1つの項目をオフにしても、ほかの項目はオンのまま")
    func offIsPerItem() {
        resetKeys()
        defer { resetKeys() }

        UserDefaults.standard.set(false, forKey: ReceiptReadSettings.amountKey)

        #expect(ReceiptReadSettings.isOn(ReceiptReadSettings.dateKey))
        #expect(!ReceiptReadSettings.isOn(ReceiptReadSettings.amountKey))
        #expect(ReceiptReadSettings.isOn(ReceiptReadSettings.memoKey))
    }

    @Test("オンにして保存した項目は、「読み取る」になる")
    func savedOnIsOn() {
        resetKeys()
        defer { resetKeys() }

        UserDefaults.standard.set(false, forKey: ReceiptReadSettings.memoKey)
        UserDefaults.standard.set(true, forKey: ReceiptReadSettings.memoKey)

        #expect(ReceiptReadSettings.isOn(ReceiptReadSettings.memoKey))
    }

    @Test("3つのキーは、すべて違う名前")
    func keysAreDistinct() {
        #expect(Set(keys).count == 3)
    }
}
