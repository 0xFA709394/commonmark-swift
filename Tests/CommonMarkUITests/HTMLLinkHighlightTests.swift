#if canImport(UIKit)
import XCTest
import UIKit
@testable import CommonMarkUI

final class HTMLLinkHighlightTests: XCTestCase {

    private func viewWithLink() -> MarkdownView {
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 390, height: 800), textContainer: nil)
        view.html = #"<p>see <a href="https://example.com">the site</a> now</p>"#
        return view
    }

    /// 第一个带 .link 的字符索引。
    private func linkIndex(in view: MarkdownView) -> Int {
        guard let text = view.attributedText else { return NSNotFound }
        var found = NSNotFound
        text.enumerateAttribute(.link, in: NSRange(location: 0, length: text.length)) { value, range, stop in
            if value != nil { found = range.location; stop.pointee = true }
        }
        return found
    }

    func testLinkRunHasHighlightColorAttribute() {
        let view = viewWithLink()
        guard let text = view.attributedText else { XCTFail("nil"); return }
        let idx = linkIndex(in: view)
        XCTAssertNotEqual(idx, NSNotFound)
        let highlight = text.attribute(
            NSAttributedString.Key(rawValue: CMKLinkHighlightColorAttribute),
            at: idx, effectiveRange: nil) as? UIColor
        XCTAssertNotNil(highlight, "链接 run 应带 CMKLinkHighlightColorAttribute")
    }

    func testTouchBeganHighlightsAndEndedRestores() {
        let view = viewWithLink()
        let idx = linkIndex(in: view)
        XCTAssertNotEqual(idx, NSNotFound)
        let text = view.attributedText!
        let originalColor = text.attribute(.foregroundColor, at: idx, effectiveRange: nil) as? UIColor
        // 高亮色以链接 run 上的 CMKLinkHighlightColorAttribute 为准(builder 经 hex 转换,dynamic 色变静态 RGB)
        let expectedHighlight = text.attribute(
            NSAttributedString.Key(rawValue: CMKLinkHighlightColorAttribute),
            at: idx, effectiveRange: nil) as? UIColor
        XCTAssertNotNil(expectedHighlight)

        view.applyLinkHighlight(atCharacterIndex: idx)
        let highlighted = view.attributedText!.attribute(
            .foregroundColor, at: idx, effectiveRange: nil) as? UIColor
        XCTAssertEqual(highlighted, expectedHighlight, "触摸后应为高亮色")
        XCTAssertNotEqual(highlighted, originalColor, "高亮色应区别于原色")

        view.restoreLinkHighlight()
        let restored = view.attributedText!.attribute(
            .foregroundColor, at: idx, effectiveRange: nil) as? UIColor
        XCTAssertEqual(restored, originalColor, "抬起后应恢复原色")
    }

    func testNonLinkIndexDoesNotHighlight() {
        let view = viewWithLink()
        view.applyLinkHighlight(atCharacterIndex: 0)  // "see" 非链接
        let color = view.attributedText!.attribute(
            .foregroundColor, at: 0, effectiveRange: nil) as? UIColor
        XCTAssertNotEqual(color, view.style.linkHighlightColor, "非链接不应高亮")
    }
}
#endif
