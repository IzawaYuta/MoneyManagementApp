
import SwiftUI
import Vision
import VisionKit

// MARK: - 読み取り結果

struct ReceiptResult {
    var date: Date?
    var amount: Int?
    var storeName: String?
    var rawText: String
}

// MARK: - 1. カメラ(書類スキャナ)

struct ReceiptCameraView: UIViewControllerRepresentable {
    let onScan: (UIImage) -> Void
    let onCancel: () -> Void

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let vc = VNDocumentCameraViewController()
        vc.delegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let parent: ReceiptCameraView
        init(_ parent: ReceiptCameraView) { self.parent = parent }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController,
                                          didFinishWith scan: VNDocumentCameraScan) {
            if scan.pageCount > 0 { parent.onScan(scan.imageOfPage(at: 0)) }
        }
        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            parent.onCancel()
        }
        func documentCameraViewController(_ controller: VNDocumentCameraViewController,
                                          didFailWithError error: Error) {
            parent.onCancel()
        }
    }
}

// MARK: - 2. OCR(端末内・Vision)

enum ReceiptTextRecognizer {
    static func recognize(_ image: UIImage) async throws -> [String] {
        guard let cgImage = image.cgImage else { return [] }
        return try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error { continuation.resume(throwing: error); return }
                let lines = (request.results as? [VNRecognizedTextObservation])?
                    .compactMap { $0.topCandidates(1).first?.string } ?? []
                continuation.resume(returning: lines)
            }
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["ja-JP", "en-US"]
            request.usesLanguageCorrection = true

            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try VNImageRequestHandler(cgImage: cgImage).perform([request])
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
}

// MARK: - 3. 解析(日付・合計金額・店名)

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

    // 日付: 2026/11/27, 2026年11月27日, 2026-11-27, 26/11/27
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

    // 合計: 「合計」「お会計」「total」を含む行を優先。なければ最大の金額
    private static func findTotal(in lines: [String]) -> Int? {
        let keywords = ["合計", "お会計", "ご請求", "総計", "total", "TOTAL"]
        let excludes = ["小計", "税", "お預り", "お預かり", "釣", "お釣り", "ポイント"]

        func amounts(_ line: String) -> [Int] {
            let text = normalize(line).replacingOccurrences(of: ",", with: "")
            guard let regex = try? NSRegularExpression(pattern: #"[¥￥]?\s*(\d{2,7})"#) else { return [] }
            let range = NSRange(text.startIndex..., in: text)
            return regex.matches(in: text, range: range).compactMap {
                Range($0.range(at: 1), in: text).flatMap { Int(text[$0]) }
            }
        }

        // 1) キーワード行(次の行に金額が出るレシートにも対応)
        for (i, line) in lines.enumerated() {
            guard keywords.contains(where: { line.contains($0) }),
                  !excludes.contains(where: { line.contains($0) }) else { continue }
            if let v = amounts(line).max() { return v }
            if i + 1 < lines.count, let v = amounts(lines[i + 1]).max() { return v }
        }
        // 2) フォールバック: 最大の金額
        return lines.flatMap(amounts).max()
    }

    // 店名: 先頭付近で、日付・電話番号・金額っぽくない最初の行
    private static func findStore(in lines: [String]) -> String? {
        for line in lines.prefix(5) {
            let t = normalize(line).trimmingCharacters(in: .whitespaces)
            if t.count < 2 { continue }
            if t.contains("レシート") || t.contains("領収") { continue }
            if t.range(of: #"\d{2,4}[/\-.年]\d{1,2}"#, options: .regularExpression) != nil { continue }
            if t.range(of: #"^\W*\d[\d\-\s]{7,}"#, options: .regularExpression) != nil { continue }
            return line.trimmingCharacters(in: .whitespaces)
        }
        return nil
    }
}

// MARK: - 4. 使い方サンプル(ホーム画面に組み込むときのイメージ)

struct ReceiptScanSampleView: View {
    @State private var showCamera = false
    @State private var isProcessing = false
    @State private var result: ReceiptResult?

    var body: some View {
        VStack(spacing: 16) {
            Button {
                showCamera = true
            } label: {
                Label("レシートを撮影", systemImage: "camera.viewfinder")
            }

            if isProcessing { ProgressView("読み取り中…") }

            if let result {
                VStack(alignment: .leading, spacing: 4) {
                    Text("日付: \(result.date?.formatted(date: .numeric, time: .omitted) ?? "読み取れませんでした")")
                    Text("金額: \(result.amount.map { "¥\($0)" } ?? "読み取れませんでした")")
                    Text("店名: \(result.storeName ?? "読み取れませんでした")")
                }
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            ReceiptCameraView(
                onScan: { image in
                    showCamera = false
                    Task {
                        isProcessing = true
                        defer { isProcessing = false }
                        let lines = (try? await ReceiptTextRecognizer.recognize(image)) ?? []
                        result = ReceiptParser.parse(lines: lines)
                    }
                },
                onCancel: { showCamera = false }
            )
            .ignoresSafeArea()
        }
    }
}
