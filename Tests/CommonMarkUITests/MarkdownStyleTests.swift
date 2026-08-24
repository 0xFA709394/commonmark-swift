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

    /// copy() 必须产出独立快照:异步渲染在后台线程全程只读快照,与原实例隔离。
    func testCopyProducesIndependentSnapshot() {
        let style = MarkdownStyle.defaultStyle
        style.bodyFont = .systemFont(ofSize: 23)
        style.linkColor = .purple
        style.tableCellPadding = 11
        guard let copy = style.copy() as? MarkdownStyle else {
            XCTFail("copy() 应返回 MarkdownStyle 实例")
            return
        }
        XCTAssertFalse(copy === style, "copy 应为新实例(渲染快照)")
        XCTAssertEqual(copy.bodyFont, style.bodyFont)
        XCTAssertEqual(copy.headingFonts, style.headingFonts)
        XCTAssertEqual(copy.linkColor, .purple)
        XCTAssertEqual(copy.tableCellPadding, 11)
        // 修改原实例不影响快照
        style.linkColor = .orange
        style.tableCellPadding = 99
        XCTAssertEqual(copy.linkColor, .purple, "快照应与原实例隔离")
        XCTAssertEqual(copy.tableCellPadding, 11, "快照应与原实例隔离")
    }
}
#endif
