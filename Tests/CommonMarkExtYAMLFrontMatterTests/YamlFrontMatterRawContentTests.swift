import XCTest
import CommonMark
import CommonMarkExtYAMLFrontMatter
import CommonMarkTestUtil

/// 移植自 commonmark-ext-yaml-front-matter/.../YamlFrontMatterRawContentTest.java
final class YamlFrontMatterRawContentTests: XCTestCase, RenderingTestCase {

    private static let extensions: [any Extension] = [
        YamlFrontMatterExtension(parserFactory: RawContentParser.Factory())
    ]
    private let parser = Parser.builder().extensions(YamlFrontMatterRawContentTests.extensions).build()
    private let renderer = HtmlRenderer.builder().extensions(YamlFrontMatterRawContentTests.extensions).build()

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

    func testFrontMatterAsRawContent() {
        let input = "---\n  first: foo\n  second: bar\n...\n\ngreat"
        let rendered = "<p>great</p>\n"

        let content = getFrontMatterContent(input)

        XCTAssertEqual(content, "  first: foo\n  second: bar\n")
        assertRendering(input, rendered)
    }

    func testIndentedDashesDoNotTerminateFrontMatter() {
        let input = "---\n  first: foo\n  second: |\n    ---\n  third: bar\n...\n\ngreat"
        let rendered = "<p>great</p>\n"

        let content = getFrontMatterContent(input)

        XCTAssertEqual(content, "  first: foo\n  second: |\n    ---\n  third: bar\n")
        assertRendering(input, rendered)
    }

    func testContentNodeCanBeModified() {
        let input = "---\nhello: world\n---\n"

        let document = parser.parse(input)
        let contentNode = document.firstChild!.firstChild as! YamlFrontMatterRawContent

        contentNode.content = "see: you\n"

        let visitor = YamlFrontMatterVisitor()
        document.accept(visitor)

        let content = visitor.getRawContent()
        XCTAssertTrue(visitor.isFrontMatterPresent)
        XCTAssertEqual(content, "see: you\n")
    }

    func testDataNodesNotPresent() {
        let input = "---\nhello: world\n...\n\ngreat"

        let data = getFrontMatterData(input)

        XCTAssertTrue(data.isEmpty)
    }

    func testFrontMatterPresent() {
        let input = "---\nhello: world\n...\n\ngreat"

        let document = parser.parse(input)
        let visitor = YamlFrontMatterVisitor()
        document.accept(visitor)

        XCTAssertFalse(visitor.getRawContent().isEmpty)
        XCTAssertTrue(visitor.isFrontMatterPresent)
    }

    func testFrontMatterNotPresent() {
        let input = "great!"

        let document = parser.parse(input)
        let visitor = YamlFrontMatterVisitor()
        document.accept(visitor)

        XCTAssertTrue(visitor.getRawContent().isEmpty)
        XCTAssertFalse(visitor.isFrontMatterPresent)
    }
}
