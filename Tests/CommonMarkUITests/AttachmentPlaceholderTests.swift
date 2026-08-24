#if canImport(UIKit)
import XCTest
import UIKit
@testable import CommonMarkUI

final class AttachmentPlaceholderTests: XCTestCase {

    func testPlaceholderImageNonNilForKnownIcons() {
        for icon in ["play.fill", "link", "square.dashed", "photo"] {
            let img = AttachmentPlaceholder.image(
                size: CGSize(width: 100, height: 100), icon: icon,
                tint: .secondaryLabel, label: nil)
            XCTAssertNotNil(img, "nil placeholder for icon \(icon)")
            XCTAssertEqual(img?.size, CGSize(width: 100, height: 100))
        }
    }

    func testPlaceholderFallsBackWhenSFSymbolMissing() {
        // 不存在的 SF Symbol 名:不应崩溃,回退为纯底色图(仍非 nil)
        let img = AttachmentPlaceholder.image(
            size: CGSize(width: 64, height: 48), icon: "this.does.not.exist",
            tint: .secondaryLabel, label: nil)
        XCTAssertNotNil(img)
    }

    func testPlaceholderZeroSizeUsesDefault() {
        let img = AttachmentPlaceholder.image(
            size: .zero, icon: "play.fill", tint: .secondaryLabel, label: nil)
        XCTAssertNotNil(img)
        XCTAssertGreaterThan(img!.size.width, 0)
    }

    // MARK: - 子类占位图

    private func attachment(in html: String) -> NSTextAttachment? {
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 390, height: 800), textContainer: nil)
        view.html = html
        guard let text = view.attributedText else { return nil }
        var found: NSTextAttachment?
        text.enumerateAttribute(.attachment, in: NSRange(location: 0, length: text.length)) { value, _, stop in
            if let att = value as? NSTextAttachment {
                found = att
                stop.pointee = true
            }
        }
        return found
    }

    func testVideoAttachmentHasPlaceholderImage() {
        let att = attachment(in: #"<video width="320" height="240" src="https://example.com/v.mp4"></video>"#)
        XCTAssertNotNil(att)
        XCTAssertNotNil(att?.image, "video attachment has no placeholder image")
        let bounds = att?.attachmentBounds(
            for: nil, proposedLineFragment: .zero, glyphPosition: .zero, characterIndex: 0) ?? .zero
        XCTAssertEqual(bounds.size, CGSize(width: 320, height: 240))
    }

    func testIframeAttachmentHasPlaceholderImage() {
        let att = attachment(in: #"<iframe width="640" height="360" src="https://youtube.com/embed/x"></iframe>"#)
        XCTAssertNotNil(att)
        XCTAssertNotNil(att?.image, "iframe attachment has no placeholder image")
    }

    func testObjectAttachmentHasPlaceholderImage() {
        let att = attachment(in: #"<object width="100" height="50" src="https://example.com/o.swf"></object>"#)
        XCTAssertNotNil(att)
        XCTAssertNotNil(att?.image, "object attachment has no placeholder image")
    }

    func testRemoteImageShowsPlaceholderBeforeLoad() {
        let att = attachment(in: #"<img width="80" height="60" src="https://example.com/remote.png">"#)
        XCTAssertNotNil(att)
        // 远程图片本期不加载,但应有占位图(非 nil),尺寸跟随 displaySize
        XCTAssertNotNil(att?.image, "remote image has no placeholder before load")
    }

    /// 远程图占位应缓存复用:image getter 每次调用不得重新离屏渲染。
    func testRemoteImagePlaceholderIsCachedAcrossGetterCalls() {
        let att = attachment(in: #"<img width="80" height="60" src="https://example.com/remote.png">"#) as? ImageTextAttachment
        XCTAssertNotNil(att)
        let first = att?.image
        let second = att?.image
        XCTAssertNotNil(first)
        XCTAssertTrue(first === second, "远程图占位应缓存复用,避免每次 getter 离屏重绘")
    }

    /// displaySize 变化后占位图必须按新尺寸重建(缓存失效)。
    func testRemoteImagePlaceholderRebuildsWhenDisplaySizeChanges() {
        let att = attachment(in: #"<img width="80" height="60" src="https://example.com/remote.png">"#) as? ImageTextAttachment
        XCTAssertNotNil(att)
        let first = att?.image
        att?.displaySize = CGSize(width: 40, height: 30)
        let resized = att?.image
        XCTAssertNotNil(resized)
        XCTAssertFalse(resized === first, "displaySize 变化后占位图应重建")
        XCTAssertEqual(resized?.size, CGSize(width: 40, height: 30))
    }

    // MARK: - contentURL → .link

    func testAttachmentContentURLBecomesLinkAttribute() {
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 390, height: 800), textContainer: nil)
        view.html = #"<video width="320" height="240" src="https://example.com/v.mp4"></video>"#
        guard let s = view.attributedText else { XCTFail("nil attributedText"); return }
        var foundLink: URL?
        s.enumerateAttribute(.link, in: NSRange(location: 0, length: s.length)) { value, _, _ in
            if let url = value as? URL { foundLink = url }
        }
        XCTAssertEqual(foundLink?.absoluteString, "https://example.com/v.mp4")
    }

    func testExistingLinkOnRunNotOverwritten() {
        // 行内 HTML <a> 包裹的附件:run 已有 .link,不应被 contentURL 覆盖
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 390, height: 800), textContainer: nil)
        view.html = #"<a href="https://anchor.example.com"><img width="40" height="40" src="https://example.com/i.png"></a>"#
        guard let s = view.attributedText else { XCTFail("nil attributedText"); return }
        var links = [URL]()
        s.enumerateAttribute(.link, in: NSRange(location: 0, length: s.length)) { value, _, _ in
            if let url = value as? URL { links.append(url) }
        }
        // 期望保留 anchor 链接(image 的 contentURL 不覆盖)
        XCTAssertTrue(links.contains(URL(string: "https://anchor.example.com")!))
    }
}
#endif
