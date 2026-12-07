
import Testing
import Foundation
@testable import MoneyManagementApp

@MainActor
struct ReceiptParserTests {

    // MARK: - Helper

    private func parse(_ lines: [String]) -> ReceiptResult {
        ReceiptParser.parse(lines: lines)
    }

    /// 日付を [年, 月, 日] にする(比較しやすくするため)
    private func ymd(_ date: Date?) -> [Int]? {
        guard let date else { return nil }
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        guard let y = c.year, let m = c.month, let d = c.day else { return nil }
        return [y, m, d]
    }

    // MARK: - 日付

    @Test("スラッシュ区切りの日付を読み取れる")
    func dateWithSlash() {
        #expect(ymd(parse(["2026/11/27 12:34"]).date) == [2026, 11, 27])
    }

    @Test("「年月日」の日付を読み取れる")
    func dateWithKanji() {
        #expect(ymd(parse(["2026年11月27日"]).date) == [2026, 11, 27])
    }

    @Test("ハイフン区切りの日付を読み取れる")
    func dateWithHyphen() {
        #expect(ymd(parse(["2026-11-27"]).date) == [2026, 11, 27])
    }

    @Test("ドット区切りの日付を読み取れる")
    func dateWithDot() {
        #expect(ymd(parse(["2026.11.27"]).date) == [2026, 11, 27])
    }

    @Test("年が2桁のときは、2000年代として読み取る")
    func twoDigitYear() {
        #expect(ymd(parse(["26/11/27"]).date) == [2026, 11, 27])
    }

    @Test("全角の日付も読み取れる")
    func fullWidthDate() {
        #expect(ymd(parse(["２０２６／１１／２７"]).date) == [2026, 11, 27])
    }

    @Test("日付が複数あるときは、先に出てくる行のものを使う")
    func firstDateWins() {
        #expect(ymd(parse(["○○スーパー", "2026/11/27", "2025/01/01"]).date) == [2026, 11, 27])
    }

    @Test("月が1〜12でない日付は、読み取らない")
    func invalidMonthIsIgnored() {
        #expect(parse(["2026/13/27"]).date == nil)
    }

    @Test("日が1〜31でない日付は、読み取らない")
    func invalidDayIsIgnored() {
        #expect(parse(["2026/11/32"]).date == nil)
    }

    @Test("日付がなければ、nil")
    func noDate() {
        #expect(parse(["○○スーパー", "合計 ¥1,280"]).date == nil)
    }

    // MARK: - 合計金額(基本)

    @Test("「合計 ¥1,280」から金額を読み取れる")
    func totalWithYenMark() {
        #expect(parse(["合計 ¥1,280"]).amount == 1280)
    }

    @Test("「円」が付いた金額も読み取れる")
    func totalWithYenSuffix() {
        #expect(parse(["合計 1,280円"]).amount == 1280)
    }

    @Test("カンマがない金額も読み取れる")
    func totalWithoutComma() {
        #expect(parse(["合計 ¥980"]).amount == 980)
    }

    @Test("全角の金額も読み取れる")
    func fullWidthTotal() {
        #expect(parse(["合計　￥１，２８０"]).amount == 1280)
    }

    @Test("「お会計」の行から読み取れる")
    func totalWithOkaikei() {
        #expect(parse(["お会計 ¥2,500"]).amount == 2500)
    }

    @Test("英語の「TOTAL」の行から読み取れる")
    func totalWithEnglish() {
        #expect(parse(["TOTAL ¥1,280"]).amount == 1280)
    }

    @Test("金額が、次の行に離れていても読み取れる")
    func totalOnNextLine() {
        #expect(parse(["合計", "¥1,280"]).amount == 1280)
    }

    // MARK: - 合計金額(間違えやすいもの)

    @Test("「小計」や「税合計」の行は、合計にしない")
    func subtotalAndTaxTotalAreNotTotal() {
        let lines = ["小計 ¥1,164", "税合計 ¥116", "合計 ¥1,280"]
        #expect(parse(lines).amount == 1280)
    }

    @Test("「内消費税」の行は、合計にしない")
    func includedTaxIsNotTotal() {
        let lines = ["合計 ¥1,280", "内消費税 ¥116"]
        #expect(parse(lines).amount == 1280)
    }

    @Test("「対象」の行(10%対象など)は、合計にしない")
    func taxableLineIsNotTotal() {
        let lines = ["10%対象 ¥1,164", "合計 ¥1,280"]
        #expect(parse(lines).amount == 1280)
    }

    @Test("「税込合計」を、ただの「合計」より優先する")
    func taxIncludedTotalWins() {
        let lines = ["合計 ¥1,164", "税込合計 ¥1,280"]
        #expect(parse(lines).amount == 1280)
    }

    @Test("同じ点数の行が複数あるときは、金額が大きいほうを使う")
    func largerAmountWinsOnTie() {
        let lines = ["合計 ¥116", "合計 ¥1,280"]
        #expect(parse(lines).amount == 1280)
    }

    @Test("点数(3点)を、金額にしない")
    func itemCountIsNotAmount() {
        #expect(parse(["合計 3点 ¥1,280"]).amount == 1280)
    }

    @Test("お預り・お釣りの行があっても、合計の行を使う")
    func totalBeatsPaidAndChange() {
        let lines = ["合計 ¥348", "お預り ¥1,000", "お釣り ¥652"]
        #expect(parse(lines).amount == 348)
    }

    @Test("8桁以上の数字は、金額にしない")
    func tooLongNumberIsNotAmount() {
        #expect(parse(["合計 12345678"]).amount == nil)
    }

    // MARK: - 合計金額(「合計」の言葉が読めないとき)

    @Test("「合計」がなければ、お預り − お釣りから出す")
    func totalFromPaidMinusChange() {
        let lines = ["お預り ¥2,000", "お釣り ¥720"]
        #expect(parse(lines).amount == 1280)
    }

    @Test("お釣りがなければ、お預りを合計にしない")
    func paidWithoutChangeIsNotTotal() {
        let lines = ["お預り ¥2,000", "牛乳 ¥198"]
        #expect(parse(lines).amount == 198)
    }

    @Test("言葉がなければ、「¥」が付いた金額のうち、いちばん大きいものを使う")
    func largestMarkedAmount() {
        let lines = ["コーヒー ¥480", "サンド ¥650"]
        #expect(parse(lines).amount == 650)
    }

    @Test("「¥」もなければ、いちばん大きい数字を使う")
    func largestPlainNumber() {
        let lines = ["ミルク 300", "パン 900"]
        #expect(parse(lines).amount == 900)
    }

    @Test("電話番号は、金額にしない")
    func phoneNumberIsNotAmount() {
        #expect(parse(["TEL 03-1234-5678"]).amount == nil)
    }

    @Test("時刻は、金額にしない")
    func timeIsNotAmount() {
        #expect(parse(["12:34"]).amount == nil)
    }

    @Test("金額がなければ、nil")
    func noAmount() {
        #expect(parse(["○○スーパー", "ありがとうございました"]).amount == nil)
    }

    // MARK: - 店名

    @Test("先頭の行を、店名にする")
    func firstLineIsStoreName() {
        #expect(parse(["○○スーパー", "2026/11/27"]).storeName == "○○スーパー")
    }

    @Test("「レシート」「領収書」の行は、店名にしない")
    func receiptWordIsSkipped() {
        #expect(parse(["レシート", "ローソン"]).storeName == "ローソン")
        #expect(parse(["領収書", "ローソン"]).storeName == "ローソン")
    }

    @Test("日付の行は、店名にしない")
    func dateLineIsSkipped() {
        #expect(parse(["2026/11/27 12:34", "イオン"]).storeName == "イオン")
    }

    @Test("電話番号の行は、店名にしない")
    func phoneLineIsSkipped() {
        #expect(parse(["03-1234-5678", "ファミリーマート"]).storeName == "ファミリーマート")
    }

    @Test("1文字の行は、店名にしない")
    func oneCharacterLineIsSkipped() {
        #expect(parse(["A", "セブン-イレブン"]).storeName == "セブン-イレブン")
    }

    @Test("店名の前後の空白は取る")
    func storeNameIsTrimmed() {
        #expect(parse(["  ローソン  "]).storeName == "ローソン")
    }

    @Test("先頭5行より後ろの行は、店名として見ない")
    func linesAfterFifthAreIgnored() {
        let lines = ["レシート", "領収書", "2026/11/27", "03-1234-5678", "1", "ローソン"]
        #expect(parse(lines).storeName == nil)
    }

    @Test("行がなければ、すべてnil")
    func emptyLines() {
        let result = parse([])
        #expect(result.date == nil)
        #expect(result.amount == nil)
        #expect(result.storeName == nil)
        #expect(result.rawText == "")
    }

    // MARK: - rawText・全体

    @Test("rawText は、全部の行を改行でつないだもの")
    func rawTextJoinsLines() {
        #expect(parse(["A店", "合計 ¥100"]).rawText == "A店\n合計 ¥100")
    }

    @Test("実際のレシートに近い内容から、店名・日付・合計をまとめて読み取れる")
    func realisticReceipt() {
        let lines = [
            "○○スーパー",
            "TEL 03-1234-5678",
            "2026/11/27 12:34",
            "牛乳 ¥198",
            "パン ¥150",
            "小計 ¥348",
            "内消費税 ¥26",
            "合計 ¥348",
            "お預り ¥1,000",
            "お釣り ¥652",
            "キャンペーン!",
            "ポイント5倍"
        ]
        let result = parse(lines)

        #expect(result.storeName == "○○スーパー")
        #expect(ymd(result.date) == [2026, 11, 27])
        #expect(result.amount == 348)
    }
}
