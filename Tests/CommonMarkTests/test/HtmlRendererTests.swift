import Foundation
import XCTest
@testable import CommonMark
import CommonMarkTestUtil

/// 移植自 commonmark/src/test/java/org/commonmark/test/HtmlRendererTest.java
final class HtmlRendererTests: XCTestCase {

    func testHtmlAllowingShouldNotEscapeInlineHtml() {
        let rendered =
            htmlAllowingRenderer()
            .render(parse("paragraph with <span id='foo' class=\"bar\">inline &amp; html</span>"))
        XCTAssertEqual(
            rendered,
            "<p>paragraph with <span id='foo' class=\"bar\">inline &amp; html</span></p>\n")
    }

    func testHtmlAllowingShouldNotEscapeBlockHtml() {
        let rendered =
            htmlAllowingRenderer()
            .render(parse("<div id='foo' class=\"bar\">block &amp;</div>"))
        XCTAssertEqual(rendered, "<div id='foo' class=\"bar\">block &amp;</div>\n")
    }

    func testHtmlEscapingShouldEscapeInlineHtml() {
        let rendered =
            htmlEscapingRenderer()
            .render(parse("paragraph with <span id='foo' class=\"bar\">inline &amp; html</span>"))
        // Note that &amp; is not escaped, as it's a normal text node, not part of the inline HTML.
        XCTAssertEqual(
            rendered,
            "<p>paragraph with &lt;span id='foo' class=&quot;bar&quot;&gt;inline &amp; html&lt;/span&gt;</p>\n")
    }

    func testHtmlEscapingShouldEscapeHtmlBlocks() {
        let rendered =
            htmlEscapingRenderer()
            .render(parse("<div id='foo' class=\"bar\">block &amp;</div>"))
        XCTAssertEqual(
            rendered,
            "<p>&lt;div id='foo' class=&quot;bar&quot;&gt;block &amp;amp;&lt;/div&gt;</p>\n")
    }

    func testTextEscaping() {
        let rendered = defaultRenderer().render(parse("escaping: & < > \" '"))
        XCTAssertEqual(rendered, "<p>escaping: &amp; &lt; &gt; &quot; '</p>\n")
    }

    /// HTML block 判定的 `\s` 语义应为 Java 的 ASCII 空白([ \t\n\x0B\f\r]),
    /// ICU(NSRegularExpression)的 `\s` 会额外匹配 Unicode 空白(NBSP、U+3000 等),
    /// 导致非 HTML 行被误判为 HTML block 原样放行(应作为段落文本转义输出)。
    func testUnicodeWhitespaceDoesNotStartHtmlBlock() {
        XCTAssertEqual(
            defaultRenderer().render(parse("<div\u{00A0}class=\"x\">")),
            "<p>&lt;div\u{00A0}class=&quot;x&quot;&gt;</p>\n")
        XCTAssertEqual(
            defaultRenderer().render(parse("<div\u{3000}class=\"x\">")),
            "<p>&lt;div\u{3000}class=&quot;x&quot;&gt;</p>\n")
        // ASCII 空白仍然正常构成 HTML block(回归保护)
        XCTAssertEqual(
            defaultRenderer().render(parse("<div class=\"x\">")),
            "<div class=\"x\">\n")
    }

    func testCharacterReferencesWithoutSemicolonsShouldNotBeParsedShouldBeEscaped() {
        let input =
            "[example](&#x6A&#x61&#x76&#x61&#x73&#x63&#x72&#x69&#x70&#x74&#x3A&#x61&#x6C&#x65&#x72&#x74&#x28&#x27&#x58&#x53&#x53&#x27&#x29)"
        let rendered = defaultRenderer().render(parse(input))
        XCTAssertEqual(
            rendered,
            "<p><a href=\"&amp;#x6A&amp;#x61&amp;#x76&amp;#x61&amp;#x73&amp;#x63&amp;#x72&amp;#x69&amp;#x70&amp;#x74&amp;#x3A&amp;#x61&amp;#x6C&amp;#x65&amp;#x72&amp;#x74&amp;#x28&amp;#x27&amp;#x58&amp;#x53&amp;#x53&amp;#x27&amp;#x29\">example</a></p>\n")
    }

    func testAttributeEscaping() {
        let paragraph = Paragraph()
        let link = Link()
        link.destination = "&colon;"
        paragraph.appendChild(link)
        XCTAssertEqual(defaultRenderer().render(paragraph), "<p><a href=\"&amp;colon;\"></a></p>\n")
    }

    func testRawUrlsShouldNotFilterDangerousProtocols() {
        let paragraph = Paragraph()
        let link = Link()
        link.destination = "javascript:alert(5);"
        paragraph.appendChild(link)
        XCTAssertEqual(
            rawUrlsRenderer().render(paragraph), "<p><a href=\"javascript:alert(5);\"></a></p>\n")
    }

    func testSanitizedUrlsShouldSetRelNoFollow() {
        var paragraph = Paragraph()
        var link = Link()
        link.destination = "/exampleUrl"
        paragraph.appendChild(link)
        XCTAssertEqual(
            sanitizeUrlsRenderer().render(paragraph),
            "<p><a rel=\"nofollow\" href=\"/exampleUrl\"></a></p>\n")

        paragraph = Paragraph()
        link = Link()
        link.destination = "https://google.com"
        paragraph.appendChild(link)
        XCTAssertEqual(
            sanitizeUrlsRenderer().render(paragraph),
            "<p><a rel=\"nofollow\" href=\"https://google.com\"></a></p>\n")
    }

    func testSanitizedUrlsShouldAllowSafeProtocols() {
        var paragraph = Paragraph()
        var link = Link()
        link.destination = "http://google.com"
        paragraph.appendChild(link)
        XCTAssertEqual(
            sanitizeUrlsRenderer().render(paragraph),
            "<p><a rel=\"nofollow\" href=\"http://google.com\"></a></p>\n")

        paragraph = Paragraph()
        link = Link()
        link.destination = "https://google.com"
        paragraph.appendChild(link)
        XCTAssertEqual(
            sanitizeUrlsRenderer().render(paragraph),
            "<p><a rel=\"nofollow\" href=\"https://google.com\"></a></p>\n")

        paragraph = Paragraph()
        link = Link()
        link.destination = "mailto:foo@bar.example.com"
        paragraph.appendChild(link)
        XCTAssertEqual(
            sanitizeUrlsRenderer().render(paragraph),
            "<p><a rel=\"nofollow\" href=\"mailto:foo@bar.example.com\"></a></p>\n")

        let image =
            "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAUAAAAFCAYAAACNbyblAAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAAFiUAABYlAUlSJPAAAAAQSURBVBhXY/iPBVBf8P9/AG8TY51nJdgkAAAAAElFTkSuQmCC"
        paragraph = Paragraph()
        link = Link()
        link.destination = image
        paragraph.appendChild(link)
        XCTAssertEqual(
            sanitizeUrlsRenderer().render(paragraph),
            "<p><a rel=\"nofollow\" href=\"\(image)\"></a></p>\n")
    }

    func testSanitizedUrlsShouldFilterDangerousProtocols() {
        var paragraph = Paragraph()
        var link = Link()
        link.destination = "javascript:alert(5);"
        paragraph.appendChild(link)
        XCTAssertEqual(
            sanitizeUrlsRenderer().render(paragraph), "<p><a rel=\"nofollow\" href=\"\"></a></p>\n")

        paragraph = Paragraph()
        link = Link()
        link.destination = "ftp://google.com"
        paragraph.appendChild(link)
        XCTAssertEqual(
            sanitizeUrlsRenderer().render(paragraph), "<p><a rel=\"nofollow\" href=\"\"></a></p>\n")
    }

    func testPercentEncodeUrlDisabled() {
        XCTAssertEqual(
            defaultRenderer().render(parse("[a](foo&amp;bar)")), "<p><a href=\"foo&amp;bar\">a</a></p>\n")
        XCTAssertEqual(defaultRenderer().render(parse("[a](ä)")), "<p><a href=\"ä\">a</a></p>\n")
        XCTAssertEqual(
            defaultRenderer().render(parse("[a](foo%20bar)")), "<p><a href=\"foo%20bar\">a</a></p>\n")
    }

    func testPercentEncodeUrl() {
        // Entities are escaped anyway
        XCTAssertEqual(
            percentEncodingRenderer().render(parse("[a](foo&amp;bar)")),
            "<p><a href=\"foo&amp;bar\">a</a></p>\n")
        // Existing encoding is preserved
        XCTAssertEqual(
            percentEncodingRenderer().render(parse("[a](foo%20bar)")),
            "<p><a href=\"foo%20bar\">a</a></p>\n")
        XCTAssertEqual(
            percentEncodingRenderer().render(parse("[a](foo%61)")), "<p><a href=\"foo%61\">a</a></p>\n")
        // Invalid encoding is escaped
        XCTAssertEqual(
            percentEncodingRenderer().render(parse("[a](foo%)")), "<p><a href=\"foo%25\">a</a></p>\n")
        XCTAssertEqual(
            percentEncodingRenderer().render(parse("[a](foo%a)")), "<p><a href=\"foo%25a\">a</a></p>\n")
        XCTAssertEqual(
            percentEncodingRenderer().render(parse("[a](foo%a_)")), "<p><a href=\"foo%25a_\">a</a></p>\n")
        XCTAssertEqual(
            percentEncodingRenderer().render(parse("[a](foo%xx)")), "<p><a href=\"foo%25xx\">a</a></p>\n")
        // Reserved characters are preserved, except for '[' and ']'
        XCTAssertEqual(
            percentEncodingRenderer().render(parse("[a](!*'();:@&=+$,/?#[])")),
            "<p><a href=\"!*'();:@&amp;=+$,/?#%5B%5D\">a</a></p>\n")
        // Unreserved characters are preserved
        XCTAssertEqual(
            percentEncodingRenderer()
                .render(parse("[a](ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.~)")),
            "<p><a href=\"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.~\">a</a></p>\n")
        // Other characters are percent-encoded (LATIN SMALL LETTER A WITH DIAERESIS)
        XCTAssertEqual(
            percentEncodingRenderer().render(parse("[a](ä)")), "<p><a href=\"%C3%A4\">a</a></p>\n")
        // Other characters are percent-encoded (MUSICAL SYMBOL G CLEF, surrogate pair in UTF-16)
        XCTAssertEqual(
            percentEncodingRenderer().render(parse("[a](\u{1D11E})")),
            "<p><a href=\"%F0%9D%84%9E\">a</a></p>\n")
    }

    private final class CodeBlockAttributeProvider: AttributeProvider {
        func setAttributes(_ node: Node, _ tagName: String, _ attributes: OrderedMap) {
            if let fencedCodeBlock = node as? FencedCodeBlock, tagName == "code" {
                // Remove the default attribute for info
                attributes.remove("class")
                // Put info in custom attribute instead
                attributes.put("data-custom", fencedCodeBlock.info)
            } else if node is FencedCodeBlock && tagName == "pre" {
                attributes.put("data-code-block", "fenced")
            }
        }
    }

    private struct CodeBlockAttributeProviderFactory: AttributeProviderFactory {
        func create(_ context: AttributeProviderContext) -> AttributeProvider {
            CodeBlockAttributeProvider()
        }
    }

    func testAttributeProviderForCodeBlock() {
        let renderer =
            HtmlRenderer.builder()
            .attributeProviderFactory(CodeBlockAttributeProviderFactory()).build()
        let rendered = renderer.render(parse("```info\ncontent\n```"))
        XCTAssertEqual(
            rendered,
            "<pre data-code-block=\"fenced\"><code data-custom=\"info\">content\n</code></pre>\n")

        let rendered2 = renderer.render(parse("```evil\"\ncontent\n```"))
        XCTAssertEqual(
            rendered2,
            "<pre data-code-block=\"fenced\"><code data-custom=\"evil&quot;\">content\n</code></pre>\n")
    }

    private final class ImageAttributeProvider: AttributeProvider {
        func setAttributes(_ node: Node, _ tagName: String, _ attributes: OrderedMap) {
            if node is Image {
                attributes.remove("alt")
                attributes.put("test", "hey")
            }
        }
    }

    private struct ImageAttributeProviderFactory: AttributeProviderFactory {
        func create(_ context: AttributeProviderContext) -> AttributeProvider {
            ImageAttributeProvider()
        }
    }

    func testAttributeProviderForImage() {
        let renderer =
            HtmlRenderer.builder().attributeProviderFactory(ImageAttributeProviderFactory()).build()
        let rendered = renderer.render(parse("![foo](/url)\n"))
        XCTAssertEqual(rendered, "<p><img src=\"/url\" test=\"hey\" /></p>\n")
    }

    func testAttributeProviderFactoryNewInstanceForEachRender() {
        final class CountingAttributeProvider: AttributeProvider {
            var i = 0
            func setAttributes(_ node: Node, _ tagName: String, _ attributes: OrderedMap) {
                attributes.put("key", "\(i)")
                i += 1
            }
        }
        struct Factory: AttributeProviderFactory {
            func create(_ context: AttributeProviderContext) -> AttributeProvider {
                CountingAttributeProvider()
            }
        }

        let renderer = HtmlRenderer.builder().attributeProviderFactory(Factory()).build()
        let rendered = renderer.render(parse("text node"))
        let secondPass = renderer.render(parse("text node"))
        XCTAssertEqual(secondPass, rendered)
    }

    private final class LinkTextNodeRenderer: NodeRenderer {
        private let context: any HtmlNodeRendererContext

        init(_ context: any HtmlNodeRendererContext) {
            self.context = context
        }

        var nodeTypes: [Node.Type] { [Link.self] }

        func render(_ node: Node) {
            context.writer.text("test")
        }
    }

    private struct LinkTextNodeRendererFactory: HtmlNodeRendererFactory {
        func create(_ context: any HtmlNodeRendererContext) -> NodeRenderer {
            LinkTextNodeRenderer(context)
        }
    }

    func testOverrideNodeRender() {
        let renderer =
            HtmlRenderer.builder().nodeRendererFactory(LinkTextNodeRendererFactory()).build()
        let rendered = renderer.render(parse("foo [bar](/url)"))
        XCTAssertEqual(rendered, "<p>foo test</p>\n")
    }

    func testOrderedListStartZero() {
        XCTAssertEqual(
            defaultRenderer().render(parse("0. Test\n")), "<ol start=\"0\">\n<li>Test</li>\n</ol>\n")
    }

    func testImageAltTextWithSoftLineBreak() {
        XCTAssertEqual(
            defaultRenderer().render(parse("![foo\nbar](/url)\n")),
            "<p><img src=\"/url\" alt=\"foo\nbar\" /></p>\n")
    }

    func testImageAltTextWithHardLineBreak() {
        XCTAssertEqual(
            defaultRenderer().render(parse("![foo  \nbar](/url)\n")),
            "<p><img src=\"/url\" alt=\"foo\nbar\" /></p>\n")
    }

    func testImageAltTextWithEntities() {
        XCTAssertEqual(
            defaultRenderer().render(parse("![foo &auml;](/url)\n")),
            "<p><img src=\"/url\" alt=\"foo \u{E4}\" /></p>\n")
    }

    func testImageAltTextWithInlines() {
        XCTAssertEqual(
            defaultRenderer().render(parse("![_foo_ **bar** [link](/url)](/url)\n")),
            "<p><img src=\"/url\" alt=\"foo bar link\" /></p>\n")
    }

    func testImageAltTextWithCode() {
        XCTAssertEqual(
            defaultRenderer().render(parse("![`foo` bar](/url)\n")),
            "<p><img src=\"/url\" alt=\"foo bar\" /></p>\n")
    }

    func testCanRenderContentsOfSingleParagraph() {
        let paragraphs = parse("Here I have a test [link](http://www.google.com)")
        let paragraph = paragraphs.firstChild!

        let document = Document()
        var child = paragraph.firstChild
        while let current = child {
            child = current.next
            document.appendChild(current)
        }

        XCTAssertEqual(
            defaultRenderer().render(document),
            "Here I have a test <a href=\"http://www.google.com\">link</a>")
    }

    func testOmitSingleParagraphP() {
        let renderer = HtmlRenderer.builder().omitSingleParagraphP(true).build()
        XCTAssertEqual(renderer.render(parse("hi *there*")), "hi <em>there</em>")
    }

    func testThreading() throws {
        let parser = Parser.builder().build()
        let specUrl = TestResources.spec(in: testResourceBundle)
        let spec = try String(contentsOf: specUrl, encoding: .utf8)
        let document = parser.parse(spec)

        let htmlRenderer = HtmlRenderer.builder().build()
        let expectedRendering = htmlRenderer.render(document)

        // Render in parallel using the same HtmlRenderer instance.
        var results = [String?](repeating: nil, count: 40)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: 40) { i in
            let rendering = htmlRenderer.render(document)
            lock.lock()
            results[i] = rendering
            lock.unlock()
        }

        for rendering in results {
            XCTAssertEqual(rendering, expectedRendering)
        }
    }

    private func defaultRenderer() -> HtmlRenderer {
        HtmlRenderer.builder().build()
    }

    private func htmlAllowingRenderer() -> HtmlRenderer {
        HtmlRenderer.builder().escapeHtml(false).build()
    }

    private func sanitizeUrlsRenderer() -> HtmlRenderer {
        HtmlRenderer.builder().sanitizeUrls(true).urlSanitizer(DefaultUrlSanitizer()).build()
    }

    private func rawUrlsRenderer() -> HtmlRenderer {
        HtmlRenderer.builder().sanitizeUrls(false).build()
    }

    private func htmlEscapingRenderer() -> HtmlRenderer {
        HtmlRenderer.builder().escapeHtml(true).build()
    }

    private func percentEncodingRenderer() -> HtmlRenderer {
        HtmlRenderer.builder().percentEncodeUrls(true).build()
    }

    private func parse(_ source: String) -> Node {
        Parser.builder().build().parse(source)
    }
}
