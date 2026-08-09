import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/test/UsageExampleTest.java
///
/// 偏差说明:parseReaderRender(@Disabled,文件 IO 示例)不移植。
final class UsageExampleTests: XCTestCase {

    func testParseAndRender() {
        let parser = Parser.builder().build()
        let document = parser.parse("This is *Markdown*")
        let renderer = HtmlRenderer.builder().escapeHtml(true).build()
        XCTAssertEqual(renderer.render(document), "<p>This is <em>Markdown</em></p>\n")
    }

    func testRenderToMarkdown() {
        let renderer = MarkdownRenderer.builder().build()
        let document = Document()
        let heading = Heading()
        heading.level = 2
        heading.appendChild(Text("My title"))
        document.appendChild(heading)

        XCTAssertEqual(renderer.render(document), "## My title\n")
    }

    func testVisitor() {
        let parser = Parser.builder().build()
        let node = parser.parse("Example\n=======\n\nSome more text")
        let visitor = WordCountVisitor()
        node.accept(visitor)
        XCTAssertEqual(visitor.wordCount, 4)
    }

    func testSourcePositions() {
        let parser =
            Parser.builder().includeSourceSpans(.blocksAndInlines).build()

        let source = "foo\n\nbar *baz*"
        let doc = parser.parse(source)
        let emphasis = doc.lastChild!.lastChild!
        let s = emphasis.sourceSpans[0]
        XCTAssertEqual(s.lineIndex, 2)
        XCTAssertEqual(s.columnIndex, 4)
        XCTAssertEqual(s.inputIndex, 9)
        XCTAssertEqual(s.length, 5)
        XCTAssertEqual(
            source.utf16Substring(from: s.inputIndex, to: s.inputIndex + s.length), "*baz*")
    }

    func testAddAttributes() {
        let parser = Parser.builder().build()
        let renderer =
            HtmlRenderer.builder()
            .attributeProviderFactory(ImageAttributeProviderFactory())
            .build()

        let document = parser.parse("![text](/url.png)")
        XCTAssertEqual(
            renderer.render(document), "<p><img src=\"/url.png\" alt=\"text\" class=\"border\" /></p>\n")
    }

    func testCustomizeRendering() {
        let parser = Parser.builder().build()
        let renderer =
            HtmlRenderer.builder()
            .nodeRendererFactory(IndentedCodeBlockNodeRendererFactory())
            .build()

        let document = parser.parse("Example:\n\n    code")
        XCTAssertEqual(renderer.render(document), "<p>Example:</p>\n<pre>code\n</pre>\n")
    }

    final class WordCountVisitor: AbstractVisitor {

        var wordCount = 0

        override func visit(_ text: Text) {
            // This is called for all Text nodes. Override other visit methods for other node
            // types.

            // Count words (this is just an example, don't actually do it this way for various
            // reasons).
            wordCount += (text.literal ?? "").split { $0.isLetter == false && $0.isNumber == false }.count

            // Descend into children (could be omitted in this case because Text nodes don't have
            // children).
            visitChildren(text)
        }
    }

    final class ImageAttributeProvider: AttributeProvider {
        func setAttributes(_ node: Node, _ tagName: String, _ attributes: OrderedMap) {
            if node is Image {
                attributes.put("class", "border")
            }
        }
    }

    struct ImageAttributeProviderFactory: AttributeProviderFactory {
        func create(_ context: AttributeProviderContext) -> AttributeProvider {
            ImageAttributeProvider()
        }
    }

    final class IndentedCodeBlockNodeRenderer: NodeRenderer {

        private let html: HtmlWriter

        init(_ context: any HtmlNodeRendererContext) {
            self.html = context.writer
        }

        var nodeTypes: [Node.Type] {
            // Return the node types we want to use this renderer for.
            [IndentedCodeBlock.self]
        }

        func render(_ node: Node) {
            // We only handle one type as per nodeTypes, so we can just cast it here.
            let codeBlock = node as! IndentedCodeBlock
            html.line()
            html.tag("pre")
            html.text(codeBlock.literal ?? "")
            html.tag("/pre")
            html.line()
        }
    }

    struct IndentedCodeBlockNodeRendererFactory: HtmlNodeRendererFactory {
        func create(_ context: any HtmlNodeRendererContext) -> NodeRenderer {
            IndentedCodeBlockNodeRenderer(context)
        }
    }
}
