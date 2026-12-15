
import Foundation
import SwiftData
import Testing
@testable import MoneyManagementApp

// MARK: - テスト用の平日判定(指定した日を祝日にできる)

@MainActor
private struct FakeBusinessDays: BusinessDayChecking {
    var holidays: [Date] = []
    
    func isBusinessDay(_ date: Date, calendar: Calendar) -> Bool {
        if calendar.isDateInWeekend(date) { return false }
        return !holidays.contains { calendar.isDate($0, inSameDayAs: date) }
    }
}

private let testCalendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
    return calendar
}()

private func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
    testCalendar.date(from: DateComponents(year: year, month: month, day: day))!
}

// MARK: - 登録・上書き・削除

@MainActor
struct FixedCostRegistrationTests {
    
    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }
    private let category: SchemaV1.Category
    private let newCategory: SchemaV1.Category
    private let paymentMethod: SchemaV1.PaymentMethod
    private let newPaymentMethod: SchemaV1.PaymentMethod
    
    init() throws {
        let schema = Schema(versionedSchema: SchemaV2.self)
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,
            cloudKitDatabase: .none
        )
        container = try ModelContainer(for: schema, configurations: [configuration])
        
        category = SchemaV1.Category(name: "住居費", imageName: "house", colorHex: "#4DABF7")
        newCategory = SchemaV1.Category(name: "通信費", imageName: "iphone", colorHex: "#69DB7C")
        paymentMethod = SchemaV1.PaymentMethod(name: "現金", type: .cash)
        newPaymentMethod = SchemaV1.PaymentMethod(name: "メインカード", type: .creditCard)
        [category, newCategory].forEach { container.mainContext.insert($0) }
        [paymentMethod, newPaymentMethod].forEach { container.mainContext.insert($0) }
    }
    
    private func makeDraft() -> FixedCostDraft {
        var draft = FixedCostDraft()
        draft.title = "家賃"
        draft.amount = 68000
        draft.category = category
        draft.paymentMethod = paymentMethod
        return draft
    }
    
    /// 新規登録(overwrite が false)、または既存の固定費への上書き(true)を行う
    private func save(_ draft: FixedCostDraft, overwrite: Bool) throws -> FixedCost {
        let cost = FixedCost()
        if overwrite {
            var base = makeDraft()
            base.title = "元のタイトル"
            base.amount = 1
            base.category = newCategory
            base.paymentMethod = newPaymentMethod
            base.memo = "元のメモ"
            base.frequency = .weekly
            base.endDate = day(2030, 1, 1)
            cost.apply(base)
        }
        cost.apply(draft)
        context.insert(cost)
        try context.save()
        return cost
    }
    
    // MARK: タイトル
    
    @Test("タイトルの前後の空白が消えて保存される", arguments: [false, true])
    func trimsTitle(overwrite: Bool) throws {
        var draft = makeDraft()
        draft.title = " 　家賃　 \n"
        
        let cost = try save(draft, overwrite: overwrite)
        
        #expect(cost.title == "家賃")
    }
    
    @Test("タイトルが未入力だと保存できない", arguments: ["", " ", "　", " 　\t\n"])
    func rejectsBlankTitle(title: String) {
        var draft = makeDraft()
        draft.title = title
        
        #expect(!draft.isValid)
    }
    
    // MARK: 収支のタイプ・金額
    
    @Test("選択した収支のタイプで保存される", arguments: [false, true])
    func savesType(overwrite: Bool) throws {
        for type in TransactionType.allCases {
            var draft = makeDraft()
            draft.type = type
            
            let cost = try save(draft, overwrite: overwrite)
            
            #expect(cost.type == type)
        }
    }
    
    @Test("入力した金額が保存される", arguments: [false, true])
    func savesAmount(overwrite: Bool) throws {
        var draft = makeDraft()
        draft.amount = 68000
        
        let cost = try save(draft, overwrite: overwrite)
        
        #expect(cost.amount == 68000)
    }
    
    @Test("¥0でも保存できる", arguments: [false, true])
    func savesZeroAmount(overwrite: Bool) throws {
        var draft = makeDraft()
        draft.amount = 0
        #expect(draft.isValid)
        
        let cost = try save(draft, overwrite: overwrite)
        
        #expect(cost.amount == 0)
    }
    
    // MARK: カテゴリー・支払方法
    
    @Test("選択したカテゴリー・支払方法が保存される", arguments: [false, true])
    func savesCategoryAndPaymentMethod(overwrite: Bool) throws {
        var draft = makeDraft()
        draft.category = newCategory
        draft.paymentMethod = newPaymentMethod
        
        let cost = try save(draft, overwrite: overwrite)
        
        #expect(cost.categoryID == newCategory.id)
        #expect(cost.categoryName == "通信費")
        #expect(cost.categoryImageName == "iphone")
        #expect(cost.categoryColorHex == "#69DB7C")
        #expect(cost.paymentMethodID == newPaymentMethod.id)
        #expect(cost.paymentMethodName == "メインカード")
    }
    
    @Test("カテゴリーが未選択だと保存できない")
    func rejectsNilCategory() {
        var draft = makeDraft()
        draft.category = nil
        
        #expect(!draft.isValid)
    }
    
    @Test("支払方法が未選択だと保存できない")
    func rejectsNilPaymentMethod() {
        var draft = makeDraft()
        draft.paymentMethod = nil
        
        #expect(!draft.isValid)
    }
    
    // MARK: メモ
    
    @Test("入力したメモが保存される", arguments: [false, true])
    func savesMemo(overwrite: Bool) throws {
        var draft = makeDraft()
        draft.memo = "毎月の家賃"
        
        let cost = try save(draft, overwrite: overwrite)
        
        #expect(cost.memo == "毎月の家賃")
    }
    
    @Test("メモが未入力・空白のみなら空文字で保存される", arguments: ["", " ", "　", " 　\t\n"])
    func savesBlankMemoAsEmpty(memo: String) throws {
        for overwrite in [false, true] {
            var draft = makeDraft()
            draft.memo = memo
            
            let cost = try save(draft, overwrite: overwrite)
            
            #expect(cost.memo == "")
        }
    }
    
    // MARK: 頻度・開始日・終了日
    
    @Test("選択した頻度で保存される", arguments: [false, true])
    func savesFrequency(overwrite: Bool) throws {
        for frequency in FixedCostFrequency.allCases {
            var draft = makeDraft()
            draft.frequency = frequency
            draft.customInterval = 2
            draft.customUnit = .week
            
            let cost = try save(draft, overwrite: overwrite)
            
            #expect(cost.frequency == frequency)
            #expect(cost.customInterval == 2)
            #expect(cost.customUnit == .week)
        }
    }
    
    @Test("選択した開始日で保存される", arguments: [false, true])
    func savesStartDate(overwrite: Bool) throws {
        var draft = makeDraft()
        draft.startDate = day(2026, 12, 25)
        
        let cost = try save(draft, overwrite: overwrite)
        
        #expect(cost.startDate == day(2026, 12, 25))
    }
    
    @Test("終了日がnilでも保存できる", arguments: [false, true])
    func savesNilEndDate(overwrite: Bool) throws {
        var draft = makeDraft()
        draft.endDate = nil
        
        let cost = try save(draft, overwrite: overwrite)
        
        #expect(cost.endDate == nil)
    }
    
    @Test("選択した終了日で保存される", arguments: [false, true])
    func savesEndDate(overwrite: Bool) throws {
        var draft = makeDraft()
        draft.endDate = day(2027, 3, 31)
        
        let cost = try save(draft, overwrite: overwrite)
        
        #expect(cost.endDate == day(2027, 3, 31))
    }
    
    // MARK: 土日祝
    
    @Test("選択した土日祝の扱いで保存される", arguments: [false, true])
    func savesHolidayRule(overwrite: Bool) throws {
        for rule in HolidayRule.allCases {
            var draft = makeDraft()
            draft.holidayRule = rule
            
            let cost = try save(draft, overwrite: overwrite)
            
            #expect(cost.holidayRule == rule)
        }
    }
    
    @Test("土日に当たる日は、選択した扱いで記録日がずれる")
    func adjustsWeekend() {
        let saturday = day(2026, 12, 12)
        let businessDays = FakeBusinessDays()
        var draft = makeDraft()
        
        draft.holidayRule = .previousBusinessDay
        #expect(draft.adjusted(saturday, calendar: testCalendar, businessDays: businessDays) == day(2026, 12, 11))
        
        draft.holidayRule = .nextBusinessDay
        #expect(draft.adjusted(saturday, calendar: testCalendar, businessDays: businessDays) == day(2026, 12, 14))
        
        draft.holidayRule = .asIs
        #expect(draft.adjusted(saturday, calendar: testCalendar, businessDays: businessDays) == saturday)
    }
    
    @Test("祝日に当たる日は、選択した扱いで記録日がずれる")
    func adjustsHoliday() {
        let holiday = day(2026, 12, 16)   // 水曜日を祝日とする
        let businessDays = FakeBusinessDays(holidays: [holiday])
        var draft = makeDraft()
        
        draft.holidayRule = .previousBusinessDay
        #expect(draft.adjusted(holiday, calendar: testCalendar, businessDays: businessDays) == day(2026, 12, 15))
        
        draft.holidayRule = .nextBusinessDay
        #expect(draft.adjusted(holiday, calendar: testCalendar, businessDays: businessDays) == day(2026, 12, 17))
        
        draft.holidayRule = .asIs
        #expect(draft.adjusted(holiday, calendar: testCalendar, businessDays: businessDays) == holiday)
    }
    
    @Test("土日と祝日が続くときは、続く間をまたいでずれる")
    func adjustsAcrossConsecutiveHolidays() {
        // 土曜日 + 月曜日が祝日 → 後の平日は火曜日
        let businessDays = FakeBusinessDays(holidays: [day(2026, 12, 14)])
        var draft = makeDraft()
        draft.holidayRule = .nextBusinessDay
        
        #expect(draft.adjusted(day(2026, 12, 12), calendar: testCalendar, businessDays: businessDays) == day(2026, 12, 15))
    }
    
    // MARK: 削除
    
    @Test("削除した固定費だけが消える")
    func deletesFixedCost() throws {
        let target = try save(makeDraft(), overwrite: false)
        var otherDraft = makeDraft()
        otherDraft.title = "携帯電話"
        let other = try save(otherDraft, overwrite: false)
        let otherID = other.id
        
        context.delete(target)
        try context.save()
        
        let ids = try context.fetch(FetchDescriptor<FixedCost>()).map(\.id)
        #expect(ids == [otherID])
    }
}

// MARK: - 祝日の取得

/// 保存済みの祝日データ(UserDefaults)を使うため、1件ずつ実行する
@MainActor
@Suite(.serialized)
struct JapaneseHolidayTests {
    
    private let datesKey = "japaneseHolidayDates"
    
    @Test("土日祝を休日、それ以外を平日として取得できる")
    func readsHolidays() {
        let defaults = UserDefaults.standard
        let original = defaults.object(forKey: datesKey)
        defer { defaults.set(original, forKey: datesKey) }
        defaults.set([20261123], forKey: datesKey)   // 勤労感謝の日(月曜日)
        let businessDays = JapaneseBusinessDays()
        
        #expect(!businessDays.isBusinessDay(day(2026, 12, 12), calendar: testCalendar))   // 土曜日
        #expect(!businessDays.isBusinessDay(day(2026, 12, 13), calendar: testCalendar))   // 日曜日
        #expect(!businessDays.isBusinessDay(day(2026, 11, 23), calendar: testCalendar))   // 祝日
        #expect(businessDays.isBusinessDay(day(2026, 12, 15), calendar: testCalendar))    // 火曜日
        #expect(JapaneseHolidayCalendar.isHoliday(day(2026, 11, 23), calendar: testCalendar))
        #expect(!JapaneseHolidayCalendar.isHoliday(day(2026, 12, 15), calendar: testCalendar))
    }
}

// MARK: - 自動追加

@MainActor
struct FixedCostAutoRecordTests {
    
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
    
    @discardableResult
    private func addCost(
        frequency: FixedCostFrequency = .monthly,
        start: Date,
        registered: Date? = nil,
        end: Date? = nil,
        holidayRule: HolidayRule = .asIs,
        isEnabled: Bool = true,
        customInterval: Int = 3,
        customUnit: FixedCostCustomUnit = .month
    ) -> FixedCost {
        let cost = FixedCost()
        cost.title = "家賃"
        cost.type = .expense
        cost.amount = 68000
        cost.categoryID = UUID()
        cost.categoryName = "住居費"
        cost.categoryImageName = "house"
        cost.categoryColorHex = "#4DABF7"
        cost.paymentMethodID = UUID()
        cost.paymentMethodName = "現金"
        cost.memo = "毎月の家賃"
        cost.frequency = frequency
        cost.customInterval = customInterval
        cost.customUnit = customUnit
        cost.startDate = start
        cost.endDate = end
        cost.holidayRule = holidayRule
        cost.isEnabled = isEnabled
        cost.createdAt = registered ?? start
        context.insert(cost)
        return cost
    }
    
    @discardableResult
    private func record(now: Date) throws -> Int {
        try FixedCostService.recordDue(
            in: context, now: now, calendar: testCalendar, businessDays: FakeBusinessDays()
        )
    }
    
    private func recordedDates() throws -> [Date] {
        try context.fetch(FetchDescriptor<SchemaV2.Transaction>()).map(\.date).sorted()
    }
    
    // MARK: 記録される内容
    
    @Test("登録された日付に、固定費の内容で収支が記録される")
    func recordsOnDueDate() throws {
        let cost = addCost(start: day(2026, 12, 10), registered: day(2026, 12, 1))
        
        let count = try record(now: day(2026, 12, 10))
        
        #expect(count == 1)
        let transaction = try #require(try context.fetch(FetchDescriptor<SchemaV2.Transaction>()).first)
        #expect(transaction.date == day(2026, 12, 10))
        #expect(transaction.amount == 68000)
        #expect(transaction.type == .expense)
        #expect(transaction.memo == "毎月の家賃")
        #expect(transaction.categoryID == cost.categoryID)
        #expect(transaction.categoryName == "住居費")
        #expect(transaction.paymentMethodID == cost.paymentMethodID)
        #expect(transaction.paymentMethodName == "現金")
    }
    
    @Test("予定日の前は記録されない")
    func doesNotRecordBeforeDueDate() throws {
        addCost(start: day(2026, 12, 10), registered: day(2026, 12, 1))
        
        let count = try record(now: day(2026, 12, 9))
        
        #expect(count == 0)
        #expect(try recordedDates().isEmpty)
    }
    
    @Test("同じ回を二重に記録しない")
    func doesNotRecordTwice() throws {
        let cost = addCost(start: day(2026, 12, 10), registered: day(2026, 12, 1))
        
        try record(now: day(2026, 12, 10))
        let secondCount = try record(now: day(2026, 12, 12))
        
        #expect(secondCount == 0)
        #expect(try recordedDates() == [day(2026, 12, 10)])
        #expect(cost.lastRecordedDate == day(2026, 12, 10))
    }
    
    @Test("アプリを開かなかった間の分も、すべて記録される")
    func recordsMissedOccurrences() throws {
        addCost(start: day(2026, 9, 10), registered: day(2026, 9, 1))
        
        try record(now: day(2026, 12, 15))
        
        #expect(try recordedDates() == [
            day(2026, 9, 10), day(2026, 10, 10), day(2026, 11, 10), day(2026, 12, 10)
        ])
    }
    
    @Test("固定費を登録した日より前の分は記録されない")
    func doesNotRecordBeforeRegistered() throws {
        addCost(start: day(2026, 9, 10), registered: day(2026, 11, 20))
        
        try record(now: day(2026, 12, 15))
        
        #expect(try recordedDates() == [day(2026, 12, 10)])
    }
    
    @Test("終了日を過ぎた分は記録されない")
    func doesNotRecordAfterEndDate() throws {
        addCost(start: day(2026, 9, 10), registered: day(2026, 9, 1), end: day(2026, 11, 30))
        
        try record(now: day(2026, 12, 15))
        
        #expect(try recordedDates() == [day(2026, 9, 10), day(2026, 10, 10), day(2026, 11, 10)])
    }
    
    @Test("無効の固定費は記録されない")
    func doesNotRecordDisabled() throws {
        addCost(start: day(2026, 12, 10), registered: day(2026, 12, 1), isEnabled: false)
        
        let count = try record(now: day(2026, 12, 15))
        
        #expect(count == 0)
    }
    
    // MARK: 頻度
    
    @Test("毎日")
    func recordsDaily() throws {
        addCost(frequency: .daily, start: day(2026, 12, 13))
        try record(now: day(2026, 12, 15))
        #expect(try recordedDates() == [day(2026, 12, 13), day(2026, 12, 14), day(2026, 12, 15)])
    }
    
    @Test("毎週")
    func recordsWeekly() throws {
        addCost(frequency: .weekly, start: day(2026, 12, 1))
        try record(now: day(2026, 12, 15))
        #expect(try recordedDates() == [day(2026, 12, 1), day(2026, 12, 8), day(2026, 12, 15)])
    }
    
    @Test("隔週")
    func recordsBiweekly() throws {
        addCost(frequency: .biweekly, start: day(2026, 12, 1))
        try record(now: day(2026, 12, 15))
        #expect(try recordedDates() == [day(2026, 12, 1), day(2026, 12, 15)])
    }
    
    @Test("毎年")
    func recordsYearly() throws {
        addCost(frequency: .yearly, start: day(2025, 12, 15))
        try record(now: day(2026, 12, 15))
        #expect(try recordedDates() == [day(2025, 12, 15), day(2026, 12, 15)])
    }
    
    @Test("1度のみ")
    func recordsOnce() throws {
        addCost(frequency: .once, start: day(2026, 12, 10), registered: day(2026, 12, 1))
        try record(now: day(2026, 12, 15))
        try record(now: day(2027, 6, 1))
        #expect(try recordedDates() == [day(2026, 12, 10)])
    }
    
    @Test("カスタム(3か月ごと)")
    func recordsCustomMonths() throws {
        addCost(frequency: .custom, start: day(2026, 6, 10), customInterval: 3, customUnit: .month)
        try record(now: day(2026, 12, 15))
        #expect(try recordedDates() == [day(2026, 6, 10), day(2026, 9, 10), day(2026, 12, 10)])
    }
    
    @Test("カスタム(10日ごと)")
    func recordsCustomDays() throws {
        addCost(frequency: .custom, start: day(2026, 12, 1), customInterval: 10, customUnit: .day)
        try record(now: day(2026, 12, 15))
        #expect(try recordedDates() == [day(2026, 12, 1), day(2026, 12, 11)])
    }
    
    @Test("毎月31日は、31日がない月の末日に記録される")
    func recordsMonthEnd() throws {
        addCost(start: day(2026, 1, 31))
        try record(now: day(2026, 3, 1))
        #expect(try recordedDates() == [day(2026, 1, 31), day(2026, 2, 28)])
    }
    
    // MARK: 土日祝
    
    @Test("土日に当たる場合、前の平日に記録される")
    func recordsOnPreviousBusinessDay() throws {
        let cost = addCost(start: day(2026, 12, 12), holidayRule: .previousBusinessDay)
        
        try record(now: day(2026, 12, 15))
        
        #expect(try recordedDates() == [day(2026, 12, 11)])
        #expect(cost.lastRecordedDate == day(2026, 12, 12))
    }
    
    @Test("土日に当たる場合、後の平日に記録される")
    func recordsOnNextBusinessDay() throws {
        addCost(start: day(2026, 12, 12), holidayRule: .nextBusinessDay)
        
        try record(now: day(2026, 12, 13))
        #expect(try recordedDates().isEmpty)   // 記録する月曜日になっていない
        
        try record(now: day(2026, 12, 14))
        #expect(try recordedDates() == [day(2026, 12, 14)])
    }
    
    @Test("土日に当たる場合、何もしないを選ぶと予定日のまま記録される")
    func recordsAsIs() throws {
        addCost(start: day(2026, 12, 12), holidayRule: .asIs)
        
        try record(now: day(2026, 12, 15))
        
        #expect(try recordedDates() == [day(2026, 12, 12)])
    }
}
