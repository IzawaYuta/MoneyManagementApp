//
//  ReceiptImageStore.swift
//  MoneyManagementApp
//
//  Created by Engineer MacBook Air on 2026/12/05.
//


import UIKit

// MARK: - レシート画像の保存先
// 記録(Transaction)の id をファイル名にして、端末のファイルとして保存する。
// 「画像があるか」は、そのファイルがあるかどうかで決まる(SwiftData のモデルは変えない)。
//   ・大きい画像: <id>.jpg(長辺 2000px まで)
//   ・一覧用の小さい画像: <id>_thumb.jpg(長辺 160px まで)

enum ReceiptImageStore {

    private static let thumbnailCache = NSCache<NSString, UIImage>()

    /// 保存先のフォルダ(Application Support/Receipts)
    private static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let folder = base.appendingPathComponent("Receipts", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private static func fullURL(for id: UUID) -> URL {
        directory.appendingPathComponent("\(id.uuidString).jpg")
    }

    private static func thumbnailURL(for id: UUID) -> URL {
        directory.appendingPathComponent("\(id.uuidString)_thumb.jpg")
    }

    // MARK: 保存・削除

    /// 記録(id)にレシート画像を保存する。すでにあれば上書きする
    static func save(_ image: UIImage, for id: UUID) throws {
        guard let fullData = image.resized(maxDimension: 2000).jpegData(compressionQuality: 0.8),
              let thumbnailData = image.resized(maxDimension: 160).jpegData(compressionQuality: 0.7) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try fullData.write(to: fullURL(for: id), options: .atomic)
        try thumbnailData.write(to: thumbnailURL(for: id), options: .atomic)
        thumbnailCache.removeObject(forKey: id.uuidString as NSString)
    }

    /// 記録(id)のレシート画像を削除する(記録を削除するときに呼ぶ)
    static func delete(for id: UUID) {
        try? FileManager.default.removeItem(at: fullURL(for: id))
        try? FileManager.default.removeItem(at: thumbnailURL(for: id))
        thumbnailCache.removeObject(forKey: id.uuidString as NSString)
    }

    // MARK: 読み込み

    /// レシート画像があるか
    static func exists(for id: UUID) -> Bool {
        FileManager.default.fileExists(atPath: fullURL(for: id).path)
    }

    /// 一覧に出す小さい画像(なければ nil)。一度読み込んだものは覚えておく
    static func thumbnail(for id: UUID) -> UIImage? {
        let key = id.uuidString as NSString
        if let cached = thumbnailCache.object(forKey: key) { return cached }
        guard let image = UIImage(contentsOfFile: thumbnailURL(for: id).path) else { return nil }
        thumbnailCache.setObject(image, forKey: key)
        return image
    }

    /// 拡大して見る大きい画像(なければ nil)
    static func loadFull(for id: UUID) -> UIImage? {
        UIImage(contentsOfFile: fullURL(for: id).path)
    }
}

// MARK: - 画像を小さくする

extension UIImage {
    /// 長辺が maxDimension を超えるときだけ、縦横比を保って小さくする
    func resized(maxDimension: CGFloat) -> UIImage {
        let longSide = max(size.width, size.height)
        guard longSide > maxDimension, longSide > 0 else { return self }

        let ratio = maxDimension / longSide
        let newSize = CGSize(width: size.width * ratio, height: size.height * ratio)

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: newSize, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}