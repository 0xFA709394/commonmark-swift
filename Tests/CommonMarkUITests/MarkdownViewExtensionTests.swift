#if canImport(UIKit)
import XCTest
import UIKit
import CommonMarkUI

final class MarkdownViewExtensionTests: XCTestCase {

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

    func testStrikethroughAttribute() {
        let result = render("~~gone~~")
        let value = attributes(of: "gone", in: result)?[.strikethroughStyle] as? Int
        XCTAssertEqual(value, NSUnderlineStyle.single.rawValue)
    }

    func testInsUnderlineAttribute() {
        let result = render("++new++")
        let value = attributes(of: "new", in: result)?[.underlineStyle] as? Int
        XCTAssertEqual(value, NSUnderlineStyle.single.rawValue)
    }

    func testTableRendersAsEmbeddedView() {
        let result = render("| Left | Right |\n|:-----|------:|\n| a | b |")
        XCTAssertTrue(result.string.contains("\u{FFFC}"))
        XCTAssertFalse(result.string.contains("| Left |")) // 不再渲染 ASCII 表
        XCTAssertFalse(result.string.contains("─"))
    }

    func testAlertTitleColoredByType() {
        let result = render("> [!NOTE]\n> hello")
        XCTAssertTrue(result.string.contains("Note"))
        let color = attributes(of: "Note", in: result)?[.foregroundColor] as? UIColor
        XCTAssertEqual(color, .systemBlue)
        XCTAssertTrue(result.string.contains("hello"))
    }

    func testFootnoteSuperscriptAndDefinitionList() {
        let result = render("text[^a]\n\n[^a]: note")
        XCTAssertTrue(result.string.contains("[^1]"))
        let offset = attributes(of: "[^1]", in: result)?[.baselineOffset] as? CGFloat
        XCTAssertGreaterThan(offset ?? 0, 0)
        XCTAssertTrue(result.string.contains("[^1]: note"))
    }

    func testYamlFrontMatterNotRendered() {
        let result = render("---\nkey: value\n---\n\nbody")
        XCTAssertFalse(result.string.contains("key"))
        XCTAssertTrue(result.string.contains("body"))
    }
}
#endif
