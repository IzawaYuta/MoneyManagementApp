

import UIKit
@preconcurrency import Vision

// このファイル1つに、読み取り結果(ReceiptResult)、文字認識(ReceiptTextRecognizer)、
// 解析(ReceiptParser)が入っています。

// MARK: - 読み取り結果

struct ReceiptResult {
    var date: Date?
    var amount: Int?
    var storeName: String?
    var rawText: String
}

// MARK: - OCR(端末内・Vision)
// 認識した文字を、画像上の「同じ高さ」ごとにまとめて、1行ずつの文字列にして返す。
// 「合計」と「¥1,280」が離れて印字されていても、同じ行として読める。

enum ReceiptTextRecognizer {

    typealias Piece = (text: String, minX: CGFloat, midY: CGFloat, height: CGFloat)

    static func recognize(_ image: UIImage) async throws -> [String] {
        guard let cgImage = image.cgImage else { return [] }

        let pieces: [Piece] = try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error { continuation.resume(throwing: error); return }
                let observations = (request.results as? [VNRecognizedTextObservation]) ?? []
                let pieces: [Piece] = observations.compactMap { observation in
                    guard let text = observation.topCandidates(1).first?.string else { return nil }
                    let box = observation.boundingBox   // 0〜1、左下が原点
                    return (text: text, minX: box.minX, midY: box.midY, height: box.height)
                }
                continuation.resume(returning: pieces)
            }
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["ja-JP", "en-US"]
            request.usesLanguageCorrection = true
            // レシートによく出る言葉を教えて、読み間違いを減らす
            request.customWords = ["合計", "小計", "税込", "お会計", "お釣り", "お預り", "消費税", "内税", "領収書", "レシート", "税込合計"]

            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try VNImageRequestHandler(cgImage: cgImage).perform([request])
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }

        let rows = groupIntoRows(pieces)

        #if DEBUG
        // 読み取りがうまくいかないレシートの調査用(Xcodeのコンソールに出る。リリース版では出ない)
        print("=== OCR結果 ===\n" + rows.joined(separator: "\n") + "\n===============")
        #endif

        return rows
    }

    /// 同じ高さにある文字を、左から右へつないで1行にする(上の行から順に)
    static func groupIntoRows(_ pieces: [Piece]) -> [String] {
        let sorted = pieces.sorted { $0.midY > $1.midY }   // 画像の上から下へ
        var rows: [[Piece]] = []

        for piece in sorted {
            if let reference = rows.last?.first,
               abs(reference.midY - piece.midY) < min(reference.height, piece.height) * 0.6 {
                rows[rows.count - 1].append(piece)
            } else {
                rows.append([piece])
            }
        }

        return rows.map { row in
            row.sorted { $0.minX < $1.minX }
                .map(\.text)
                .joined(separator: "  ")
        }
    }
}

// MARK: - 解析(日付・合計金額・店名)

enum ReceiptParser {
    static func parse(lines: [String]) -> ReceiptResult {
        ReceiptResult(
            date: findDate(in: lines),
            amount: findTotal(in: lines),
            storeName: findStore(in: lines),
            rawText: lines.joined(separator: "\n")
        )
    }

    // 全角→半角
    private static func normalize(_ s: String) -> String {
        s.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? s
    }

    // MARK: 日付

    // 2026/11/27, 2026年11月27日, 2026-11-27, 26/11/27
    private static func findDate(in lines: [String]) -> Date? {
        let pattern = #"(\d{2,4})\s*[/\-.年]\s*(\d{1,2})\s*[/\-.月]\s*(\d{1,2})"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        for line in lines {
            let text = normalize(line)
            let range = NSRange(text.startIndex..., in: text)
            guard let m = regex.firstMatch(in: text, range: range),
                  let y = Range(m.range(at: 1), in: text), let mo = Range(m.range(at: 2), in: text),
                  let d = Range(m.range(at: 3), in: text),
                  var year = Int(text[y]), let month = Int(text[mo]), let day = Int(text[d]) else { continue }
            if year < 100 { year += 2000 }
            guard (1...12).contains(month), (1...31).contains(day) else { continue }
            return Calendar.current.date(from: DateComponents(year: year, month: month, day: day))
        }
        return nil
    }

    // MARK: 合計金額

    private struct Amount {
        let value: Int
        let hasMark: Bool   // 「¥」や「円」が付いている
    }

    /// 合計の行に付いている言葉と、その強さ
    private static let totalKeywords: [(word: String, score: Int)] = [
        ("総合計", 12), ("合計", 10), ("total", 10), ("お会計", 10), ("会計", 8),
        ("お買上", 8), ("お買い上げ", 8), ("ご請求", 8), ("請求", 7), ("支払金額", 8),
        ("税込", 5), ("お支払", 3), ("ご利用", 3)
    ]

    /// これを含む行は、合計ではない
    private static let excludedWords = [
        "小計", "内税", "外税", "消費税", "税額", "対象",
        "税合計", "税計", "税抜", "税率", "税金",
        "預", "釣", "おつり", "ポイント", "割引", "値引", "クーポン", "点数", "番号"
    ]
    
    /// 金額のあとに続いていたら、金額ではない文字(個数・日付・時刻・割合・電話番号など)
    private static let notAmountSuffix: Set<Character> = [
        "点", "個", "枚", "品", "本", "袋", "名", "人", "%", ":", "/", "-", "ー", "月", "日", "年", "時", "分"
    ]

    private static func isExcluded(_ line: String) -> Bool {
        excludedWords.contains { line.contains($0) }
    }

    private static func keywordScore(of line: String) -> Int? {
        let lower = line.lowercased()
        return totalKeywords.filter { lower.contains($0.word) }.map(\.score).max()
    }

    /// 1行の中から、金額らしい数字を前から順に取り出す
    private static func amounts(in line: String) -> [Amount] {
        let text = normalize(line)
        let pattern = #"([¥￥\\]|Y|羊)?\s*(\d{1,3}(?:[,.]\d{3})+|\d+)\s*(円)?"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }

        let nsText = text as NSString
        var result: [Amount] = []

        for match in regex.matches(in: text, range: NSRange(location: 0, length: nsText.length)) {
            let digitsRange = match.range(at: 2)
            guard digitsRange.location != NSNotFound else { continue }

            let digits = nsText.substring(with: digitsRange).filter(\.isNumber)
            guard digits.count <= 7, let value = Int(digits), value >= 1 else { continue }

            // 数字のあとの文字(「3点」「10%」「12:30」「03-1234」などは除く)
            let tail = nsText.substring(from: digitsRange.location + digitsRange.length)
                .trimmingCharacters(in: .whitespaces)
            if let next = tail.first, notAmountSuffix.contains(next) { continue }

            // 数字の前の文字(「No.123」「-5678」などは除く)
            if match.range.location > 0 {
                let before = nsText.substring(with: NSRange(location: match.range.location - 1, length: 1))
                if ["-", "ー", ":", "/", "#", "."].contains(before) { continue }
            }

            let hasMark = match.range(at: 1).location != NSNotFound || match.range(at: 3).location != NSNotFound
            result.append(Amount(value: value, hasMark: hasMark))
        }
        return result
    }

    private static func findTotal(in lines: [String]) -> Int? {

        // 1) 「合計」「お会計」などの言葉がある行から探す
        var best: (value: Int, score: Int, index: Int)?
        for (i, line) in lines.enumerated() {
            guard !isExcluded(line), let keywordScore = keywordScore(of: line) else { continue }

            var score = keywordScore
            var found = amounts(in: line)

            // 金額が次の行に離れているレシート
            if found.isEmpty, i + 1 < lines.count, !isExcluded(lines[i + 1]) {
                found = amounts(in: lines[i + 1])
                score -= 2
            }

            // 「¥」や「円」が付いた金額を優先し、同じ行に複数あれば右側(後ろ)を採る
            guard let chosen = found.last(where: { $0.hasMark }) ?? found.last else { continue }
            if chosen.hasMark { score += 2 }

            if let current = best {
                // 点数が高いものを優先。同点なら、レシートの下のほうの行
                if score > current.score || (score == current.score && i > current.index) {
                    best = (chosen.value, score, i)
                }
            } else {
                best = (chosen.value, score, i)
            }
        }
        if let best { return best.value }

        // 2) 「合計」の言葉が読み取れなかったとき: お預り − お釣り
        if let paid = lastAmount(in: lines, containing: ["預"]),
           let change = lastAmount(in: lines, containing: ["釣", "おつり"]),
           paid > change {
            return paid - change
        }

        // 3) それも無理なとき: 「¥」「円」が付いた金額のうち、いちばん大きいもの。なければ、いちばん大きい数字
        let candidates = lines.filter { !isExcluded($0) }.flatMap { amounts(in: $0) }
        if let marked = candidates.filter({ $0.hasMark }).map(\.value).max() { return marked }
        return candidates.map(\.value).max()
    }

    /// 指定の言葉を含む最初の行にある、いちばん後ろの金額
    private static func lastAmount(in lines: [String], containing words: [String]) -> Int? {
        for line in lines where words.contains(where: { line.contains($0) }) {
            if let value = amounts(in: line).last?.value { return value }
        }
        return nil
    }

    // MARK: 店名

    // 先頭付近で、日付・電話番号・金額っぽくない最初の行
    private static func findStore(in lines: [String]) -> String? {
        for line in lines.prefix(5) {
            let t = normalize(line).trimmingCharacters(in: .whitespaces)
            if t.count < 2 { continue }
            if t.contains("レシート") ||
                t.contains("ﾚｼｰﾄ") ||
                t.contains("領収") {
                continue
            }
            if t.range(of: #"\d{2,4}[/\-.年]\d{1,2}"#, options: .regularExpression) != nil { continue }
            if t.range(of: #"^\W*\d[\d\-\s]{7,}"#, options: .regularExpression) != nil { continue }
            return line.trimmingCharacters(in: .whitespaces)
        }
        return nil
    }
}
