#if canImport(UIKit)
import XCTest
import UIKit
@testable import CommonMarkUI

final class MarkdownViewAsyncRenderTests: XCTestCase {

    /// 泵主 runloop 直至条件满足或超时(异步渲染经 MainActor.run 完成,需泵主线程)。
    private func pumpUntil(_ timeout: TimeInterval = 5, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() && Date() < deadline {
            RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.01))
        }
        return condition()
    }

    func testSyncDefaultUnchanged() {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        view.html = "<p>hello sync</p>"
        // 默认同步:attributedText 立即可用
        XCTAssertTrue(view.attributedText?.string.contains("hello sync") ?? false)
    }

    func testAsyncHtmlRenderEventuallySetsAttributedText() {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        view.rendersAsynchronously = true
        view.html = "<p>hello async</p>"
        XCTAssertTrue(pumpUntil { view.attributedText?.string.contains("hello async") ?? false },
                      "异步渲染应最终产出内容")
    }

    func testAsyncMarkdownRenderEventuallySetsAttributedText() {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        view.rendersAsynchronously = true
        view.markdown = "# 标题\n\n正文 **粗体**"
        XCTAssertTrue(pumpUntil { view.attributedText?.string.contains("正文") ?? false },
                      "异步 markdown 渲染应最终产出内容")
    }

    func testStaleRenderDiscarded() {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        view.rendersAsynchronously = true
        view.html = "<p>first content</p>"
        view.html = "<p>second content</p>"  // 立即覆盖
        XCTAssertTrue(pumpUntil { view.attributedText?.string.contains("second content") ?? false })
        XCTAssertFalse(view.attributedText?.string.contains("first content") ?? false,
                       "陈旧渲染不应被应用")
    }
}
#endif
