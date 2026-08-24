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

/// 手动加载器:捕获 completion,由测试决定回调时机。
private final class ManualImageLoader: MarkdownImageLoader {
    private(set) var completions: [(UIImage?) -> Void] = []
    func loadImage(for url: URL, completion: @escaping (UIImage?) -> Void) {
        completions.append(completion)
    }
}

/// 后台线程回调的加载器(模拟未遵守主线程约定的自定义 loader)。
private final class BackgroundCallbackLoader: MarkdownImageLoader {
    let image: UIImage?
    init(image: UIImage?) { self.image = image }
    func loadImage(for url: URL, completion: @escaping (UIImage?) -> Void) {
        let image = self.image
        DispatchQueue.global().async { completion(image) }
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

    private func pumpFor(_ interval: TimeInterval) {
        let deadline = Date().addingTimeInterval(interval)
        while Date() < deadline {
            RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.01))
        }
    }

    private func pumpUntil(_ timeout: TimeInterval = 5, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() && Date() < deadline {
            RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.01))
        }
        return condition()
    }

    /// 重渲染后旧加载回调才返回:不得把真图写到已脱离 textStorage 的旧附件上
    /// (等长文本下 range 校验不足以识别 stale,必须校验附件实例同一性)。
    func testStaleLoadCallbackIgnoredAfterRerender() {
        let loader = ManualImageLoader()
        let view = viewWithHTML(#"<img width="80" height="60" src="https://example.com/remote.png">"#, loader: loader)
        let oldAtt = firstAttachment(in: view) as? ImageTextAttachment
        XCTAssertNotNil(oldAtt)
        XCTAssertEqual(loader.completions.count, 1)
        // 等长内容重渲染:旧附件已被替换出 textStorage
        view.html = #"<img width="80" height="60" src="https://example.com/other.png">"#
        XCTAssertEqual(loader.completions.count, 2)
        let newAtt = firstAttachment(in: view) as? ImageTextAttachment
        XCTAssertFalse(newAtt === oldAtt, "重渲染应产生新附件实例")

        // 旧请求回调迟到:不应更新旧附件
        loader.completions[0](makeTestImage())
        pumpFor(0.2)
        XCTAssertEqual(oldAtt?.image?.size, CGSize(width: 80, height: 60),
                       "过期回调不应更新已失效的附件(应保持占位图)")

        // 新请求的回调正常生效
        loader.completions[1](makeTestImage())
        pumpFor(0.2)
        XCTAssertEqual(newAtt?.image?.size, CGSize(width: 2, height: 2),
                       "当前附件应正常换真图")
    }

    /// 自定义 loader 在后台线程回调:textStorage/layoutManager 操作应切主线程完成。
    func testBackgroundThreadCallbackStillAppliesImage() {
        let loader = BackgroundCallbackLoader(image: makeTestImage())
        let view = viewWithHTML(#"<img width="80" height="60" src="https://example.com/remote.png">"#, loader: loader)
        XCTAssertTrue(
            pumpUntil { self.firstAttachment(in: view)?.image?.size == CGSize(width: 2, height: 2) },
            "后台线程回调应切主线程完成图片替换")
    }
}
#endif
