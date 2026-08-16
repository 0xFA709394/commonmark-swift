#if canImport(UIKit)
import XCTest
import UIKit
@testable import CommonMarkUI

/// 同步桩加载器(协议要求主线程回调,测试直接在主线程同步回调)。
final class StubImageLoader: MarkdownImageLoader {
    var image: UIImage?
    var callCount = 0
    func loadImage(for url: URL, completion: @escaping (UIImage?) -> Void) {
        callCount += 1
        completion(image)
    }
}

final class MarkdownImageViewTests: XCTestCase {

    private let style = MarkdownStyle.defaultStyle

    private func makeImage(width: CGFloat = 4, height: CGFloat = 2) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: width, height: height)).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    private func makeModel(
        url: String = "https://example.com/a.png",
        alt: String = "alt",
        width: CGFloat? = nil,
        height: CGFloat? = nil
    ) -> MarkdownImageModel {
        MarkdownImageModel(
            url: URL(string: url), altText: alt,
            width: width.map { NSNumber(value: $0) },
            height: height.map { NSNumber(value: $0) })
    }

    // MARK: - 尺寸规则(纯函数)

    func testDisplaySizeBothAttributes() {
        let size = MarkdownImageView.displaySize(
            attributeWidth: 200, attributeHeight: 100,
            loadedImageSize: nil, containerWidth: 320,
            placeholderHeight: 120, maxHeight: 400)
        XCTAssertEqual(size, CGSize(width: 200, height: 100))
    }

    func testDisplaySizeOnlyHeight() {
        let size = MarkdownImageView.displaySize(
            attributeWidth: nil, attributeHeight: 100,
            loadedImageSize: nil, containerWidth: 320,
            placeholderHeight: 120, maxHeight: 400)
        XCTAssertEqual(size, CGSize(width: 320, height: 100))
    }

    func testDisplaySizeOnlyWidthUnloadedUsesPlaceholder() {
        let size = MarkdownImageView.displaySize(
            attributeWidth: 200, attributeHeight: nil,
            loadedImageSize: nil, containerWidth: 320,
            placeholderHeight: 120, maxHeight: 400)
        XCTAssertEqual(size, CGSize(width: 200, height: 120))
    }

    func testDisplaySizeOnlyWidthLoadedScalesByAspect() {
        let size = MarkdownImageView.displaySize(
            attributeWidth: 200, attributeHeight: nil,
            loadedImageSize: CGSize(width: 4, height: 2), containerWidth: 320,
            placeholderHeight: 120, maxHeight: 400)
        XCTAssertEqual(size, CGSize(width: 200, height: 100))
    }

    func testDisplaySizeNoAttributesLoadedFitsContainer() {
        let size = MarkdownImageView.displaySize(
            attributeWidth: nil, attributeHeight: nil,
            loadedImageSize: CGSize(width: 4, height: 2), containerWidth: 320,
            placeholderHeight: 120, maxHeight: 400)
        XCTAssertEqual(size, CGSize(width: 320, height: 160))
    }

    func testDisplaySizeUnloadedUsesPlaceholder() {
        let size = MarkdownImageView.displaySize(
            attributeWidth: nil, attributeHeight: nil,
            loadedImageSize: nil, containerWidth: 320,
            placeholderHeight: 120, maxHeight: 400)
        XCTAssertEqual(size, CGSize(width: 320, height: 120))
    }

    func testDisplaySizeAttributeWidthCappedByContainer() {
        let size = MarkdownImageView.displaySize(
            attributeWidth: 500, attributeHeight: 100,
            loadedImageSize: nil, containerWidth: 320,
            placeholderHeight: 120, maxHeight: 400)
        XCTAssertEqual(size, CGSize(width: 320, height: 100))
    }

    func testDisplaySizeCappedByMaxHeight() {
        let size = MarkdownImageView.displaySize(
            attributeWidth: nil, attributeHeight: nil,
            loadedImageSize: CGSize(width: 1, height: 10), containerWidth: 320,
            placeholderHeight: 120, maxHeight: 400)
        XCTAssertEqual(size, CGSize(width: 320, height: 400))
    }

    // MARK: - 视图行为

    func testLoadSuccessShowsImageAndNotifiesSizeChange() {
        let loader = StubImageLoader()
        loader.image = makeImage()
        let view = MarkdownImageView(model: makeModel(), style: style, loader: loader)
        var sizeChanged = 0
        view.onSizeChange = { sizeChanged += 1 }
        view.load()
        XCTAssertEqual(loader.callCount, 1)
        XCTAssertEqual(sizeChanged, 1)
        XCTAssertFalse(view.imageViewForTesting.isHidden)
        // 加载后高度按宽高比:294 / (4/2) = 147
        XCTAssertEqual(view.preferredHeight(forWidth: 294), 147, accuracy: 0.5)
    }

    func testLoadFailureShowsFailureAndTapRetries() {
        let loader = StubImageLoader() // image = nil → 失败
        let view = MarkdownImageView(model: makeModel(), style: style, loader: loader)
        view.load()
        XCTAssertFalse(view.failureLabelForTesting.isHidden)
        view.handleTap() // 失败态点击 → 重试
        XCTAssertEqual(loader.callCount, 2)
    }

    func testNilURLShowsFailureImmediately() {
        let loader = StubImageLoader()
        let view = MarkdownImageView(
            model: MarkdownImageModel(url: nil, altText: "alt", width: nil, height: nil),
            style: style, loader: loader)
        view.load()
        XCTAssertEqual(loader.callCount, 0) // 无 URL 不发起加载
        XCTAssertFalse(view.failureLabelForTesting.isHidden)
    }

    func testTapOnLoadedImageFiresOnTap() {
        let loader = StubImageLoader()
        loader.image = makeImage()
        let view = MarkdownImageView(model: makeModel(), style: style, loader: loader)
        var tapped = false
        view.onTap = { tapped = true }
        view.handleTap() // 未加载:不触发
        XCTAssertFalse(tapped)
        view.load()
        view.handleTap()
        XCTAssertTrue(tapped)
    }
}
#endif
