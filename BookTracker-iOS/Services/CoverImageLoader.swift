import UIKit

/// Kapakları indirir ve diskte saklar. Open Library kapakları iki yönlendirmeyle 2-3 saniyede
/// geldiği için inen görsel bir daha istenmez; satır ekrandan çıksa da indirme tamamlanır.
final class CoverImageLoader {
    static let shared = CoverImageLoader()

    private let images = NSCache<NSURL, UIImage>()
    private let disk = URLCache(
        memoryCapacity: 0,
        diskCapacity: 200 * 1024 * 1024,
        directory: FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("Covers")
    )
    private let session: URLSession
    private let maxRetries = 2
    /// Yalnızca ana iş parçacığında kullanılır
    private var waiting: [URL: [(UIImage?) -> Void]] = [:]

    init() {
        let configuration = URLSessionConfiguration.default
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = 20
        session = URLSession(configuration: configuration)
        images.totalCostLimit = 60 * 1024 * 1024
    }

    func cachedImage(for url: URL) -> UIImage? {
        images.object(forKey: url as NSURL)
    }

    /// Ana iş parçacığında çağrılır ve orada yanıtlar; görsel yoksa nil
    func load(_ url: URL, completion: @escaping (UIImage?) -> Void) {
        if let image = cachedImage(for: url) {
            completion(image)
            return
        }
        waiting[url, default: []].append(completion)
        guard waiting[url]?.count == 1 else { return }

        let request = URLRequest(url: url)
        DispatchQueue.global(qos: .userInitiated).async {
            if let data = self.disk.cachedResponse(for: request)?.data, let image = Self.image(from: data) {
                self.finish(url, image)
            } else {
                self.download(request, url: url, attempt: 0)
            }
        }
    }

    private func download(_ request: URLRequest, url: URL, attempt: Int) {
        session.dataTask(with: request) { data, response, error in
            let status = (response as? HTTPURLResponse)?.statusCode ?? 200
            if error != nil || status == 429 || status >= 500, attempt < self.maxRetries {
                DispatchQueue.global().asyncAfter(deadline: .now() + pow(2, Double(attempt))) {
                    self.download(request, url: url, attempt: attempt + 1)
                }
                return
            }
            // Google kapağı olmayan kitapta "image not available" yazan bir PNG döndürür
            let isPlaceholder = url.host?.hasSuffix("google.com") == true && response?.mimeType == "image/png"
            guard status == 200, !isPlaceholder, let data, let response, let image = Self.image(from: data) else {
                self.finish(url, nil)
                return
            }
            // Yönlendirilen yanıt son adrese ait; kitabın taşıdığı ilk adresle saklanır
            self.disk.storeCachedResponse(CachedURLResponse(response: response, data: data), for: request)
            self.finish(url, image)
        }.resume()
    }

    private func finish(_ url: URL, _ image: UIImage?) {
        DispatchQueue.main.async {
            if let image {
                self.images.setObject(image, forKey: url as NSURL, cost: Int(image.size.width * image.size.height * 4))
            }
            self.waiting.removeValue(forKey: url)?.forEach { $0(image) }
        }
    }

    /// Open Library kapağı olmayan kayıtta 1x1 görsel verebilir
    private static func image(from data: Data) -> UIImage? {
        guard let image = UIImage(data: data), image.size.width > 10 else { return nil }
        return image.preparingForDisplay() ?? image
    }
}

extension UIImage {
    /// Google bazı kitaplarda kapak yerine taranmış iç sayfa ya da düz cilt bezi verir.
    /// Eşikler 96 gerçek Google görselinde denendi: 18'i elendi, hiçbiri kapak değildi.
    var looksLikeCover: Bool {
        let width = 24, height = 36, count = width * height
        var pixels = [UInt8](repeating: 0, count: count * 4)
        let isDrawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let cgImage, let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            ) else { return false }
            context.interpolationQuality = .medium
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard isDrawn else { return true }

        let colors = stride(from: 0, to: pixels.count, by: 4).map { pixels[$0..<$0 + 3].map(Int.init) }
        func share(_ matches: ([Int]) -> Bool) -> Double { Double(colors.filter(matches).count) / Double(count) }
        let white = share { $0.min()! >= 225 }
        let colored = share { $0.max()! - $0.min()! > 40 }
        let median = colors.map { $0.reduce(0, +) / 3 }.sorted()[count / 2]
        let uniform = share { abs($0.reduce(0, +) / 3 - median) <= 24 }
        return !(white > 0.6 && colored < 0.05) && uniform <= 0.965
    }
}
