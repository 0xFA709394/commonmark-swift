import XCTest
import UIKit
import CommonMark

/// markdown + HTML 混排渲染测试:图片保留、链接图、带尺寸图、嵌套强调、code 字面量等。
final class MixedContentRenderTests: XCTestCase {

    private func render(_ markdown: String) -> NSAttributedString {
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 390, height: 800), textContainer: nil)
        view.markdown = markdown
        return view.attributedText
    }

    private func attachments(in string: NSAttributedString) -> [NSTextAttachment] {
        var result: [NSTextAttachment] = []
        string.enumerateAttribute(.attachment, in: NSRange(location: 0, length: string.length)) { value, _, _ in
            if let att = value as? NSTextAttachment { result.append(att) }
        }
        return result
    }

    private func traits(of substring: String, in string: NSAttributedString) -> UIFontDescriptor.SymbolicTraits? {
        let range = (string.string as NSString).range(of: substring)
        guard range.location != NSNotFound else { return nil }
        return (string.attribute(.font, at: range.location, effectiveRange: nil) as? UIFont)?
            .fontDescriptor.symbolicTraits
    }

    /// 图片在混排段落保留为附件(带尺寸)。
    func testMixedParagraphImagePreservedWithSize() {
        let s = render("![alt](https://example.com/a.png){width=100 height=50} and <b>bold</b>")
        let atts = attachments(in: s)
        XCTAssertFalse(atts.isEmpty, "混排段落图片应保留为附件,不应退化为 alt 文本")
        let bounds = atts.first?.attachmentBounds(
            for: nil, proposedLineFragment: .zero, glyphPosition: .zero, characterIndex: 0)
        XCTAssertEqual(bounds?.size, CGSize(width: 100, height: 50))
    }

    /// 链接图:图片保留且带链接。
    func testLinkedImagePreservesLink() {
        let s = render("[![alt](https://example.com/a.png)](https://example.com) <b>x</b>")
        let atts = attachments(in: s)
        XCTAssertFalse(atts.isEmpty)
        var linkOnImage = false
        s.enumerateAttribute(.link, in: NSRange(location: 0, length: s.length)) { value, range, _ in
            if value != nil, s.attribute(.attachment, at: range.location, effectiveRange: nil) != nil {
                linkOnImage = true
            }
        }
        XCTAssertTrue(linkOnImage, "链接图的附件 run 应带 .link")
    }

    /// 无 URL 图片退化为 alt 文本。
    func testImageWithoutURLFallsBackToAltText() {
        let s = render("![just alt]() <b>x</b>")
        XCTAssertTrue(s.string.contains("just alt"))
        XCTAssertTrue(attachments(in: s).isEmpty, "无 URL 图片应退化为 alt 文本")
    }

    /// 嵌套强调含 HTML 全段加粗。
    func testNestedEmphasisWithHtmlAllBold() {
        let s = render("**bold <b>html</b> end**")
        XCTAssertEqual(traits(of: "bold html end", in: s)?.contains(.traitBold), true)
    }

    /// code 内 HTML 标签按字面等宽显示(不解析为 HTML)。
    func testCodeSpanShowsHtmlTagsLiterally() {
        let s = render("code `<b>not bold</b>` end")
        XCTAssertTrue(s.string.contains("<b>not bold</b>"))
        let traits = traits(of: "<b>not bold</b>", in: s)
        XCTAssertFalse(traits?.contains(.traitBold) ?? false, "code 内标签不应加粗")
    }

    /// 表格单元格内联 HTML 应渲染(加粗),而非字面显示标签。
    func testTableCellInlineHtmlRenders() {
        let view = MarkdownView(frame: CGRect(x: 0, y: 0, width: 390, height: 800), textContainer: nil)
        view.markdown = "| a <b>bold</b> | c |\n|---|---|\n| 1 | 2 |"
        guard let cell = view.renderedTableModels.first?.header.first else { XCTFail("无表格"); return }
        XCTAssertFalse(cell.string.contains("<b>"), "cell 不应字面显示 HTML 标签")
        var hasBold = false
        cell.enumerateAttribute(.font, in: NSRange(location: 0, length: cell.length)) { value, range, _ in
            let sub = (cell.string as NSString).substring(with: range)
            if sub == "bold", let f = value as? UIFont,
                f.fontDescriptor.symbolicTraits.contains(.traitBold) {
                hasBold = true
            }
        }
        XCTAssertTrue(hasBold, "cell 内 <b> 应渲染为加粗")
    }

    /// 混排段落脚注引用应上标化(字号小于正文),非全号字面。
    func testFootnoteReferenceSuperscriptInMixedParagraph() {
        let s = render("text[^1] and <b>bold</b>\n\n[^1]: note")
        let range = (s.string as NSString).range(of: "[^1]")
        XCTAssertNotEqual(range.location, NSNotFound, "脚注引用应渲染")
        let font = s.attribute(.font, at: range.location, effectiveRange: nil) as? UIFont
        let bodyFont = MarkdownStyle.defaultStyle.bodyFont
        XCTAssertNotNil(font)
        XCTAssertLessThan(font!.pointSize, bodyFont.pointSize, "脚注引用应上标小号(字号 < 正文)")
    }

    /// 裸 <mark> 应有默认高亮背景(Safari 一致;上游 DTCoreText 未含,本库增强)。
    func testBareMarkHasHighlightBackground() {
        let s = render("a <mark>hi</mark> b")
        let range = (s.string as NSString).range(of: "hi")
        XCTAssertNotEqual(range.location, NSNotFound)
        let bg = s.attribute(.backgroundColor, at: range.location, effectiveRange: nil) as? UIColor
        XCTAssertNotNil(bg, "裸 <mark> 应有默认高亮背景")
    }
    /// HTML 列表符号与内容间隔应紧凑(回归:textLists 元数据曾致 TextKit 把内容推到 ~250pt)。
    func testHtmlListMarkerContentGapIsTight() {
        let gap = Self.measureFirstListItemGap("<ol><li>first item</li></ol>")
        XCTAssertNotNil(gap)
        XCTAssertLessThan(gap!, 60, "有序列表符号-内容间隔应 < 60pt")
    }

    /// 入窗渲染 + 像素聚类,返回首个列表项的符号右缘到内容左缘的间隔(pt)。
    private static func measureFirstListItemGap(_ html: String) -> CGFloat? {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 200))
        let view = MarkdownView(frame: window.bounds)
        window.addSubview(view)
        window.makeKeyAndVisible()
        view.html = html
        view.setNeedsLayout()
        let deadline = Date().addingTimeInterval(0.6)
        while Date() < deadline { RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.02)) }
        UIGraphicsBeginImageContextWithOptions(view.bounds.size, true, 1.0)
        view.drawHierarchy(in: view.bounds, afterScreenUpdates: true)
        let img = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        guard let cg = img?.cgImage, let prov = cg.dataProvider, let raw = prov.data else { return nil }
        let ptr = CFDataGetBytePtr(raw)!; let w = cg.width; let h = cg.height; let bpp = 4
        func dark(_ x: Int, _ y: Int) -> Bool {
            let off = y*w*bpp+x*bpp
            return Int(ptr[off])+Int(ptr[off+1])+Int(ptr[off+2]) < 350
        }
        for y in 0..<h {
            var xs: [Int] = []
            for x in 0..<w where dark(x, y) { xs.append(x) }
            guard xs.count > 3 else { continue }
            var clusters: [[Int]] = []
            for x in xs.sorted() {
                if let last = clusters.last, let l = last.last, x - l <= 8 { clusters[clusters.count-1].append(x) }
                else { clusters.append([x]) }
            }
            if clusters.count >= 2, let m = clusters.first, let c = clusters.dropFirst().first {
                return CGFloat(c.first! - m.last!)
            }
            return nil
        }
        return nil
    }
}
