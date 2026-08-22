#if canImport(UIKit)
import XCTest
import UIKit
import CommonMark
@testable import CommonMarkUI

final class MarkdownViewLinkImageTests: XCTestCase {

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

    func testLinkAttributeValue() {
        let result = render("[commonmark](https://commonmark.org)")
        let url = attributes(of: "commonmark", in: result)?[.link] as? URL
        XCTAssertEqual(url, URL(string: "https://commonmark.org"))
    }

    func testInvalidLinkDestinationHasNoLinkAttribute() {
        // 手工构造 AST:destination 含空格,URL(string:) 返回 nil → 不加 .link
        let document = Document()
        let paragraph = Paragraph()
        let link = Link("ht tp", nil)
        link.appendChild(Text("label"))
        paragraph.appendChild(link)
        document.appendChild(paragraph)
        let rendered = AttributedStringRenderer(style: .defaultStyle).render(document)
        XCTAssertNil(attributes(of: "label", in: rendered)?[.link])
    }

    func testAutolinkExtensionProducesLink() {
        let result = render("visit www.example.com now")
        let url = attributes(of: "www.example.com", in: result)?[.link] as? URL
        XCTAssertEqual(url, URL(string: "http://www.example.com"))
    }

    func testImageRendersAttachment() {
        let result = render("![alt text](img.png)")
        XCTAssertTrue(result.string.contains("\u{FFFC}"))
        XCTAssertFalse(result.string.contains("alt text"))
    }

    func testHtmlInlineRenderedAsFormattedText() {
        // HTML 行内标签交给内化的 CMKCoreText builder 渲染,不再原样显示标签
        let result = render("a <b>bold</b> c")
        XCTAssertFalse(result.string.contains("<b>"))
        XCTAssertTrue(result.string.contains("bold"))
    }

    func testOnLinkTapReturningTrueIntercepts() {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        var tapped: URL?
        view.onLinkTap = { url in tapped = url; return true }
        let url = URL(string: "https://example.com")!
        let shouldOpen = view.textView(
            view, shouldInteractWith: url, in: NSRange(location: 0, length: 1),
            interaction: .invokeDefaultAction)
        XCTAssertEqual(tapped, url)
        XCTAssertFalse(shouldOpen)
    }

    func testOnLinkTapReturningFalseFallsThrough() {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        view.onLinkTap = { _ in false }
        let shouldOpen = view.textView(
            view, shouldInteractWith: URL(string: "https://example.com")!,
            in: NSRange(location: 0, length: 1), interaction: .invokeDefaultAction)
        XCTAssertTrue(shouldOpen)
    }

    func testNoHandlerUsesDefaultBehavior() {
        let view = MarkdownView(frame: .zero, textContainer: nil)
        let shouldOpen = view.textView(
            view, shouldInteractWith: URL(string: "https://example.com")!,
            in: NSRange(location: 0, length: 1), interaction: .invokeDefaultAction)
        XCTAssertTrue(shouldOpen)
    }
}
#endif
