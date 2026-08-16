#if canImport(UIKit)
import XCTest
import UIKit
import CommonMark
import CommonMarkUI

final class MarkdownViewCoreTests: XCTestCase {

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

    func testHeadingUsesHeadingFontLadder() {
        let style = MarkdownStyle.defaultStyle
        let result = render("# Title\n\nbody", style: style)
        let titleFont = attributes(of: "Title", in: result)?[.font] as? UIFont
        let bodyFont = attributes(of: "body", in: result)?[.font] as? UIFont
        XCTAssertEqual(titleFont?.pointSize, style.headingFonts[0].pointSize)
        XCTAssertEqual(bodyFont?.pointSize, style.bodyFont.pointSize)
        XCTAssertGreaterThan(titleFont!.pointSize, bodyFont!.pointSize)
    }

    func testStrongEmphasisAndNestedTraits() {
        let result = render("**bold** *italic* ***both***")
        let boldFont = attributes(of: "bold", in: result)?[.font] as? UIFont
        XCTAssertTrue(boldFont!.fontDescriptor.symbolicTraits.contains(.traitBold))
        let italicFont = attributes(of: "italic", in: result)?[.font] as? UIFont
        XCTAssertTrue(italicFont!.fontDescriptor.symbolicTraits.contains(.traitItalic))
        let bothFont = attributes(of: "both", in: result)?[.font] as? UIFont
        XCTAssertTrue(bothFont!.fontDescriptor.symbolicTraits.contains(.traitBold))
        XCTAssertTrue(bothFont!.fontDescriptor.symbolicTraits.contains(.traitItalic))
    }

    func testInlineCodeUsesCodeFontAndBackground() {
        let style = MarkdownStyle.defaultStyle
        let result = render("a `code` b", style: style)
        let attrs = attributes(of: "code", in: result)
        XCTAssertEqual((attrs?[.font] as? UIFont)?.fontName, style.codeFont.fontName)
        XCTAssertEqual(attrs?[.backgroundColor] as? UIColor, style.codeBackgroundColor)
    }

    func testParagraphSpacingAttribute() {
        let style = MarkdownStyle.defaultStyle
        let result = render("first\n\nsecond", style: style)
        let paragraphStyle = attributes(of: "first", in: result)?[.paragraphStyle] as? NSParagraphStyle
        XCTAssertEqual(paragraphStyle?.paragraphSpacing, style.paragraphSpacing)
    }

    func testSoftAndHardLineBreak() {
        let result = render("a\nb  \nc")
        XCTAssertTrue(result.string.contains("a\nb\nc"))
    }

    func testThematicBreakRendersDividerLine() {
        let result = render("a\n\n---\n\nb")
        XCTAssertTrue(result.string.contains("────"))
    }

    func testFencedCodeBlockUsesCodeFontAndNoTrailingNewline() {
        let style = MarkdownStyle.defaultStyle
        let result = render("```\nlet x = 1\n```", style: style)
        let font = attributes(of: "let x = 1", in: result)?[.font] as? UIFont
        XCTAssertEqual(font?.fontName, style.codeFont.fontName)
        XCTAssertFalse(result.string.hasSuffix("\n"))
    }
}
#endif
