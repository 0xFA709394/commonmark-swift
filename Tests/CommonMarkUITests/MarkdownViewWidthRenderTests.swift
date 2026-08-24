#if canImport(UIKit)
import XCTest
import UIKit
@testable import CommonMarkUI

/// 宽度变化驱动的重渲染(分屏/旋转):markdown 与 html 路径行为一致。
final class MarkdownViewWidthRenderTests: XCTestCase {

    private func firstImageAttachment(in view: MarkdownView) -> ImageTextAttachment? {
        guard let text = view.attributedText else { return nil }
        var found: ImageTextAttachment?
        text.enumerateAttribute(.attachment, in: NSRange(location: 0, length: text.length)) { value, _, stop in
            if let att = value as? ImageTextAttachment { found = att; stop.pointee = true }
        }
        return found
    }

    /// HTML 内容也应响应宽度变化:图片按新宽度重新约束(CMKMaxImageSize)。
    func testHtmlImageReclampsAfterWidthChange() {
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 800, height: 600), textContainer: nil)
        view.html = #"<img width="2000" height="1000" src="https://example.com/big.png">"#
        let wideWidth = EmbeddedViewManager.contentWidth(of: view)
        XCTAssertEqual(firstImageAttachment(in: view)?.displaySize.width, wideWidth)

        // 分屏/旋转:宽度变窄 → 应按新宽度重渲染
        view.frame = CGRect(x: 0, y: 0, width: 400, height: 600)
        view.layoutSubviews()
        let narrowWidth = EmbeddedViewManager.contentWidth(of: view)
        XCTAssertEqual(firstImageAttachment(in: view)?.displaySize.width, narrowWidth,
                       "HTML 内容宽度变化后应重渲染并按新宽度约束图片")
    }

    /// 重渲染决策:有效宽度、宽度变化、内容非空三个条件;markdown/html 一致。
    func testWidthRerenderDecision() {
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 390, height: 800), textContainer: nil)
        let w = EmbeddedViewManager.contentWidth(of: view)
        XCTAssertFalse(view.shouldRerender(forWidth: w), "无内容不渲染")

        view.markdown = "hello"
        XCTAssertFalse(view.shouldRerender(forWidth: 0), "宽度 0 不渲染")
        XCTAssertFalse(view.shouldRerender(forWidth: w), "同宽不重复渲染")
        XCTAssertTrue(view.shouldRerender(forWidth: w + 100), "宽度变化应渲染")

        // html 路径同样按宽度变化渲染
        view.html = "<p>x</p>"
        XCTAssertFalse(view.shouldRerender(forWidth: w), "html 同步渲染后同宽不重复渲染")
        XCTAssertTrue(view.shouldRerender(forWidth: w + 100), "html 也响应宽度变化")
    }

    /// 同宽异步渲染在途时不重复排队(连续 layoutSubviews 不应反复发起完整解析)。
    func testSameWidthInFlightDoesNotRespawn() {
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 390, height: 800), textContainer: nil)
        view.rendersAsynchronously = true
        view.markdown = "hello world"
        let w = EmbeddedViewManager.contentWidth(of: view)
        XCTAssertFalse(view.shouldRerender(forWidth: w),
                       "同宽异步渲染在途,不应重复发起")
        XCTAssertTrue(pumpUntil { view.attributedText.string.contains("hello world") })
        XCTAssertFalse(view.shouldRerender(forWidth: w),
                       "渲染完成后同宽仍不重复渲染(lastRenderedWidth 已更新)")
        XCTAssertTrue(view.shouldRerender(forWidth: w + 100), "完成后新宽度仍可触发渲染")
    }

    private func pumpUntil(_ timeout: TimeInterval = 5, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() && Date() < deadline {
            RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.01))
        }
        return condition()
    }
}
#endif
