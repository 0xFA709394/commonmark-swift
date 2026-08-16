#if canImport(UIKit)
import XCTest
import UIKit
@testable import CommonMarkUI

final class MarkdownViewEmbeddedTests: XCTestCase {

    private func makeView(_ markdown: String, width: CGFloat = 320) -> MarkdownView {
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: width, height: 600), textContainer: nil)
        view.markdown = markdown
        view.layoutIfNeeded()
        return view
    }

    private func firstImageView(in view: MarkdownView) -> MarkdownImageView? {
        view.subviews.compactMap { $0 as? MarkdownImageView }.first
    }

    private func makeTestImage() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 4, height: 2)).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 4, height: 2))
        }
    }

    func testTableAndImageCreateSubviews() {
        let view = makeView("| A |\n|---|\n| 1 |\n\n![alt](img.png)")
        XCTAssertEqual(view.subviews.compactMap { $0 as? MarkdownTableView }.count, 1)
        XCTAssertEqual(view.subviews.compactMap { $0 as? MarkdownImageView }.count, 1)
    }

    func testEmbeddedViewFrameMatchesAttachmentRect() {
        let view = makeView("前文段落。\n\n![alt](img.png)")
        let imageView = firstImageView(in: view)!
        XCTAssertFalse(imageView.frame.isEmpty)

        var attachmentRange = NSRange(location: NSNotFound, length: 0)
        view.textStorage.enumerateAttribute(
            .attachment, in: NSRange(location: 0, length: view.textStorage.length)
        ) { value, range, _ in
            if value is EmbeddedTextAttachment { attachmentRange = range }
        }
        XCTAssertNotEqual(attachmentRange.location, NSNotFound)
        let glyphRange = view.layoutManager.glyphRange(
            forCharacterRange: attachmentRange, actualCharacterRange: nil)
        var rect = view.layoutManager.boundingRect(forGlyphRange: glyphRange, in: view.textContainer)
        rect.origin.x += view.textContainerInset.left
        rect.origin.y += view.textContainerInset.top
        XCTAssertEqual(imageView.frame.origin.x, rect.origin.x, accuracy: 1)
        XCTAssertEqual(imageView.frame.origin.y, rect.origin.y, accuracy: 1)
        XCTAssertEqual(imageView.frame.width, rect.width, accuracy: 1)
    }

    func testImageHeightUpdatesAfterLoad() {
        let loader = StubImageLoader()
        loader.image = makeTestImage()
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 320, height: 600), textContainer: nil)
        view.imageLoader = loader
        view.markdown = "![alt](https://example.com/a.png)"
        view.layoutIfNeeded()
        let imageView = firstImageView(in: view)!
        XCTAssertEqual(imageView.frame.height, 120, accuracy: 1) // 占位高度
        imageView.load() // 同步桩 → loaded → onSizeChange → 高度回填
        XCTAssertEqual(imageView.frame.height, 147, accuracy: 1) // 294 / (4/2)
    }

    func testRerenderRemovesOldSubviews() {
        let view = makeView("![a](img.png)")
        XCTAssertNotNil(firstImageView(in: view))
        view.markdown = "纯文本"
        view.layoutIfNeeded()
        XCTAssertNil(firstImageView(in: view))
    }

    func testCustomViewProviderIsUsed() {
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 320, height: 600), textContainer: nil)
        let custom = UIView()
        view.imageViewProvider = { _ in custom }
        view.markdown = "![a](img.png)"
        XCTAssertTrue(custom.superview === view)
    }

    func testImageTapCallback() {
        let loader = StubImageLoader()
        loader.image = makeTestImage()
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 320, height: 600), textContainer: nil)
        view.imageLoader = loader
        var tapped: (url: URL?, alt: String)?
        view.onImageTap = { tapped = ($0, $1) }
        view.markdown = "![alt](img.png)"
        view.layoutIfNeeded()
        let imageView = firstImageView(in: view)!
        imageView.load()
        imageView.handleTap()
        XCTAssertEqual(tapped?.alt, "alt")
        XCTAssertEqual(tapped?.url, URL(string: "img.png"))
    }
}
#endif
