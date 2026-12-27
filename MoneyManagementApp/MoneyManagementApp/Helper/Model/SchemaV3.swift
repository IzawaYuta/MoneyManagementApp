
import Foundation
import SwiftData

enum SchemaV3: VersionedSchema {
    static let versionIdentifier = Schema.Version(3, 0, 0)
    
    static var models: [any PersistentModel.Type] {
        [Category.self, SchemaV1.PaymentMethod.self,
         SchemaV2.Transaction.self, SchemaV2.Budget.self,
         SchemaV2.UsualRecord.self, SchemaV2.FixedCost.self]
    }
    
    @Model final class Category {
        var id: UUID = UUID()
        var name: String
        var imageName: String
        var colorHex: String
        var sortIndex: Int = 0
        /// 収支の区分(既存のカテゴリーは移行時に支出になる)
        var typeRaw: String = TransactionType.expense.rawValue
        
        var type: TransactionType {
            get { TransactionType(rawValue: typeRaw) ?? .expense }
            set { typeRaw = newValue.rawValue }
        }
        
        init(name: String, imageName: String, colorHex: String, sortIndex: Int = 0,
             type: TransactionType = .expense) {
            self.name = name
            self.imageName = imageName
            self.colorHex = colorHex
            self.sortIndex = sortIndex
            self.typeRaw = type.rawValue
        }
    }
}
