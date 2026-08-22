#if canImport(UIKit)
import XCTest
import UIKit
@testable import CommonMarkUI

/// 桩加载器:立即在主线程返回固定测试图(或 nil 表示失败)。
private final class HTMLStubImageLoader: MarkdownImageLoader {
    let image: UIImage?
    private(set) var callCount = 0
    init(image: UIImage?) { self.image = image }
    func loadImage(for url: URL, completion: @escaping (UIImage?) -> Void) {
        callCount += 1
        completion(image)
    }
}

final class HTMLRemoteImageLoaderTests: XCTestCase {

    /// 2×2 实色测试图(与占位图的 SF Symbol 区分)。
    private func makeTestImage() -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 2, height: 2))
        return renderer.image { ctx in UIColor.red.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 2, height: 2)) }
    }

    private func viewWithHTML(_ html: String, loader: any MarkdownImageLoader) -> MarkdownView {
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 390, height: 800), textContainer: nil)
        view.imageLoader = loader
        view.html = html
        return view
    }

    private func firstAttachment(in view: MarkdownView) -> NSTextAttachment? {
        guard let text = view.attributedText else { return nil }
        var found: NSTextAttachment?
        text.enumerateAttribute(.attachment, in: NSRange(location: 0, length: text.length)) { value, _, stop in
            if let att = value as? NSTextAttachment { found = att; stop.pointee = true }
        }
        return found
    }

    func testRemoteImageLoadsAndSwapsPlaceholder() {
        let stub = HTMLStubImageLoader(image: makeTestImage())
        let view = viewWithHTML(#"<img width="80" height="60" src="https://example.com/remote.png">"#, loader: stub)
        // 渲染后(同步路径)远程图应已被 stub 立即替换
        let att = firstAttachment(in: view) as? ImageTextAttachment
        XCTAssertNotNil(att)
        XCTAssertEqual(stub.callCount, 1, "loader 应被调用一次")
        // 真图尺寸 2×2;占位图尺寸为 displaySize(80×60) → 用尺寸区分是否已换成真图
        XCTAssertEqual(att?.image?.size, CGSize(width: 2, height: 2), "应为加载后的真图,非占位")
    }

    func testLocalFileImageNotReloaded() {
        let stub = HTMLStubImageLoader(image: makeTestImage())
        _ = viewWithHTML(#"<img width="80" height="60" src="local.png">"#, loader: stub)
        XCTAssertEqual(stub.callCount, 0, "本地图不应触发 loader")
    }

    func testFailedLoadKeepsPlaceholder() {
        let stub = HTMLStubImageLoader(image: nil)
        let view = viewWithHTML(#"<img width="80" height="60" src="https://example.com/remote.png">"#, loader: stub)
        let att = firstAttachment(in: view) as? ImageTextAttachment
        XCTAssertNotNil(att)
        XCTAssertEqual(stub.callCount, 1)
        // 失败:保留占位图(非 nil),尺寸仍为 displaySize 80×60
        XCTAssertNotNil(att?.image, "失败后仍应有占位图")
        XCTAssertEqual(att?.displaySize, CGSize(width: 80, height: 60))
    }

    func testMarkdownEmbeddedHtmlImageLoads() {
        let stub = HTMLStubImageLoader(image: makeTestImage())
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 390, height: 800), textContainer: nil)
        view.imageLoader = stub
        view.markdown = "前文\n\n<div><img width=\"80\" height=\"60\" src=\"https://example.com/e.png\"></div>"
        let att = firstAttachment(in: view) as? ImageTextAttachment
        XCTAssertEqual(stub.callCount, 1, "markdown 内嵌 HTML 的远程图也应加载")
        XCTAssertNotNil(att?.image)
    }
}
#endif
