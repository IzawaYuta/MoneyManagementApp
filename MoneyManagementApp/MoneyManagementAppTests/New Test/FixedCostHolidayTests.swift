
import Foundation
import Testing
@testable import MoneyManagementApp

@MainActor
struct FixedCostHolidayTests {

    // MARK: - テスト用カレンダー

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "ja_JP")
        calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        return calendar
    }

    private var businessDays: JapaneseBusinessDays {
        JapaneseBusinessDays()
    }

    /// 年月日からDateを生成
    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(
            from: DateComponents(
                year: year,
                month: month,
                day: day
            )
        )!
    }

    /// テスト用の祝日データを一時的に保存
    private func withStoredHolidays(
        _ dates: [Int],
        test: () -> Void
    ) {
        let defaults = UserDefaults.standard
        let key = "japaneseHolidayDates"
        let originalValue = defaults.object(forKey: key)

        defaults.set(dates, forKey: key)

        defer {
            if let originalValue {
                defaults.set(originalValue, forKey: key)
            } else {
                defaults.removeObject(forKey: key)
            }
        }

        test()
    }

    // MARK: - 土日祝の判定

    @Test("土曜日は休日と判定される")
    func saturdayIsNotBusinessDay() {
        let saturday = date(2027, 1, 9)

        #expect(
            businessDays.isBusinessDay(
                saturday,
                calendar: calendar
            ) == false
        )
    }

    @Test("日曜日は休日と判定される")
    func sundayIsNotBusinessDay() {
        let sunday = date(2027, 1, 10)

        #expect(
            businessDays.isBusinessDay(
                sunday,
                calendar: calendar
            ) == false
        )
    }

    @Test("平日の祝日は休日と判定される")
    func publicHolidayIsNotBusinessDay() {
        // 2027年1月11日：成人の日（月曜日）
        withStoredHolidays([20270111]) {
            let holiday = date(2027, 1, 11)

            #expect(
                businessDays.isBusinessDay(
                    holiday,
                    calendar: calendar
                ) == false
            )
        }
    }

    @Test("通常の平日は営業日と判定される")
    func weekdayIsBusinessDay() {
        let friday = date(2027, 1, 8)

        withStoredHolidays([20270111]) {
            #expect(
                businessDays.isBusinessDay(
                    friday,
                    calendar: calendar
                ) == true
            )
        }
    }

    // MARK: - 前の平日への調整

    @Test("土曜日は前の平日に移動する")
    func previousBusinessDayFromSaturday() {
        var draft = FixedCostDraft()
        draft.holidayRule = .previousBusinessDay

        let saturday = date(2027, 1, 9)
        let expected = date(2027, 1, 8)

        let result = draft.adjusted(
            saturday,
            calendar: calendar,
            businessDays: businessDays
        )

        #expect(calendar.isDate(result, inSameDayAs: expected))
    }

    @Test("日曜日は前の平日に移動する")
    func previousBusinessDayFromSunday() {
        var draft = FixedCostDraft()
        draft.holidayRule = .previousBusinessDay

        let sunday = date(2027, 1, 10)
        let expected = date(2027, 1, 8)

        let result = draft.adjusted(
            sunday,
            calendar: calendar,
            businessDays: businessDays
        )

        #expect(calendar.isDate(result, inSameDayAs: expected))
    }

    @Test("祝日は前の平日に移動する")
    func previousBusinessDayFromHoliday() {
        withStoredHolidays([20270111]) {
            var draft = FixedCostDraft()
            draft.holidayRule = .previousBusinessDay

            let holiday = date(2027, 1, 11)
            let expected = date(2027, 1, 8)

            let result = draft.adjusted(
                holiday,
                calendar: calendar,
                businessDays: businessDays
            )

            #expect(calendar.isDate(result, inSameDayAs: expected))
        }
    }

    // MARK: - 後の平日への調整

    @Test("土曜日は後の平日に移動する")
    func nextBusinessDayFromSaturday() {
        withStoredHolidays([20270111]) {
            var draft = FixedCostDraft()
            draft.holidayRule = .nextBusinessDay
            
            let saturday = date(2027, 1, 9)
            let expected = date(2027, 1, 12)
            
            let result = draft.adjusted(
                saturday,
                calendar: calendar,
                businessDays: businessDays
            )
            
            #expect(calendar.isDate(result, inSameDayAs: expected))
        }
    }
    
    @Test("日曜日は後の平日に移動する")
    func nextBusinessDayFromSunday() {
        withStoredHolidays([20270111]) {
            var draft = FixedCostDraft()
            draft.holidayRule = .nextBusinessDay
            
            let sunday = date(2027, 1, 10)
            let expected = date(2027, 1, 12)
            
            let result = draft.adjusted(
                sunday,
                calendar: calendar,
                businessDays: businessDays
            )
            
            #expect(calendar.isDate(result, inSameDayAs: expected))
        }
    }
    
    @Test("祝日は後の平日に移動する")
    func nextBusinessDayFromHoliday() {
        withStoredHolidays([20270111]) {
            var draft = FixedCostDraft()
            draft.holidayRule = .nextBusinessDay

            let holiday = date(2027, 1, 11)
            let expected = date(2027, 1, 12)

            let result = draft.adjusted(
                holiday,
                calendar: calendar,
                businessDays: businessDays
            )

            #expect(calendar.isDate(result, inSameDayAs: expected))
        }
    }

    // MARK: - 連続する休日

    @Test("土日祝が連続する場合は前の営業日まで移動する")
    func previousBusinessDaySkipsConsecutiveHolidays() {
        withStoredHolidays([20270111]) {
            var draft = FixedCostDraft()
            draft.holidayRule = .previousBusinessDay

            // 1月9日（土）・10日（日）・11日（祝）
            let holiday = date(2027, 1, 11)
            let expected = date(2027, 1, 8)

            let result = draft.adjusted(
                holiday,
                calendar: calendar,
                businessDays: businessDays
            )

            #expect(calendar.isDate(result, inSameDayAs: expected))
        }
    }

    @Test("土日祝が連続する場合は後の営業日まで移動する")
    func nextBusinessDaySkipsConsecutiveHolidays() {
        withStoredHolidays([20270111]) {
            var draft = FixedCostDraft()
            draft.holidayRule = .nextBusinessDay

            let saturday = date(2027, 1, 9)
            let expected = date(2027, 1, 12)

            let result = draft.adjusted(
                saturday,
                calendar: calendar,
                businessDays: businessDays
            )

            #expect(calendar.isDate(result, inSameDayAs: expected))
        }
    }

    // MARK: - 調整なし

    @Test("何もしない場合は休日でも日付を変更しない")
    func asIsKeepsOriginalDate() {
        withStoredHolidays([20270111]) {
            var draft = FixedCostDraft()
            draft.holidayRule = .asIs

            let holiday = date(2027, 1, 11)

            let result = draft.adjusted(
                holiday,
                calendar: calendar,
                businessDays: businessDays
            )

            #expect(calendar.isDate(result, inSameDayAs: holiday))
        }
    }

    @Test("通常の平日は前の平日設定でも移動しない")
    func weekdayDoesNotMoveWithPreviousRule() {
        var draft = FixedCostDraft()
        draft.holidayRule = .previousBusinessDay

        let friday = date(2027, 1, 8)

        let result = draft.adjusted(
            friday,
            calendar: calendar,
            businessDays: businessDays
        )

        #expect(calendar.isDate(result, inSameDayAs: friday))
    }

    @Test("通常の平日は後の平日設定でも移動しない")
    func weekdayDoesNotMoveWithNextRule() {
        var draft = FixedCostDraft()
        draft.holidayRule = .nextBusinessDay

        let friday = date(2027, 1, 8)

        let result = draft.adjusted(
            friday,
            calendar: calendar,
            businessDays: businessDays
        )

        #expect(calendar.isDate(result, inSameDayAs: friday))
    }
}
