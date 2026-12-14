
import Foundation
import SwiftData
import Testing
@testable import MoneyManagementApp

@MainActor
struct PaymentMethodServiceTests {
    
    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }
    
    init() throws {
        let schema = Schema(versionedSchema: SchemaV2.self)
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,
            cloudKitDatabase: .none
        )
        container = try ModelContainer(for: schema, configurations: [configuration])
    }
    
    private func fetchPaymentMethods() throws -> [SchemaV1.PaymentMethod] {
        try context.fetch(FetchDescriptor<SchemaV1.PaymentMethod>())
    }
    
    /// テストで使う支払方法を登録する
    @discardableResult
    private func addSample(
        name: String = "現金",
        type: PaymentType = .cash,
        memo: String = ""
    ) throws -> SchemaV1.PaymentMethod {
        try PaymentMethodService.add(name: name, type: type, memo: memo, in: context)
    }
    
    // MARK: - 新規登録
    
    @Test("新規登録: 名前の前後の空白が消えている")
    func addTrimsName() throws {
        try addSample(name: " 　現金　 \n")
        
        let methods = try fetchPaymentMethods()
        #expect(methods.count == 1)
        #expect(methods.first?.name == "現金")
    }
    
    @Test("新規登録: 名前が空白だと登録されない", arguments: ["", " ", "　", " 　\t\n"])
    func addRejectsBlankName(name: String) throws {
        #expect(throws: PaymentMethodError.self) {
            try addSample(name: name)
        }
        #expect(try fetchPaymentMethods().isEmpty)
    }
    
    @Test("新規登録: 入力したメモが保存される")
    func addSavesMemo() throws {
        try addSample(memo: "メインカード")
        
        #expect(try fetchPaymentMethods().first?.memo == "メインカード")
    }
    
    @Test("新規登録: メモが未入力ならnilで保存される")
    func addSavesEmptyMemoAsNil() throws {
        try addSample(memo: "")
        
        let methods = try fetchPaymentMethods()
        #expect(methods.count == 1)
        #expect(methods.first?.memo == nil)
    }
    
    @Test("新規登録: メモが空白のみならnilで保存される", arguments: [" ", "　", " 　\t\n"])
    func addSavesBlankMemoAsNil(memo: String) throws {
        try addSample(memo: memo)
        
        let methods = try fetchPaymentMethods()
        #expect(methods.count == 1)
        #expect(methods.first?.memo == nil)
    }
    
    @Test("新規登録: 選択したタイプで保存される")
    func addSavesType() throws {
        for type in PaymentType.allCases {
            let method = try addSample(type: type)
            #expect(method.type == type)
        }
        #expect(try fetchPaymentMethods().count == PaymentType.allCases.count)
    }
    
    // MARK: - 上書き
    
    @Test("上書き: 名前の前後の空白が消えている")
    func updateTrimsName() throws {
        let method = try addSample()
        
        try PaymentMethodService.update(
            method, name: " 　PayPay　 \n", type: .cash, memo: "", in: context
        )
        
        let methods = try fetchPaymentMethods()
        #expect(methods.count == 1)
        #expect(methods.first?.name == "PayPay")
    }
    
    @Test("上書き: 名前が空白だと上書きされない", arguments: ["", " ", "　", " 　\t\n"])
    func updateRejectsBlankName(name: String) throws {
        let method = try addSample()
        
        #expect(throws: PaymentMethodError.self) {
            try PaymentMethodService.update(
                method, name: name, type: .cash, memo: "", in: context
            )
        }
        #expect(try fetchPaymentMethods().first?.name == "現金")
    }
    
    @Test("上書き: 入力したメモが保存される")
    func updateSavesMemo() throws {
        let method = try addSample()
        
        try PaymentMethodService.update(
            method, name: "現金", type: .cash, memo: "財布", in: context
        )
        
        #expect(try fetchPaymentMethods().first?.memo == "財布")
    }
    
    @Test("上書き: メモを空にするとnilで保存される")
    func updateSavesEmptyMemoAsNil() throws {
        let method = try addSample(memo: "財布")
        
        try PaymentMethodService.update(
            method, name: "現金", type: .cash, memo: "", in: context
        )
        
        #expect(try fetchPaymentMethods().first?.memo == nil)
    }
    
    @Test("上書き: メモが空白のみならnilで保存される", arguments: [" ", "　", " 　\t\n"])
    func updateSavesBlankMemoAsNil(memo: String) throws {
        let method = try addSample(memo: "財布")
        
        try PaymentMethodService.update(
            method, name: "現金", type: .cash, memo: memo, in: context
        )
        
        #expect(try fetchPaymentMethods().first?.memo == nil)
    }
    
    @Test("上書き: 選択したタイプで保存される")
    func updateSavesType() throws {
        let method = try addSample()
        
        for type in PaymentType.allCases {
            try PaymentMethodService.update(
                method, name: "現金", type: type, memo: "", in: context
            )
            #expect(try fetchPaymentMethods().first?.type == type)
        }
    }
    
    // MARK: - 削除
    
    @Test("削除: 選択した支払方法だけが削除される")
    func deleteRemovesSelectedPaymentMethod() throws {
        let target = try addSample(name: "現金")
        let other = try addSample(name: "PayPay", type: .qrCode)
        let targetID = target.id
        let otherID = other.id
        
        try PaymentMethodService.delete(ids: [targetID], in: context)
        
        let ids = try fetchPaymentMethods().map(\.id)
        #expect(ids == [otherID])
    }
}
