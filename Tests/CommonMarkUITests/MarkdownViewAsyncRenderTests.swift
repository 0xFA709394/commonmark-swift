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

    /// 异步在途时切同步渲染:同步路径也必须递增代际,作废旧异步任务。
    func testSyncMarkdownRenderInvalidatesInFlightAsync() {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        view.rendersAsynchronously = true
        view.markdown = "stale async content"
        // 异步任务在途时切同步渲染
        view.rendersAsynchronously = false
        view.markdown = "fresh sync content"
        XCTAssertTrue(view.attributedText.string.contains("fresh sync content"))
        pumpFor(0.5)  // 让在途任务回切
        XCTAssertTrue(view.attributedText.string.contains("fresh sync content"),
                      "在途异步结果不应覆盖同步渲染的新内容")
        XCTAssertFalse(view.attributedText.string.contains("stale async content"))
    }

    /// html 路径同样:异步在途时同步设置 html,旧任务结果必须丢弃。
    func testSyncHtmlRenderInvalidatesInFlightAsync() {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        view.rendersAsynchronously = true
        view.html = "<p>stale async html</p>"
        view.rendersAsynchronously = false
        view.html = "<p>fresh sync html</p>"
        XCTAssertTrue(view.attributedText.string.contains("fresh sync html"))
        pumpFor(0.5)
        XCTAssertTrue(view.attributedText.string.contains("fresh sync html"),
                      "在途异步结果不应覆盖同步渲染的新内容")
        XCTAssertFalse(view.attributedText.string.contains("stale async html"))
    }

    /// 泵主 runloop 固定时长(不等条件)。
    private func pumpFor(_ interval: TimeInterval) {
        let deadline = Date().addingTimeInterval(interval)
        while Date() < deadline {
            RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.01))
        }
    }
}
#endif
