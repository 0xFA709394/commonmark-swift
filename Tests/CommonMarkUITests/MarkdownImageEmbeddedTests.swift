#if canImport(UIKit)
import XCTest
import UIKit
import CommonMark
@testable import CommonMarkUI

final class MarkdownImageEmbeddedTests: XCTestCase {

    private func makeView(_ markdown: String, width: CGFloat = 320) -> MarkdownView {
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: width, height: 480), textContainer: nil)
        view.markdown = markdown
        return view
    }

    func testImageProducesEmbeddedContent() {
        let view = makeView("![alt text](img.png)")
        XCTAssertTrue(view.attributedText.string.contains("\u{FFFC}"))
        XCTAssertFalse(view.attributedText.string.contains("alt text")) // alt 不再行内渲染
        XCTAssertEqual(view.embeddedContents.count, 1)
        guard case .image(let model) = view.embeddedContents[0].kind else {
            return XCTFail("应为 image 内容")
        }
        XCTAssertEqual(model.altText, "alt text")
        XCTAssertEqual(model.url, URL(string: "img.png"))
    }

    func testImageWidthHeightAttributesParsed() {
        let view = makeView("![a](https://example.com/a.png){width=200 height=100}")
        guard case .image(let model) = view.embeddedContents.first?.kind else {
            return XCTFail("应为 image 内容")
        }
        XCTAssertEqual(model.width?.doubleValue, 200)
        XCTAssertEqual(model.height?.doubleValue, 100)
    }

    func testImageInvalidDestinationHasNilURL() {
        // destination 含空白:linkURL 判定非法(手工构造 AST;解析器不会产出这种 destination)
        let document = Document()
        let paragraph = Paragraph()
        let image = Image("ht tp", nil)
        image.appendChild(Text("a"))
        paragraph.appendChild(image)
        document.appendChild(paragraph)
        let result = AttributedStringRenderer(style: .defaultStyle).renderResult(document)
        guard case .image(let model) = result.embeddedContents.first?.kind else {
            return XCTFail("应为 image 内容")
        }
        XCTAssertNil(model.url)
    }

    func testImageAttachmentOccupiesOwnLine() {
        let view = makeView("前文\n\n![a](img.png)\n\n后文")
        XCTAssertTrue(view.attributedText.string.contains("\n\u{FFFC}\n"))
    }

    func testImageAttachmentWidthIsContentWidth() {
        let view = makeView("![a](img.png)")
        guard let attachment = view.embeddedContents.first?.attachment else {
            return XCTFail("附件应存在")
        }
        // 320 - textContainerInset(8*2) - lineFragmentPadding(5*2) = 294
        XCTAssertEqual(attachment.bounds.width, 294, accuracy: 0.5)
    }
}
#endif
