#if canImport(UIKit)
import XCTest
import UIKit
import CommonMarkUI

final class MarkdownViewListQuoteTests: XCTestCase {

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

    func testUnorderedListMarkerAndIndent() {
        let result = render("- apple\n- banana")
        XCTAssertTrue(result.string.contains("• apple"))
        XCTAssertTrue(result.string.contains("• banana"))
        let ps = attributes(of: "apple", in: result)?[.paragraphStyle] as? NSParagraphStyle
        XCTAssertGreaterThan(ps?.headIndent ?? 0, 0)
    }

    func testOrderedListNumbersIncrement() {
        let result = render("1. one\n2. two")
        XCTAssertTrue(result.string.contains("1. one"))
        XCTAssertTrue(result.string.contains("2. two"))
    }

    func testOrderedListHonorsStartNumber() {
        let result = render("3. three\n4. four")
        XCTAssertTrue(result.string.contains("3. three"))
        XCTAssertTrue(result.string.contains("4. four"))
    }

    func testNestedListIncreasesIndent() {
        let result = render("- a\n  - b")
        let outer = attributes(of: "a", in: result)?[.paragraphStyle] as? NSParagraphStyle
        let inner = attributes(of: "b", in: result)?[.paragraphStyle] as? NSParagraphStyle
        XCTAssertGreaterThan(inner!.headIndent, outer!.headIndent)
    }

    func testTaskListCheckboxes() {
        let result = render("- [x] done\n- [ ] todo")
        XCTAssertTrue(result.string.contains("☑ done"))
        XCTAssertTrue(result.string.contains("☐ todo"))
    }

    func testBlockQuoteBarAndIndent() {
        let style = MarkdownStyle.defaultStyle
        let result = render("> quote", style: style)
        XCTAssertTrue(result.string.contains("▍"))
        let barAttrs = attributes(of: "▍", in: result)
        XCTAssertEqual(barAttrs?[.foregroundColor] as? UIColor, style.quoteBarColor)
        let ps = attributes(of: "quote", in: result)?[.paragraphStyle] as? NSParagraphStyle
        XCTAssertGreaterThan(ps?.headIndent ?? 0, 0)
    }
}
#endif
