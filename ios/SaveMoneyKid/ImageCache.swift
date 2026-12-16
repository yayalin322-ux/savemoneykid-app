import Foundation
import UIKit
import ImageIO
import CryptoKit
import SwiftUI

// MARK: - 商品圖快取：記憶體 + 本機磁碟，下載後縮到 400px 再存
final class ImageCache {
    static let shared = ImageCache()
    private let memory = NSCache<NSString, UIImage>()
    private var inFlight = Set<String>()
    private let directory: URL

    private init() {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        directory = caches.appendingPathComponent("smk-product-images", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        memory.countLimit = 200
    }

    /// maxPixel：列表用小縮圖（200），詳情用大圖（400），分開快取。
    func image(for url: URL, maxPixel: Int = 200) async -> UIImage? {
        let key = "\(url.absoluteString)#\(maxPixel)" as NSString
        if let hit = memory.object(forKey: key) { return hit }
        let name = SHA256.hash(data: Data(key as String.utf8)).map { String(format: "%02x", $0) }.joined()
        let file = directory.appendingPathComponent(name)
        if let data = try? Data(contentsOf: file), let image = UIImage(data: data) {
            memory.setObject(image, forKey: key)
            return image
        }
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 15
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                  let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let thumb = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: maxPixel
                  ] as CFDictionary)
            else { return nil }
            let image = UIImage(cgImage: thumb)
            memory.setObject(image, forKey: key)
            if let jpeg = image.jpegData(compressionQuality: 0.8) {
                try? jpeg.write(to: file, options: .atomic)
            }
            return image
        } catch { return nil }
    }

    /// 列表滑動前先背景載入接下來會看到的縮圖；已在記憶體或磁碟的會跳過。
    func prefetch(_ urls: [URL]) {
        for url in urls {
            let key = "\(url.absoluteString)#200"
            guard memory.object(forKey: key as NSString) == nil, !inFlight.contains(key) else { continue }
            let name = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
            if FileManager.default.fileExists(atPath: directory.appendingPathComponent(name).path) { continue }
            inFlight.insert(key)
            Task.detached(priority: .utility) { [weak self] in
                _ = await self?.image(for: url, maxPixel: 200)
                self?.inFlight.remove(key)
            }
        }
    }
}

/// 帶快取的商品圖：載入中與失敗都顯示佔位圖示，不會一直轉圈。
struct CachedProductImage: View {
    let url: URL
    var iconSize: CGFloat = 22
    var maxPixel: Int = 200
    /// false = 完整顯示不裁切（scaledToFit），商品卡一律用這個。
    var fill = false
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                if fill {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Image(uiImage: image).resizable().scaledToFit()
                }
            } else {
                Image(systemName: "bag").font(.system(size: iconSize))
                    .foregroundStyle(SMKColor.inkMuted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task(id: url) {
            if image == nil { image = await ImageCache.shared.image(for: url, maxPixel: maxPixel) }
        }
    }
}
