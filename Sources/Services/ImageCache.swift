import Foundation
import UIKit

final class ImageCache {
    static let shared = ImageCache()
    private let cache = NSCache<NSString, UIImage>()
    private let fileManager = FileManager.default
    private var diskDir: URL {
        fileManager.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("covers")
    }

    init() { try? fileManager.createDirectory(at: diskDir, withIntermediateDirectories: true) }

    private func diskKey(_ url: URL) -> NSString { NSString(string: url.absoluteString) }

    func image(for url: URL) async -> UIImage? {
        let key = diskKey(url)
        if let img = cache.object(forKey: key) { return img }
        let path = diskDir.appendingPathComponent(String(url.hashValue))
        if let data = try? Data(contentsOf: path), let img = UIImage(data: data) {
            cache.setObject(img, forKey: key)
            return img
        }
        guard let (data, _) = try? await URLSession.shared.data(from: url),
              let img = UIImage(data: data) else { return nil }
        cache.setObject(img, forKey: key)
        try? data.write(to: path)
        return img
    }
}
