import XCTest
@testable import CommonMark
import CommonMarkTestUtil

/// 移植自 commonmark/src/test/java/org/commonmark/renderer/markdown/MarkdownRendererTest.java
final class MarkdownRendererTests: XCTestCase {

    // Leaf blocks

    func testThematicBreaks() {
        assertRoundTrip("___\n")
        assertRoundTrip("___\n\nfoo\n")
        // List item with hr -> hr needs to not use the same as the marker
        assertRoundTrip("* ___\n")
        assertRoundTrip("- ___\n")

        // Preserve the literal
        assertRoundTrip("----\n")
        assertRoundTrip("*****\n")

        // Apply fallback for null literal
        let node = ThematicBreak()
        XCTAssertEqual(render(node), "___")
    }

    func testHeadings() {
        // Type of heading is currently not preserved
        assertRoundTrip("# foo\n")
        assertRoundTrip("## foo\n")
        assertRoundTrip("### foo\n")
        assertRoundTrip("#### foo\n")
        assertRoundTrip("##### foo\n")
        assertRoundTrip("###### foo\n")

        assertRoundTrip("Foo\nbar\n===\n")
        assertRoundTrip("Foo  \nbar\n===\n")
        assertRoundTrip("[foo\nbar](/url)\n===\n")

        assertRoundTrip("# foo\n\nbar\n")
    }

    func testIndentedCodeBlocks() {
        assertRoundTrip("    hi\n")
        assertRoundTrip("    hi\n    code\n")
        assertRoundTrip(">     hi\n>     code\n")
    }

    func testFencedCodeBlocks() {
        assertRoundTrip("```\ntest\n```\n")
        assertRoundTrip("~~~~\ntest\n~~~~\n")
        assertRoundTrip("```info\ntest\n```\n")
        assertRoundTrip(" ```\n test\n ```\n")
        assertRoundTrip("```\n```\n")

        // Preserve the length
        assertRoundTrip("````\ntest\n````\n")
        assertRoundTrip("~~~\ntest\n~~~~~~\n")
    }

    func testFencedCodeBlocksFromAst() {
        let doc = Document()
        let codeBlock = FencedCodeBlock()
        codeBlock.literal = "hi code"
        doc.appendChild(codeBlock)

        Asserts.assertRendering("", expected: "```\nhi code\n```\n", actual: render(doc))

        codeBlock.literal = "hi`\n```\n``test"
        Asserts.assertRendering("", expected: "````\nhi`\n```\n``test\n````\n", actual: render(doc))
    }

    func testHtmlBlocks() {
        assertRoundTrip("<div>test</div>\n")
        assertRoundTrip("> <div>\n> test\n> </div>\n")
    }

    func testParagraphs() {
        assertRoundTrip("foo\n")
        assertRoundTrip("foo\n\nbar\n")
    }

    // Container blocks

    func testBlockQuotes() {
        assertRoundTrip("> test\n")
        assertRoundTrip("> foo\n> bar\n")
        assertRoundTrip("> > foo\n> > bar\n")
        assertRoundTrip("> # Foo\n> \n> bar\n> baz\n")
    }

    func testBulletListItems() {
        assertRoundTrip("* foo\n")
        assertRoundTrip("- foo\n")
        assertRoundTrip("+ foo\n")
        assertRoundTrip("* foo\n  bar\n")
        assertRoundTrip("* ```\n  code\n  ```\n")
        assertRoundTrip("* foo\n\n* bar\n")
        // Note that the "  " in the second line is not necessary, but it's not wrong either.
        assertRoundTrip("* foo\n  \n  bar\n")

        // Tight list
        assertRoundTrip("* foo\n* bar\n")
        // Tight list where the second item contains a loose list
        assertRoundTrip("- Foo\n  - Bar\n  \n  - Baz\n")

        // List item indent: the amount of space between the list marker and "one" determines
        // whether "two" is part of the list item or an indented code block. The renderer must
        // preserve the content indent of the list item.
        assertRoundTrip(" -    one\n\n     two\n")

        // Empty list
        assertRoundTrip("- \n\nFoo\n")
    }

    func testBulletListItemsFromAst() {
        let doc = Document()
        let list = BulletList()
        let item = ListItem()
        item.appendChild(Text("Test"))
        list.appendChild(item)
        doc.appendChild(list)

        Asserts.assertRendering("", expected: "- Test\n", actual: render(doc))

        list.marker = "*"
        Asserts.assertRendering("", expected: "* Test\n", actual: render(doc))
    }

    /// 孤儿 ListItem(不在任何 ListBlock 之下)不得崩溃,回退为 bullet marker 渲染。
    /// 偏差说明:Java 此处抛 IllegalStateException。
    func testOrphanListItemFallsBackToBulletMarker() {
        let doc = Document()
        let item = ListItem()
        item.appendChild(Text("orphan"))
        doc.appendChild(item)

        Asserts.assertRendering("", expected: "- orphan\n", actual: render(doc))
    }

    func testOrderedListItems() {        assertRoundTrip("1. foo\n")
        assertRoundTrip("2. foo\n\n3. bar\n")

        // Tight list
        assertRoundTrip("1. foo\n2. bar\n")
        // Tight list where the second item contains a loose list
        assertRoundTrip("1. Foo\n   1. Bar\n   \n   2. Baz\n")

        assertRoundTrip(" 1.  one\n\n    two\n")
    }

    func testOrderedListItemsFromAst() {
        let doc = Document()
        let list = OrderedList()
        let item = ListItem()
        item.appendChild(Text("Test"))
        list.appendChild(item)
        doc.appendChild(list)

        Asserts.assertRendering("", expected: "1. Test\n", actual: render(doc))

        list.markerStartNumber = 2
        list.markerDelimiter = ")"
        Asserts.assertRendering("", expected: "2) Test\n", actual: render(doc))
    }

    func testOrderedListItemsWithStartNumberLongerThanLaterNumber() {
        let source = "10001.\n20.\n"
        let doc = parse(source)
        Asserts.assertRendering(source, expected: "10001. \n10002. \n", actual: render(doc))
    }

    // Inlines

    func testTabs() {
        assertRoundTrip("a\tb\n")
    }

    func testEscaping() {
        // These are a bit tricky. We always escape some characters, even though they only need
        // escaping if they would otherwise result in a different parse result (e.g. a link):
        assertRoundTrip("\\[a\\](/uri)\n")
        assertRoundTrip("\\`abc\\`\n")

        // Some characters only need to be escaped at the beginning of the line
        assertRoundTrip("\\- Test\n")
        assertRoundTrip("\\-\n")
        assertRoundTrip("\\+ Test\n")
        assertRoundTrip("\\+\n")
        assertRoundTrip("Test -\n")
        assertRoundTrip("Abc\n\n\\- Test\n")
        assertRoundTrip("\\# Test\n")
        assertRoundTrip("\\## Test\n")
        assertRoundTrip("\\#\n")
        assertRoundTrip("Foo\n\\===\n")
        // Only needs to be escaped after some text, not at beginning of paragraph
        assertRoundTrip("===\n")
        assertRoundTrip("a\n\n===\n")
        // The beginning of the line within the block, so disregarding prefixes
        assertRoundTrip("> \\- Test\n")
        assertRoundTrip("- \\- Test\n")
        // That's not the beginning of the line
        assertRoundTrip("`a`- foo\n")

        // This is a bit more tricky as we need to check for a list start
        assertRoundTrip("1\\. Foo\n")
        assertRoundTrip("999\\. Foo\n")
        assertRoundTrip("1\\.\n")
        assertRoundTrip("1\\) Foo\n")

        // Escaped whitespace, wow
        assertRoundTrip("&#9;foo\n")
        assertRoundTrip("&#32;   foo\n")
        assertRoundTrip("foo&#10;&#10;bar\n")
    }

    func testCodeSpans() {
        assertRoundTrip("`foo`\n")
        assertRoundTrip("``foo ` bar``\n")
        assertRoundTrip("```foo `` ` bar```\n")

        assertRoundTrip("`` `foo ``\n")
        assertRoundTrip("``  `  ``\n")
        assertRoundTrip("` `\n")
    }

    /// 非 BMP 字符(代理对,如 emoji)在文本/标题等转义路径不得重复输出
    func testNonBMPCharacters() {
        assertRoundTrip("a 😀 b\n")
        // 文本中含需转义字符 + emoji
        assertRoundTrip("\\[x\\] 😀\n")
        // 链接标题中的 emoji
        assertRoundTrip("[x](/uri \"t 😀\")\n")
        // emoji 位于行首
        assertRoundTrip("😀 start\n")
    }

    func testEmphasis() {
        assertRoundTrip("*foo*\n")
        assertRoundTrip("foo*bar*\n")
        // When nesting, a different delimiter needs to be used
        assertRoundTrip("*_foo_*\n")
        assertRoundTrip("*_*foo*_*\n")
        assertRoundTrip("_*foo*_\n")

        // Not emphasis (needs * inside words)
        assertRoundTrip("foo\\_bar\\_\n")

        // Even when rendering a manually constructed tree, the emphasis delimiter needs to be
        // chosen correctly.
        let doc = Document()
        let p = Paragraph()
        doc.appendChild(p)
        let e1 = Emphasis()
        p.appendChild(e1)
        let e2 = Emphasis()
        e1.appendChild(e2)
        e2.appendChild(Text("hi"))
        XCTAssertEqual(render(doc), "*_hi_*\n")
    }

    func testStrongEmphasis() {
        assertRoundTrip("**foo**\n")
        assertRoundTrip("foo**bar**\n")
    }

    func testLinks() {
        assertRoundTrip("[link](/uri)\n")
        assertRoundTrip("[link](/uri \"title\")\n")
        assertRoundTrip("[link](</my uri>)\n")
        assertRoundTrip("[a](<b)c>)\n")
        assertRoundTrip("[a](<b(c>)\n")
        assertRoundTrip("[a](<b\\>c>)\n")
        assertRoundTrip("[a](<b\\\\\\>c>)\n")
        assertRoundTrip("[a](/uri \"foo \\\" bar\")\n")
        assertRoundTrip("[link](/uri \"tes\\\\\")\n")
        assertRoundTrip("[link](/url \"test&#10;&#10;\")\n")
        assertRoundTrip("[link](</url&#10;&#10;>)\n")
    }

    func testImages() {
        assertRoundTrip("![link](/uri)\n")
        assertRoundTrip("![link](/uri \"title\")\n")
        assertRoundTrip("![link](</my uri>)\n")
        assertRoundTrip("![a](<b)c>)\n")
        assertRoundTrip("![a](<b(c>)\n")
        assertRoundTrip("![a](<b\\>c>)\n")
        assertRoundTrip("![a](<b\\\\\\>c>)\n")
        assertRoundTrip("![a](/uri \"foo \\\" bar\")\n")
    }

    func testHtmlInline() {
        assertRoundTrip("<del>*foo*</del>\n")
    }

    func testHardLineBreaks() {
        assertRoundTrip("foo  \nbar\n")
    }

    func testSoftLineBreaks() {
        assertRoundTrip("foo\nbar\n")
    }

    func testCustomLineSeparator() {
        let renderer = MarkdownRenderer.builder().lineSeparator("\r\n").build()
        XCTAssertEqual(renderer.render(parse("# Heading\n\nBody\n")), "# Heading\r\n\r\nBody\r\n")
    }

    private final class CustomHeadingNodeRenderer: NodeRenderer {
        private let context: any MarkdownNodeRendererContext

        init(_ context: any MarkdownNodeRendererContext) {
            self.context = context
        }

        var nodeTypes: [Node.Type] { [Heading.self] }

        func render(_ node: Node) {
            context.writer.raw("# Custom heading")
        }
    }

    private struct CustomHeadingNodeRendererFactory: MarkdownNodeRendererFactory {
        func create(_ context: any MarkdownNodeRendererContext) -> NodeRenderer {
            CustomHeadingNodeRenderer(context)
        }

        var specialCharacters: Set<Character> { [] }
    }

    func testOverrideNodeRender() {
        let renderer =
            MarkdownRenderer.builder()
            .nodeRendererFactory(CustomHeadingNodeRendererFactory()).build()
        let rendered = renderer.render(parse("# Hello"))
        XCTAssertEqual(rendered, "# Custom heading\n")
    }

    private func assertRoundTrip(_ input: String, file: StaticString = #filePath, line: UInt = #line) {
        let rendered = parseAndRender(input)
        XCTAssertEqual(rendered, input, file: file, line: line)
    }

    private func parseAndRender(_ source: String) -> String {
        render(parse(source))
    }

    private func parse(_ source: String) -> Node {
        Parser.builder().build().parse(source)
    }

    private func render(_ node: Node) -> String {
        MarkdownRenderer.builder().build().render(node)
    }
}
