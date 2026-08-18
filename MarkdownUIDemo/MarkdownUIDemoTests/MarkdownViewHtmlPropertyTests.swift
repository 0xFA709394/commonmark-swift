import XCTest
import UIKit
import CommonMark

/// MarkdownView.html 属性测试(CocoaPods 集成路径)。
final class MarkdownViewHtmlPropertyTests: XCTestCase {

    private func attributes(of substring: String, in string: NSAttributedString) -> [NSAttributedString.Key: Any]? {
        let range = (string.string as NSString).range(of: substring)
        guard range.location != NSNotFound else { return nil }
        return string.attributes(at: range.location, effectiveRange: nil)
    }

    func testHtmlPropertyRendersBoldWithoutTags() {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        view.html = "a <b>bold</b> c"
        XCTAssertTrue(view.attributedText.string.contains("bold"))
        XCTAssertFalse(view.attributedText.string.contains("<b>"))
        let font = attributes(of: "bold", in: view.attributedText)?[.font] as? UIFont
        XCTAssertTrue(font!.fontDescriptor.symbolicTraits.contains(.traitBold))
    }

    func testHtmlPropertyLinkAttribute() {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        view.html = #"<a href="https://example.com">site</a>"#
        let url = attributes(of: "site", in: view.attributedText)?[.link] as? URL
        XCTAssertEqual(url, URL(string: "https://example.com"))
    }

    func testHtmlPropertyDefaultStyleMatchesMarkdownStyle() {
        let style = MarkdownStyle.defaultStyle
        let view = MarkdownView(frame: .zero, textContainer: nil)
        view.style = style
        view.html = "<p>plain</p>"
        let attrs = attributes(of: "plain", in: view.attributedText)
        XCTAssertEqual((attrs?[.font] as? UIFont)?.pointSize, style.bodyFont.pointSize)
        XCTAssertEqual(attrs?[.foregroundColor] as? UIColor, style.textColor)
    }

    func testLastWriteWinsHtmlAfterMarkdown() {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        view.markdown = "**md**"
        view.html = "<i>html</i>"
        XCTAssertTrue(view.attributedText.string.contains("html"))
        XCTAssertFalse(view.attributedText.string.contains("md"))
    }

    func testLastWriteWinsMarkdownAfterHtml() {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        view.html = "<i>html</i>"
        view.markdown = "back to md"
        XCTAssertTrue(view.attributedText.string.contains("back to md"))
        XCTAssertFalse(view.attributedText.string.contains("html"))
    }
}
