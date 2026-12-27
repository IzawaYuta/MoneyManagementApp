
import Foundation
import SwiftData

// ============================================================
// マイグレーションプラン
// バージョンが1つだけなので、移行ステージは無し。
// ============================================================
typealias Category = SchemaV3.Category
typealias PaymentMethod = SchemaV1.PaymentMethod
typealias Transaction = SchemaV2.Transaction
typealias Budget = SchemaV2.Budget
typealias UsualRecord = SchemaV2.UsualRecord
typealias FixedCost = SchemaV2.FixedCost

enum MigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self, SchemaV2.self, SchemaV3.self] }
    static var stages: [MigrationStage] {
        [.lightweight(fromVersion: SchemaV1.self, toVersion: SchemaV2.self),
         .lightweight(fromVersion: SchemaV2.self, toVersion: SchemaV3.self)]
    }
}
