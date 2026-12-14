
import Foundation

// MARK: - 日本の祝日カレンダー

enum JapaneseHolidayCalendar {

    private static let csvURL = URL(
        string: "https://www8.cao.go.jp/chosei/shukujitsu/syukujitsu.csv"
    )!

    private static let datesKey = "japaneseHolidayDates"
    private static let updatedAtKey = "japaneseHolidayUpdatedAt"

    /// CSVに登録された祝日・休日の日付を取得
    static func isHoliday(_ date: Date, calendar: Calendar) -> Bool {
        let components = calendar.dateComponents(
            [.year, .month, .day],
            from: date
        )

        guard
            let year = components.year,
            let month = components.month,
            let day = components.day
        else {
            return false
        }

        let key = year * 10000 + month * 100 + day

        let storedDates = UserDefaults.standard.array(
            forKey: datesKey
        ) as? [Int] ?? []

        return Set(storedDates).contains(key)
    }

    /// CSVを取得して端末内の祝日データを更新
    /// 1日1回更新し、オフライン時は保存済みデータを維持する
    static func refreshIfNeeded(now: Date = .now) async {

        let defaults = UserDefaults.standard

        let savedDates = defaults.array(
            forKey: datesKey
        ) as? [Int] ?? []

        let lastUpdated = defaults.object(
            forKey: updatedAtKey
        ) as? Date

        // データが存在し、今日すでに更新済みなら取得しない
        if !savedDates.isEmpty,
           let lastUpdated,
           Calendar.current.isDate(lastUpdated, inSameDayAs: now) {
            return
        }

        do {
            var request = URLRequest(url: csvURL)
            request.cachePolicy = .reloadIgnoringLocalCacheData
            request.timeoutInterval = 15

            let (data, response) = try await URLSession.shared.data(
                for: request
            )

            guard
                let httpResponse = response as? HTTPURLResponse,
                (200..<300).contains(httpResponse.statusCode)
            else {
                return
            }

            // 内閣府CSVはShift_JIS
            guard let csv = String(
                data: data,
                encoding: .shiftJIS
            ) ?? String(data: data, encoding: .utf8) else {
                return
            }

            let dates = parseCSV(csv)

            // 不正なデータで既存データを上書きしない
            guard !dates.isEmpty else {
                return
            }

            defaults.set(
                dates.sorted(),
                forKey: datesKey
            )

            defaults.set(
                now,
                forKey: updatedAtKey
            )

        } catch {
            // 通信失敗時は保存済みデータをそのまま利用する
            print("祝日CSVの取得に失敗しました: \(error)")
        }
    }

    /// CSVから日付を抽出
    private static func parseCSV(_ csv: String) -> [Int] {

        var dates: Set<Int> = []

        let lines = csv.components(separatedBy: .newlines)

        // 1行目はヘッダーなので除外
        for line in lines.dropFirst() {

            let columns = line
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .split(separator: ",", maxSplits: 1)

            guard let dateText = columns.first else {
                continue
            }

            let parts = dateText.split(separator: "/")

            guard
                parts.count == 3,
                let year = Int(parts[0]),
                let month = Int(parts[1]),
                let day = Int(parts[2]),
                (1...12).contains(month)
            else {
                continue
            }

            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!

            var components = DateComponents()
            components.year = year
            components.month = month
            components.day = 1

            guard
                let firstOfMonth = calendar.date(from: components),
                let dayRange = calendar.range(
                    of: .day,
                    in: .month,
                    for: firstOfMonth
                ),
                dayRange.contains(day)
            else {
                continue
            }

            dates.insert(year * 10000 + month * 100 + day)
        }

        return Array(dates)
    }
}

// MARK: - 土日祝の判定

@MainActor
struct JapaneseBusinessDays: BusinessDayChecking {

    func isBusinessDay(_ date: Date, calendar: Calendar) -> Bool {

        // 土日は休日
        guard !calendar.isDateInWeekend(date) else {
            return false
        }

        // 内閣府CSVに登録された祝日・休日も休日
        guard !JapaneseHolidayCalendar.isHoliday(
            date,
            calendar: calendar
        ) else {
            return false
        }

        return true
    }
}
