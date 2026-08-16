#if canImport(UIKit)
import XCTest
import UIKit
@testable import CommonMarkUI

final class MarkdownTableViewTests: XCTestCase {

    private let style = MarkdownStyle.defaultStyle

    private func cell(_ text: String, link: URL? = nil) -> NSAttributedString {
        var attributes: [NSAttributedString.Key: Any] = [
            .font: style.bodyFont,
            .foregroundColor: style.textColor,
        ]
        if let link { attributes[.link] = link }
        return NSAttributedString(string: text, attributes: attributes)
    }

    private func makeModel(
        header: [String] = ["名称", "价格"],
        rows: [[String]] = [["苹果", "3.5"]]
    ) -> MarkdownTableModel {
        MarkdownTableModel(
            header: header.map { cell($0) },
            alignmentValues: header.map { _ in .natural },
            rows: rows.map { $0.map { cell($0) } })
    }

    // MARK: - 布局算法

    func testNarrowTableStretchesToContainerWidth() {
        let layout = MarkdownTableView.computeLayout(
            model: makeModel(), style: style, containerWidth: 300)
        XCTAssertFalse(layout.scrollsHorizontally)
        XCTAssertEqual(layout.gridSize.width, 300, accuracy: 0.5)
        XCTAssertEqual(layout.columnWidths.count, 2)
        XCTAssertEqual(layout.rowHeights.count, 2) // 表头 + 1 数据行
    }

    func testWideTableScrollsHorizontally() {
        // 不可拆分的超长单词:列宽无法压缩到最小宽以下 → 开启横向滚动
        let longWord = String(repeating: "a", count: 100)
        let model = makeModel(
            header: [longWord, longWord],
            rows: [[longWord, longWord]])
        let layout = MarkdownTableView.computeLayout(
            model: model, style: style, containerWidth: 300)
        XCTAssertTrue(layout.scrollsHorizontally)
        XCTAssertGreaterThan(layout.gridSize.width, 300)
    }

    func testMultilineCellIncreasesRowHeight() {
        let single = MarkdownTableView.computeLayout(
            model: makeModel(), style: style, containerWidth: 300)
        let tall = MarkdownTableView.computeLayout(
            model: makeModel(rows: [["一行\n两行\n三行", "3.5"]]), style: style, containerWidth: 300)
        XCTAssertGreaterThan(tall.rowHeights[1], single.rowHeights[1])
        XCTAssertEqual(
            tall.gridSize.height,
            tall.rowHeights.reduce(0, +) + style.tableBorderWidth * 3, accuracy: 0.5)
    }

    // MARK: - 视图构建

    func testViewBuildsLabelsAndBorders() {
        let view = MarkdownTableView(model: makeModel(), style: style)
        // 2 列 2 行 → 4 个 label;边框 (2+1)+(2+1) = 6 条
        XCTAssertEqual(view.labelCountForTesting, 4)
        XCTAssertEqual(view.borderCountForTesting, 6)
    }

    func testHeaderLabelIsBold() {
        let view = MarkdownTableView(model: makeModel(), style: style)
        let headerText = view.headerLabelAttributedTextForTesting(at: 0)
        let font = headerText?.attributes(at: 0, effectiveRange: nil)[.font] as? UIFont
        XCTAssertNotNil(font)
        XCTAssertTrue(font!.fontDescriptor.symbolicTraits.contains(.traitBold))
    }

    func testPreferredHeightMatchesComputedLayout() {
        let model = makeModel()
        let view = MarkdownTableView(model: model, style: style)
        let layout = MarkdownTableView.computeLayout(model: model, style: style, containerWidth: 300)
        XCTAssertEqual(view.preferredHeight(forWidth: 300), layout.gridSize.height, accuracy: 0.5)
    }

    // MARK: - 链接点击

    func testLinkLabelTapExtractsURL() {
        let label = LinkLabel()
        label.frame = CGRect(x: 0, y: 0, width: 200, height: 24)
        label.attributedText = cell("点击这里", link: URL(string: "https://example.com"))
        label.layoutIfNeeded()
        var tapped: URL?
        label.onLinkTap = { tapped = $0 }
        label.tap(at: CGPoint(x: 20, y: 12))
        XCTAssertEqual(tapped, URL(string: "https://example.com"))
    }

    func testLinkLabelTapOutsideTextDoesNothing() {
        let label = LinkLabel()
        label.frame = CGRect(x: 0, y: 0, width: 200, height: 24)
        label.attributedText = cell("短", link: URL(string: "https://example.com"))
        label.layoutIfNeeded()
        var tapped: URL?
        label.onLinkTap = { tapped = $0 }
        label.tap(at: CGPoint(x: 190, y: 12))
        XCTAssertNil(tapped)
    }
}
#endif
