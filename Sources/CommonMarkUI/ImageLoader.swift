#if canImport(UIKit)
import UIKit

/// 图片加载器(Swift/OC 均可用)。completion 保证在主线程回调;image 为 nil 表示失败。
/// 接入方可包装 Kingfisher/SDWebImage 等替换默认实现。
@objc public protocol MarkdownImageLoader {
    func loadImage(for url: URL, completion: @escaping (UIImage?) -> Void)
}

/// 默认加载器:URLSession + NSCache 内存缓存;同一 URL 并发请求合并为一个任务。
/// 不含磁盘缓存(YAGNI)。
@objc public final class URLSessionImageLoader: NSObject, MarkdownImageLoader {

    @objc public static let shared = URLSessionImageLoader()

    private let cache = NSCache<NSURL, UIImage>()
    private var inflight: [URL: [(UIImage?) -> Void]] = [:]
    private let queue = DispatchQueue(label: "commonmarkui.imageloader")
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
        super.init()
    }

    public func loadImage(for url: URL, completion: @escaping (UIImage?) -> Void) {
        if let cached = cache.object(forKey: url as NSURL) {
            DispatchQueue.main.async { completion(cached) }
            return
        }
        queue.async {
            if self.inflight[url] != nil {
                self.inflight[url]?.append(completion)
                return
            }
            self.inflight[url] = [completion]
            self.session.dataTask(with: url) { data, _, _ in
                let image = data.flatMap { UIImage(data: $0) }
                if let image {
                    self.cache.setObject(image, forKey: url as NSURL)
                }
                self.queue.async {
                    let callbacks = self.inflight.removeValue(forKey: url) ?? []
                    DispatchQueue.main.async {
                        for callback in callbacks { callback(image) }
                    }
                }
            }.resume()
        }
    }
}
#endif
