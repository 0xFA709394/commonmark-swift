import XCTest
import CommonMark
import CommonMarkExtYAMLFrontMatter
import CommonMarkTestUtil

/// 移植自 commonmark-ext-yaml-front-matter/.../YamlFrontMatterDataTest.java
final class YamlFrontMatterDataTests: XCTestCase, RenderingTestCase {

    private static let extensions: [any Extension] = [YamlFrontMatterExtension()]
    private let parser = Parser { $0.extensions = YamlFrontMatterDataTests.extensions }
    private let renderer = HtmlRenderer { $0.extensions = YamlFrontMatterDataTests.extensions }

    func render(_ source: String) -> String {
        renderer.render(parser.parse(source))
    }

    private func getFrontMatterContent(_ input: String) -> String {
        let document = parser.parse(input)
        return YamlFrontMatterVisitor.readRawContent(document)
    }

    private func getFrontMatterData(_ input: String) -> [String: [String]] {
        let document = parser.parse(input)
        return YamlFrontMatterVisitor.readData(document)
    }

    private func getFrontMatterDataKeys(_ input: String) -> [String] {
        let document = parser.parse(input)
        let visitor = YamlFrontMatterVisitor()
        document.accept(visitor)
        return visitor.dataKeys
    }

    func testSimpleValue() {
        let input = "---\nhello: world\n...\n\ngreat"
        let rendered = "<p>great</p>\n"

        let data = getFrontMatterData(input)

        XCTAssertEqual(data.count, 1)
        XCTAssertEqual(getFrontMatterDataKeys(input)[0], "hello")
        XCTAssertEqual(data["hello"]?.count, 1)
        XCTAssertEqual(data["hello"]?[0], "world")

        assertRendering(input, rendered)
    }

    func testEmptyValue() {
        let input = "---\nkey:\n---\n\ngreat"
        let rendered = "<p>great</p>\n"

        let data = getFrontMatterData(input)

        XCTAssertEqual(data.count, 1)
        XCTAssertEqual(getFrontMatterDataKeys(input)[0], "key")
        XCTAssertEqual(data["key"]?.count, 0)

        assertRendering(input, rendered)
    }

    func testListValues() {
        let input = "---\nlist:\n  - value1\n  - value2\n...\n\ngreat\n"
        let rendered = "<p>great</p>\n"

        let data = getFrontMatterData(input)

        XCTAssertEqual(data.count, 1)
        XCTAssertNotNil(data["list"])
        XCTAssertEqual(data["list"]?.count, 2)
        XCTAssertEqual(data["list"]?[0], "value1")
        XCTAssertEqual(data["list"]?[1], "value2")

        assertRendering(input, rendered)
    }

    func testLiteralValue1() {
        let input = "---\nliteral: |\n  hello markdown!\n  literal thing...\n---\n\ngreat\n"
        let rendered = "<p>great</p>\n"

        let data = getFrontMatterData(input)

        XCTAssertEqual(data.count, 1)
        XCTAssertNotNil(data["literal"])
        XCTAssertEqual(data["literal"]?.count, 1)
        XCTAssertEqual(data["literal"]?[0], "hello markdown!\nliteral thing...")

        assertRendering(input, rendered)
    }

    func testLiteralValue2() {
        let input = "---\nliteral: |\n  - hello markdown!\n---\n\ngreat\n"
        let rendered = "<p>great</p>\n"

        let data = getFrontMatterData(input)

        XCTAssertEqual(data.count, 1)
        XCTAssertNotNil(data["literal"])
        XCTAssertEqual(data["literal"]?.count, 1)
        XCTAssertEqual(data["literal"]?[0], "- hello markdown!")

        assertRendering(input, rendered)
    }

    func testComplexValues() {
        let input = """
            ---
            simple: value
            literal: |
              hello markdown!

              literal literal
            list:
                - value1
                - value2
            ---
            great

            """
        let rendered = "<p>great</p>\n"

        let data = getFrontMatterData(input)

        XCTAssertEqual(data.count, 3)

        XCTAssertNotNil(data["simple"])
        XCTAssertEqual(data["simple"]?.count, 1)
        XCTAssertEqual(data["simple"]?[0], "value")

        XCTAssertNotNil(data["literal"])
        XCTAssertEqual(data["literal"]?.count, 1)
        XCTAssertEqual(data["literal"]?[0], "hello markdown!\n\nliteral literal")

        XCTAssertNotNil(data["list"])
        XCTAssertEqual(data["list"]?.count, 2)
        XCTAssertEqual(data["list"]?[0], "value1")
        XCTAssertEqual(data["list"]?[1], "value2")

        assertRendering(input, rendered)
    }

    func testEmpty() {
        let input = "---\n---\ntest\n"
        let rendered = "<p>test</p>\n"

        let data = getFrontMatterData(input)

        XCTAssertTrue(data.isEmpty)

        assertRendering(input, rendered)
    }

    func testYamlInParagraph() {
        let input = "# hello\n\nhello markdown world!\n---\nhello: world\n---\n"
        let rendered = "<h1>hello</h1>\n<h2>hello markdown world!</h2>\n<h2>hello: world</h2>\n"

        let data = getFrontMatterData(input)

        XCTAssertTrue(data.isEmpty)

        assertRendering(input, rendered)
    }

    func testYamlOnSecondLine() {
        let input = "hello\n\n---\nhello: world\n---\n"
        let rendered = "<p>hello</p>\n<hr />\n<h2>hello: world</h2>\n"

        let data = getFrontMatterData(input)

        XCTAssertTrue(data.isEmpty)

        assertRendering(input, rendered)
    }

    func testNonMatchedStartTag() {
        let input = "----\ntest\n"
        let rendered = "<hr />\n<p>test</p>\n"

        let data = getFrontMatterData(input)

        XCTAssertTrue(data.isEmpty)

        assertRendering(input, rendered)
    }

    func testInList() {
        let input = "* ---\n  ---\ntest\n"
        let rendered = "<ul>\n<li>\n<hr />\n<hr />\n</li>\n</ul>\n<p>test</p>\n"

        let data = getFrontMatterData(input)

        XCTAssertTrue(data.isEmpty)

        assertRendering(input, rendered)
    }

    private final class TestNode: CustomNode {}

    func testVisitorIgnoresOtherCustomNodes() {
        let input = "---\nhello: world\n---\n"

        let visitor = YamlFrontMatterVisitor()
        let document = parser.parse(input)
        document.appendChild(TestNode())
        document.accept(visitor)

        let data = visitor.data
        XCTAssertEqual(data.count, 1)
        XCTAssertNotNil(data["hello"])
        XCTAssertEqual(data["hello"], ["world"])
    }

    func testNodesCanBeModified() {
        let input = "---\nhello: world\n---\n"

        let document = parser.parse(input)
        let node = document.firstChild!.firstChild as! YamlFrontMatterNode
        node.key = "see"
        node.values = ["you"]

        let visitor = YamlFrontMatterVisitor()
        document.accept(visitor)

        let data = visitor.data
        XCTAssertEqual(data.count, 1)
        XCTAssertNotNil(data["see"])
        XCTAssertEqual(data["see"], ["you"])
    }

    func testDotInKeys() {
        let input = "---\nms.author: author\n---\n"

        let data = getFrontMatterData(input)

        XCTAssertEqual(data.count, 1)
        XCTAssertEqual(getFrontMatterDataKeys(input)[0], "ms.author")
        XCTAssertEqual(data["ms.author"]?.count, 1)
        XCTAssertEqual(data["ms.author"]?[0], "author")
    }

    func testSingleQuotedLiterals() {
        let input = "---\nstring: 'It''s me'\nlist:\n  - 'I''m here'\n---\n"

        let data = getFrontMatterData(input)

        XCTAssertEqual(data.count, 2)
        XCTAssertEqual(data["string"]?[0], "It's me")
        XCTAssertEqual(data["list"]?[0], "I'm here")
    }

    func testDoubleQuotedLiteral() {
        let input = "---\nstring: \"backslash: \\\\ quote: \\\"\"\nlist:\n  - \"hey\"\n---\n"

        let data = getFrontMatterData(input)

        XCTAssertEqual(data.count, 2)
        XCTAssertEqual(data["string"]?[0], "backslash: \\ quote: \"")
        XCTAssertEqual(data["list"]?[0], "hey")
    }

    func testContentNodesNotPresent() {
        let input = "---\nhello: world\n...\n\ngreat"

        let content = getFrontMatterContent(input)

        XCTAssertTrue(content.isEmpty)
    }

    func testFrontMatterPresent() {
        let input = "---\nhello: world\n...\n\ngreat"

        let document = parser.parse(input)
        let visitor = YamlFrontMatterVisitor()
        document.accept(visitor)

        XCTAssertFalse(visitor.data.isEmpty)
        XCTAssertTrue(visitor.isFrontMatterPresent)
    }

    func testFrontMatterNotPresent() {
        let input = "great!"

        let document = parser.parse(input)
        let visitor = YamlFrontMatterVisitor()
        document.accept(visitor)

        XCTAssertTrue(visitor.data.isEmpty)
        XCTAssertFalse(visitor.isFrontMatterPresent)
    }

    func testLegacyVisitorGetters() {
        let document = parser.parse("---\nhello: world\n---\n")
        let visitor = YamlFrontMatterVisitor()
        document.accept(visitor)

        XCTAssertEqual(visitor.getData(), visitor.data)
        XCTAssertEqual(visitor.getDataKeys(), visitor.dataKeys)
        XCTAssertEqual(visitor.getRawContent(), visitor.rawContent)
    }
}
