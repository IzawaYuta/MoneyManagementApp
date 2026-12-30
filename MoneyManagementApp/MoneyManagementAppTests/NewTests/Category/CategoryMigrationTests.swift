
import Foundation
import SwiftData
import Testing
@testable import MoneyManagementApp

@MainActor
struct CategoryMigrationTests {
    
    private func makeContainer(
        _ version: any VersionedSchema.Type,
        url: URL,
        plan: (any SchemaMigrationPlan.Type)? = nil
    ) throws -> ModelContainer {
        let schema = Schema(versionedSchema: version)
        let configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        return try ModelContainer(for: schema, migrationPlan: plan, configurations: [configuration])
    }
    
    @Test("V2からV3へ移行すると、既存のカテゴリーは支出になる")
    func migratesToExpense() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("test.store")
        
        // V2でデータを作る
        do {
            let container = try makeContainer(SchemaV2.self, url: url)
            container.mainContext.insert(
                SchemaV1.Category(name: "食費", imageName: "fork.knife", colorHex: "#FF6B6B")
            )
            try container.mainContext.save()
        }
        
        // 同じ保存先をV3で開く
        let container = try makeContainer(SchemaV3.self, url: url, plan: MigrationPlan.self)
        let categories = try container.mainContext.fetch(FetchDescriptor<SchemaV3.Category>())
        
        #expect(categories.map(\.name) == ["食費"])
        #expect(categories.first?.type == .expense)
    }
}
