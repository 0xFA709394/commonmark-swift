import XCTest
@testable import CommonMark
import CommonMarkTestUtil

/// 移植自 commonmark/src/test/java/org/commonmark/test/TextContentRendererTest.java
final class TextContentRendererTests: XCTestCase {

    private static let parser = Parser.builder().build()
    private static let compactRenderer = TextContentRenderer.builder().build()
    private static let separateRenderer =
        TextContentRenderer.builder()
        .lineBreakRendering(.separateBlocks).build()
    private static let strippedRenderer =
        TextContentRenderer.builder().lineBreakRendering(.strip).build()

    func testTextContentText() {
        var s = "foo bar"
        assertCompact(s, "foo bar")
        assertStripped(s, "foo bar")

        s = "foo foo\n\nbar\nbar"
        assertCompact(s, "foo foo\nbar\nbar")
        assertSeparate(s, "foo foo\n\nbar\nbar")
        assertStripped(s, "foo foo bar bar")
    }

    func testTextContentHeading() {
        assertCompact("# Heading\n\nFoo\n", "Heading\nFoo")
        assertSeparate("# Heading\n\nFoo\n", "Heading\n\nFoo")
        assertStripped("# Heading\n\nFoo\n", "Heading: Foo")
    }

    func testTextContentEmphasis() {
        var s = "***foo***"
        assertCompact(s, "foo")
        assertStripped(s, "foo")

        s = "foo ***foo*** bar ***bar***"
        assertCompact(s, "foo foo bar bar")
        assertStripped(s, "foo foo bar bar")

        s = "foo\n***foo***\nbar\n\n***bar***\n"
        assertCompact(s, "foo\nfoo\nbar\nbar")
        assertSeparate(s, "foo\nfoo\nbar\n\nbar")
        assertStripped(s, "foo foo bar bar")
    }

    func testTextContentQuotes() {
        let s = "foo\n>foo\nbar\n\nbar\n"
        assertCompact(s, "foo\n\u{AB}foo\nbar\u{BB}\nbar")
        assertSeparate(s, "foo\n\n\u{AB}foo\nbar\u{BB}\n\nbar")
        assertStripped(s, "foo \u{AB}foo bar\u{BB} bar")
    }

    func testTextContentLinks() {
        assertAll("foo [text](http://link \"title\") bar", "foo \"text\" (title: http://link) bar")
        assertAll("foo [text](http://link \"http://link\") bar", "foo \"text\" (http://link) bar")
        assertAll("foo [text](http://link) bar", "foo \"text\" (http://link) bar")
        assertAll("foo [text]() bar", "foo \"text\" bar")
        assertAll("foo http://link bar", "foo http://link bar")
    }

    func testTextContentImages() {
        assertAll("foo ![text](http://link \"title\") bar", "foo \"text\" (title: http://link) bar")
        assertAll("foo ![text](http://link) bar", "foo \"text\" (http://link) bar")
        assertAll("foo ![text]() bar", "foo \"text\" bar")
    }

    /// 孤儿 ListItem(不在任何 ListBlock 之下)不得静默丢弃子内容,应渲染子节点。
    func testTextContentOrphanListItemRendersChildren() {
        let doc = Document()
        let item = ListItem()
        item.appendChild(Text("orphan"))
        doc.appendChild(item)

        XCTAssertEqual("orphan", Self.compactRenderer.render(doc))
    }

    func testTextContentLists() {

        var s = "foo\n* foo\n* bar\n\nbar"
        assertCompact(s, "foo\n* foo\n* bar\nbar")
        assertSeparate(s, "foo\n\n* foo\n* bar\n\nbar")
        assertStripped(s, "foo foo bar bar")

        s = "foo\n- foo\n- bar\n\nbar\n"
        assertCompact(s, "foo\n- foo\n- bar\nbar")
        assertSeparate(s, "foo\n\n- foo\n- bar\n\nbar")
        assertStripped(s, "foo foo bar bar")

        s = "foo\n1. foo\n2. bar\n\nbar\n"
        assertCompact(s, "foo\n1. foo\n2. bar\nbar")
        assertSeparate(s, "foo\n\n1. foo\n2. bar\n\nbar")
        assertStripped(s, "foo 1. foo 2. bar bar")

        s = "foo\n0) foo\n1) bar\n\nbar\n"
        assertCompact(s, "foo\n0) foo\n1) bar\nbar")
        assertSeparate(s, "foo\n0) foo\n\n1) bar\n\nbar")
        assertStripped(s, "foo 0) foo 1) bar bar")

        s = "bar\n1. foo\n   1. bar\n2. foo\n"
        assertCompact(s, "bar\n1. foo\n   1. bar\n2. foo")
        assertSeparate(s, "bar\n\n1. foo\n   1. bar\n2. foo")
        assertStripped(s, "bar 1. foo 1. bar 2. foo")

        s = "bar\n* foo\n  - bar\n* foo\n"
        assertCompact(s, "bar\n* foo\n  - bar\n* foo")
        assertSeparate(s, "bar\n\n* foo\n  - bar\n* foo")
        assertStripped(s, "bar foo bar foo")

        s = "bar\n* foo\n  1. bar\n  2. bar\n* foo\n"
        assertCompact(s, "bar\n* foo\n  1. bar\n  2. bar\n* foo")
        assertSeparate(s, "bar\n\n* foo\n  1. bar\n  2. bar\n* foo")
        assertStripped(s, "bar foo 1. bar 2. bar foo")

        s = "bar\n1. foo\n   * bar\n   * bar\n2. foo\n"
        assertCompact(s, "bar\n1. foo\n   * bar\n   * bar\n2. foo")
        assertSeparate(s, "bar\n\n1. foo\n   * bar\n   * bar\n2. foo")
        assertStripped(s, "bar 1. foo bar bar 2. foo")

        // For a loose list (not tight)
        s = "foo\n\n* bar\n\n* baz\n"
        // Compact ignores loose
        assertCompact(s, "foo\n* bar\n* baz")
        // Separate preserves it
        assertSeparate(s, "foo\n\n* bar\n\n* baz")
        assertStripped(s, "foo bar baz")
    }

    func testTextContentCode() {
        assertAll("foo `code` bar", "foo \"code\" bar")
    }

    func testTextContentCodeBlock() {
        var s = "foo\n```\nfoo\nbar\n```\nbar\n"
        assertCompact(s, "foo\nfoo\nbar\nbar")
        assertSeparate(s, "foo\n\nfoo\nbar\n\nbar")
        assertStripped(s, "foo foo bar bar")

        s = "foo\n\n    foo\n     bar\nbar\n"
        assertCompact(s, "foo\nfoo\n bar\nbar")
        assertSeparate(s, "foo\n\nfoo\n bar\n\nbar")
        assertStripped(s, "foo foo bar bar")
    }

    func testTextContentBreaks() {
        var s = "foo\nbar\n"
        assertCompact(s, "foo\nbar")
        assertSeparate(s, "foo\nbar")
        assertStripped(s, "foo bar")

        s = "foo \nbar\n"
        assertCompact(s, "foo\nbar")
        assertSeparate(s, "foo\nbar")
        assertStripped(s, "foo bar")

        s = "foo\n___\nbar\n"
        assertCompact(s, "foo\n***\nbar")
        assertSeparate(s, "foo\n\n***\n\nbar")
        assertStripped(s, "foo bar")
    }

    func testTextContentHtml() {
        var html = "<table>\n  <tr>\n    <td>\n           foobar\n    </td>\n  </tr>\n</table>"
        assertCompact(html, html)
        assertSeparate(html, html)

        html = "foo <foo>foobar</foo> bar"
        assertAll(html, html)
    }

    func testContentNestedLists() {
        let s = "List:\n1. 2) 3. \nend"
        assertCompact(s, s)

        let s2 = "1. A\n   1) B\n      1. Test"
        assertCompact(s2, s2)
    }

    private final class QuotingLinkNodeRenderer: NodeRenderer {
        private let context: any TextContentNodeRendererContext

        init(_ context: any TextContentNodeRendererContext) {
            self.context = context
        }

        var nodeTypes: [Node.Type] { [Link.self] }

        func render(_ node: Node) {
            context.writer.write("\"")
            renderChildren(node)
            context.writer.write("\"")
        }

        private func renderChildren(_ parent: Node) {
            var node = parent.firstChild
            while let current = node {
                let next = current.next
                context.render(current)
                node = next
            }
        }
    }

    private struct QuotingLinkNodeRendererFactory: TextContentNodeRendererFactory {
        func create(_ context: any TextContentNodeRendererContext) -> NodeRenderer {
            QuotingLinkNodeRenderer(context)
        }
    }

    func testOverrideNodeRendering() {
        let renderer =
            TextContentRenderer.builder()
            .nodeRendererFactory(QuotingLinkNodeRendererFactory()).build()
        let source = "Hi [Example](https://example.com)"
        Asserts.assertRendering(
            source, expected: "Hi \"Example\"", actual: renderer.render(Self.parser.parse(source)))
    }

    private func assertCompact(_ source: String, _ expected: String) {
        let doc = Self.parser.parse(source)
        let actualRendering = Self.compactRenderer.render(doc)
        Asserts.assertRendering(source, expected: expected, actual: actualRendering)
    }

    private func assertSeparate(_ source: String, _ expected: String) {
        let doc = Self.parser.parse(source)
        let actualRendering = Self.separateRenderer.render(doc)
        Asserts.assertRendering(source, expected: expected, actual: actualRendering)
    }

    private func assertStripped(_ source: String, _ expected: String) {
        let doc = Self.parser.parse(source)
        let actualRendering = Self.strippedRenderer.render(doc)
        Asserts.assertRendering(source, expected: expected, actual: actualRendering)
    }

    private func assertAll(_ source: String, _ expected: String) {
        assertCompact(source, expected)
        assertSeparate(source, expected)
        assertStripped(source, expected)
    }
}
