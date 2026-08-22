import XCTest
import UIKit
import CommonMark

/// HTML 渲染测试(CocoaPods 集成路径):与库工程 CommonMarkUITests 的
/// MarkdownViewHtmlTests 相同断言,验证内化 CMKCoreText 在单体 CommonMark 模块下同样工作。
final class MarkdownViewHtmlTests: XCTestCase {

    private func render(_ markdown: String, style: MarkdownStyle = .defaultStyle) -> NSAttributedString {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        view.style = style
        view.markdown = markdown
        return view.attributedText
    }

    private func attributes(of substring: String, in string: NSAttributedString) -> [NSAttributedString.Key: Any]? {
        let range = (string.string as NSString).range(of: substring)
        guard range.location != NSNotFound else { return nil }
        return string.attributes(at: range.location, effectiveRange: nil)
    }

    func testInlineHtmlBoldRendersWithoutTags() {
        let result = render("a <b>bold</b> c")
        XCTAssertTrue(result.string.contains("bold"))
        XCTAssertFalse(result.string.contains("<b>"))
        let font = attributes(of: "bold", in: result)?[.font] as? UIFont
        XCTAssertTrue(font!.fontDescriptor.symbolicTraits.contains(.traitBold))
    }

    func testMarkdownAndHtmlInlineStylesCoexist() {
        let result = render("**bold** and <i>italic</i>")
        let boldFont = attributes(of: "bold", in: result)?[.font] as? UIFont
        XCTAssertTrue(boldFont!.fontDescriptor.symbolicTraits.contains(.traitBold))
        let italicFont = attributes(of: "italic", in: result)?[.font] as? UIFont
        XCTAssertTrue(italicFont!.fontDescriptor.symbolicTraits.contains(.traitItalic))
    }

    func testHtmlAnchorProducesLinkAttribute() {
        let result = render(#"see <a href="https://example.com">site</a>"#)
        let url = attributes(of: "site", in: result)?[.link] as? URL
        XCTAssertEqual(url, URL(string: "https://example.com"))
    }

    func testHtmlDefaultStyleMatchesMarkdownStyle() {
        let style = MarkdownStyle.defaultStyle
        let result = render("<p>plain</p>", style: style)
        let attrs = attributes(of: "plain", in: result)
        XCTAssertEqual((attrs?[.font] as? UIFont)?.pointSize, style.bodyFont.pointSize)
        XCTAssertEqual(attrs?[.foregroundColor] as? UIColor, style.textColor)
    }

    func testMalformedInlineHtmlDoesNotCrash() {
        let result = render("a <span>unclosed")
        XCTAssertTrue(result.string.contains("unclosed"))
    }

    func testHtmlBlockRendersContentWithoutTags() {
        let result = render("<div><p>hello</p></div>")
        XCTAssertTrue(result.string.contains("hello"))
        XCTAssertFalse(result.string.contains("<div>"))
        XCTAssertFalse(result.string.contains("<p>"))
    }

    func testHtmlBlockUnorderedList() {
        let result = render("<ul><li>one</li><li>two</li></ul>")
        XCTAssertTrue(result.string.contains("one"))
        XCTAssertTrue(result.string.contains("two"))
        XCTAssertFalse(result.string.contains("<li>"))
    }

    func testHtmlBlockTable() {
        let result = render("<table><tr><td>a1</td><td>b1</td></tr></table>")
        XCTAssertTrue(result.string.contains("a1"))
        XCTAssertTrue(result.string.contains("b1"))
        XCTAssertFalse(result.string.contains("<td>"))
    }

    func testHtmlBlockFollowedByMarkdownParagraph() {
        let result = render("<div>block</div>\n\nafter")
        XCTAssertTrue(result.string.contains("block"))
        XCTAssertTrue(result.string.contains("after"))
        XCTAssertTrue(result.string.contains("block\n") || result.string.contains("block\n\n"))
    }
}
