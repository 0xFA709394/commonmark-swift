import XCTest
import CommonMark
import CommonMarkExtImageAttributes
import CommonMarkTestUtil

/// 移植自 commonmark-ext-image-attributes/.../ImageAttributesTest.java
final class ImageAttributesTests: XCTestCase, RenderingTestCase {

    private static let extensions: [any Extension] = [ImageAttributesExtension.create()]
    private static let parser = Parser.builder().extensions(extensions).build()
    private static let renderer = HtmlRenderer.builder().extensions(extensions).build()

    func testBaseCase() {
        assertRendering(
            "![text](/url.png){height=5}",
            "<p><img src=\"/url.png\" alt=\"text\" height=\"5\" /></p>\n")

        assertRendering(
            "![text](/url.png){height=5 width=6}",
            "<p><img src=\"/url.png\" alt=\"text\" height=\"5\" width=\"6\" /></p>\n")

        assertRendering(
            "![text](/url.png){height=99px   width=100px}",
            "<p><img src=\"/url.png\" alt=\"text\" height=\"99px\" width=\"100px\" /></p>\n")

        assertRendering(
            "![text](/url.png){width=100 height=100}",
            "<p><img src=\"/url.png\" alt=\"text\" width=\"100\" height=\"100\" /></p>\n")

        assertRendering(
            "![text](/url.png){height=4.8 width=3.14}",
            "<p><img src=\"/url.png\" alt=\"text\" height=\"4.8\" width=\"3.14\" /></p>\n")

        assertRendering(
            "![text](/url.png){Width=18 HeIgHt=1001}",
            "<p><img src=\"/url.png\" alt=\"text\" Width=\"18\" HeIgHt=\"1001\" /></p>\n")

        assertRendering(
            "![text](/url.png){height=green width=blue}",
            "<p><img src=\"/url.png\" alt=\"text\" height=\"green\" width=\"blue\" /></p>\n")
    }

    func testDoubleDelimiters() {
        assertRendering(
            "![text](/url.png){{height=5}}",
            "<p><img src=\"/url.png\" alt=\"text\" />{{height=5}}</p>\n")
    }

    func testMismatchingDelimitersAreIgnored() {
        assertRendering("![text](/url.png){", "<p><img src=\"/url.png\" alt=\"text\" />{</p>\n")
    }

    func testUnsupportedStyleNamesAreLeftUnchanged() {
        assertRendering(
            "![text](/url.png){j=502 K=101 img=2 url=5}",
            "<p><img src=\"/url.png\" alt=\"text\" />{j=502 K=101 img=2 url=5}</p>\n")
        assertRendering(
            "![foo](/url.png){height=3 invalid}\n",
            "<p><img src=\"/url.png\" alt=\"foo\" />{height=3 invalid}</p>\n")
        assertRendering(
            "![foo](/url.png){height=3 *test*}\n",
            "<p><img src=\"/url.png\" alt=\"foo\" />{height=3 <em>test</em>}</p>\n")
    }

    func testStyleWithNoValueIsIgnored() {
        assertRendering(
            "![text](/url.png){height}",
            "<p><img src=\"/url.png\" alt=\"text\" />{height}</p>\n")
    }

    func testRepeatedStyleNameUsesFinalOne() {
        assertRendering(
            "![text](/url.png){height=4 height=5 width=1 height=6}",
            "<p><img src=\"/url.png\" alt=\"text\" height=\"6\" width=\"1\" /></p>\n")
    }

    func testStyleValuesAreEscaped() {
        assertRendering(
            "![text](/url.png){height=<img}",
            "<p><img src=\"/url.png\" alt=\"text\" height=\"&lt;img\" /></p>\n")
        assertRendering(
            "![text](/url.png){height=\"\"img}",
            "<p><img src=\"/url.png\" alt=\"text\" height=\"&quot;&quot;img\" /></p>\n")
    }

    func testImageAltTextWithSpaces() {
        assertRendering(
            "![Android SDK Manager](/contrib/android-sdk-manager.png){height=502 width=101}",
            "<p><img src=\"/contrib/android-sdk-manager.png\" alt=\"Android SDK Manager\" height=\"502\" width=\"101\" /></p>\n")
    }

    func testImageAltTextWithSoftLineBreak() {
        assertRendering(
            "![foo\nbar](/url){height=101 width=202}\n",
            "<p><img src=\"/url\" alt=\"foo\nbar\" height=\"101\" width=\"202\" /></p>\n")
    }

    func testImageAltTextWithHardLineBreak() {
        assertRendering(
            "![foo  \nbar](/url){height=506 width=1}\n",
            "<p><img src=\"/url\" alt=\"foo\nbar\" height=\"506\" width=\"1\" /></p>\n")
    }

    func testImageAltTextWithEntities() {
        assertRendering(
            "![foo &auml;](/url){height=99 width=100}\n",
            "<p><img src=\"/url\" alt=\"foo \u{E4}\" height=\"99\" width=\"100\" /></p>\n")
    }

    func testTextNodesAreUnchanged() {
        assertRendering("x{height=3 width=4}\n", "<p>x{height=3 width=4}</p>\n")
        assertRendering("x {height=3 width=4}\n", "<p>x {height=3 width=4}</p>\n")
        assertRendering(
            "\\documentclass[12pt]{article}\n", "<p>\\documentclass[12pt]{article}</p>\n")
        assertRendering(
            "some *text*{height=3 width=4}\n", "<p>some <em>text</em>{height=3 width=4}</p>\n")
        assertRendering("{NN} text", "<p>{NN} text</p>\n")
        assertRendering("{}", "<p>{}</p>\n")
    }

    func testSourceSpans() {
        let parser =
            Parser.builder()
            .extensions(Self.extensions)
            .includeSourceSpans(.blocksAndInlines)
            .build()

        // This doesn't result in image attributes, so source spans should be for the single
        // (merged) text node.
        let document = parser.parse("x{height=3 width=4}\n")
        let block = document.firstChild as! Paragraph
        let text = block.firstChild!
        XCTAssertEqual(text.sourceSpans, [SourceSpan.of(0, 0, 0, 19)])
    }

    func testRenderingTwiceDoesNotConsumeAst() {
        // HTML 渲染不得修改 AST(不 unlink ImageAttributes 节点):
        // 同一 AST 连续渲染两次,输出一致且都包含属性。
        let document = Self.parser.parse("![text](/url.png){width=100 height=5}\n")
        let expected = "<p><img src=\"/url.png\" alt=\"text\" width=\"100\" height=\"5\" /></p>\n"
        XCTAssertEqual(Self.renderer.render(document), expected)
        XCTAssertEqual(Self.renderer.render(document), expected)
    }

    func testImageAttributesNodeSurvivesHtmlRendering() {
        let document = Self.parser.parse("![text](/url.png){width=100}\n")
        _ = Self.renderer.render(document)
        let paragraph = document.firstChild as! Paragraph
        let image = paragraph.firstChild as! Image
        XCTAssertTrue(image.lastChild is ImageAttributes)
        XCTAssertEqual((image.lastChild as! ImageAttributes).attributes.get("width"), "100")
    }

    // MARK: - 其他渲染后端对 ImageAttributes 节点的行为(去掉 unlink 后节点留在 AST 中)
    //
    // ImageAttributes 是 CustomNode 子类,未在 Markdown/TextContent 渲染器注册
    // (NodeRendererMap 按精确类型匹配),因此被静默跳过;节点本身没有子节点,
    // 属性原文不会出现在输出中。以下测试记录该行为。

    func testMarkdownRendererSkipsImageAttributesNode() {
        let markdownRenderer = MarkdownRenderer.builder().build()
        let document = Self.parser.parse("![text](/url.png){width=100 height=5}\n")
        XCTAssertEqual(markdownRenderer.render(document), "![text](/url.png)\n")
    }

    func testTextContentRendererSkipsImageAttributesNode() {
        let textRenderer = TextContentRenderer.builder().build()
        let document = Self.parser.parse("![text](/url.png){width=100 height=5}\n")
        XCTAssertEqual(textRenderer.render(document), "\"text\" (/url.png)")
    }

    func testHtmlThenMarkdownRenderingIsStable() {
        // HTML 渲染(不再 unlink)之后再渲染 Markdown,行为与直接渲染 Markdown 一致
        let markdownRenderer = MarkdownRenderer.builder().build()
        let document = Self.parser.parse("![text](/url.png){width=100}\n")
        _ = Self.renderer.render(document)
        XCTAssertEqual(markdownRenderer.render(document), "![text](/url.png)\n")
    }

    /// 空 `{}`:Java `"".split("\\s+")` 返回 `[""]`(无匹配时返回整串),处理函数随即返回 0,
    /// 花括号保留为字面量。此前 Swift 的 javaSplitWhitespace("") 返回 [],流程落到 return 1,
    /// 分隔符被吞、`{}` 从输出中消失。
    func testEmptyBracesAfterImageStayLiteral() {
        assertRendering(
            "![x](/u){}",
            "<p><img src=\"/u\" alt=\"x\" />{}</p>\n")
    }

    func render(_ source: String) -> String {
        Self.renderer.render(Self.parser.parse(source))
    }
}
