#if canImport(UIKit)
import XCTest
import UIKit
@testable import CommonMarkUI

final class MarkdownTableEmbeddedTests: XCTestCase {

    private func makeView(_ markdown: String) -> MarkdownView {
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 320, height: 480), textContainer: nil)
        view.markdown = markdown
        return view
    }

    private func tableModel(in view: MarkdownView) -> MarkdownTableModel? {
        guard case .table(let model) = view.embeddedContents.first?.kind else { return nil }
        return model
    }

    func testTableProducesEmbeddedContent() {
        let view = makeView("| 名称 | 价格 |\n|:-----|------:|\n| 苹果 | **特价** |")
        XCTAssertTrue(view.attributedText.string.contains("\u{FFFC}"))
        XCTAssertFalse(view.attributedText.string.contains("名称")) // 不再渲染 ASCII 表文本
        XCTAssertEqual(view.embeddedContents.count, 1)
        guard let model = tableModel(in: view) else { return XCTFail("应为 table 内容") }
        XCTAssertEqual(model.header.map(\.string), ["名称", "价格"])
        XCTAssertEqual(model.alignmentValues, [.left, .right])
        XCTAssertEqual(model.rows.count, 1)
        XCTAssertEqual(model.rows[0].map(\.string), ["苹果", "特价"])
    }

    func testTableCellPreservesInlineStyles() {
        let view = makeView("| 名称 | 价格 |\n|:-----|------:|\n| 苹果 | **特价** |")
        guard let model = tableModel(in: view) else { return XCTFail("应为 table 内容") }
        let cell = model.rows[0][1]
        let font = cell.attributes(at: 0, effectiveRange: nil)[.font] as? UIFont
        XCTAssertNotNil(font)
        XCTAssertTrue(font!.fontDescriptor.symbolicTraits.contains(.traitBold))
    }

    func testTableCellPreservesLink() {
        let view = makeView("| 列 |\n|---|\n| [链接](https://example.com) |")
        guard let model = tableModel(in: view) else { return XCTFail("应为 table 内容") }
        let url = model.rows[0][0].attributes(at: 0, effectiveRange: nil)[.link] as? URL
        XCTAssertEqual(url, URL(string: "https://example.com"))
    }

    func testEmptyHeaderCellsStillEmbed() {
        // 表头单元格为空的合法表格仍应嵌入(渲染器的 header.isEmpty 守卫针对畸形 AST)
        let view = makeView("| | |\n|-|-|\n| a | b |")
        guard let model = tableModel(in: view) else { return XCTFail("应为 table 内容") }
        XCTAssertEqual(model.header.map(\.string), ["", ""])
        XCTAssertEqual(model.rows.count, 1)
    }

    func testImageInsideTableCellRendersAsAltText() {
        let view = makeView("| 列 |\n|---|\n| ![备选](img.png) |")
        guard let model = tableModel(in: view) else { return XCTFail("应为 table 内容") }
        XCTAssertEqual(model.rows[0][0].string, "备选")
        XCTAssertEqual(view.embeddedContents.count, 1) // 单元格内图片不产生额外嵌入内容
    }
}
#endif
