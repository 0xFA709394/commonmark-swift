#if canImport(UIKit)
import XCTest
import UIKit
import CommonMarkUI

final class MarkdownStyleTests: XCTestCase {

    func testDefaultStyleValues() {
        let style = MarkdownStyle.defaultStyle
        XCTAssertEqual(style.headingFonts.count, 6)
        XCTAssertEqual(style.textColor, .label)
        XCTAssertEqual(style.secondaryTextColor, .secondaryLabel)
        XCTAssertEqual(style.linkColor, .systemBlue)
        XCTAssertEqual(style.codeBackgroundColor, .secondarySystemBackground)
        XCTAssertEqual(style.quoteBarColor, .systemGray)
        XCTAssertEqual(style.quoteIndent, 12)
        XCTAssertEqual(style.paragraphSpacing, 8)
        XCTAssertEqual(style.lineSpacing, 2)
        XCTAssertNil(style.checkboxCheckedImage)
        XCTAssertNil(style.checkboxUncheckedImage)
        XCTAssertGreaterThan(style.headingFonts[0].pointSize, style.bodyFont.pointSize)
    }

    func testEmbeddedViewStyleDefaults() {
        let style = MarkdownStyle.defaultStyle
        XCTAssertEqual(style.tableBorderColor, .separator)
        XCTAssertGreaterThan(style.tableBorderWidth, 0)
        XCTAssertEqual(style.tableCellPadding, 8)
        XCTAssertEqual(style.tableHeaderBackgroundColor, .secondarySystemBackground)
        XCTAssertEqual(style.imagePlaceholderColor, .secondarySystemBackground)
        XCTAssertEqual(style.imageCornerRadius, 6)
        XCTAssertEqual(style.imagePlaceholderHeight, 120)
        XCTAssertEqual(style.maxImageHeight, 400)
    }
}
#endif
