import XCTest
import CommonMark
import CommonMarkExtYAMLFrontMatter

/// 移植自 commonmark-ext-yaml-front-matter/.../YamlFrontMatterMarkdownRendererDataTest.java
final class YamlFrontMatterMarkdownRendererDataTests: XCTestCase {

    private static let extensions: [any Extension] = [YamlFrontMatterExtension.create()]
    private let parser = Parser.builder().extensions(YamlFrontMatterMarkdownRendererDataTests.extensions).build()
    private let renderer = MarkdownRenderer.builder().extensions(YamlFrontMatterMarkdownRendererDataTests.extensions).build()

    // ===== Round-trip tests (parse string -> render -> compare to input) =====

    func testRoundTripSimple() {
        assertRoundTrip("---\ntitle: My Document\n---\n\nMarkdown content\n")
    }

    func testRoundTripEmptyValue() {
        assertRoundTrip("---\nkey:\n---\n\nMarkdown content\n")
    }

    func testRoundTripMultipleKeys() {
        assertRoundTrip("---\ntitle: My Document\nauthor: John Doe\n---\n\nMarkdown content\n")
    }

    func testRoundTripListValues() {
        assertRoundTrip("---\ntags:\n  - java\n  - markdown\n---\n\nMarkdown content\n")
    }

    func testRoundTripLiteralBlock() {
        assertRoundTrip(
            "---\ndescription: |\n  first line\n  second line\n---\n\nMarkdown content\n")
    }

    func testRoundTripSingleQuotedValue() {
        assertRoundTrip("---\nkey: 'value with ''single quotes'''\n---\n\nMarkdown content\n")
    }

    func testRoundTripDoubleQuotedValue() {
        // NOTE: We don't know what the original escape character was and the markdown renderer
        // always uses single quote, hence why this technically doesn't round-trip.
        let input = "---\nkey: \"value with \\\"double quotes\\\"\"\n---\n\nMarkdown content\n"
        let rendered = renderer.render(parser.parse(input))
        let expected = "---\nkey: 'value with \"double quotes\"'\n---\n\nMarkdown content\n"
        XCTAssertEqual(rendered, expected)
    }

    func testRoundTripFlowList() {
        // Flow-style list is stored as a single value - "[java, markdown]" - rendered back
        // unquoted
        assertRoundTrip("---\ntags: [java, markdown]\n---\n\nMarkdown content\n")
    }

    func testRoundTripFlowMapping() {
        // Flow-style mapping is stored as a single value - "{key: value}" - rendered back
        // unquoted
        assertRoundTrip("---\ndata: {key: value}\n---\n\nMarkdown content\n")
    }

    func testRoundTripEmptyFrontmatter() {
        assertRoundTrip("---\n---\n\nMarkdown content\n")
    }

    // ===== Programmatic construction tests =====

    func testProgrammaticallyBuilt() {
        let doc =
            buildDocumentWithFrontMatter([
                YamlFrontMatterNode("title", ["My Document"])
            ])

        assertRenderedEquals(doc, "---\ntitle: My Document\n---\n\nMarkdown content\n")
    }

    // ===== Quoting tests (values needing special treatment) =====

    func testValueWithColonSpace() {
        let doc =
            buildDocumentWithFrontMatter([
                YamlFrontMatterNode("key", ["value with a: colon inside"])
            ])

        assertRenderedEquals(
            doc, "---\nkey: 'value with a: colon inside'\n---\n\nMarkdown content\n")
    }

    func testValueWithColonNoSpace() {
        // Colon without trailing space is fine unquoted (e.g. timestamps, URLs)
        let doc =
            buildDocumentWithFrontMatter([
                YamlFrontMatterNode("time", ["12:30:00"])
            ])

        assertRenderedEquals(doc, "---\ntime: 12:30:00\n---\n\nMarkdown content\n")
    }

    func testValueStartingWithDash() {
        let doc =
            buildDocumentWithFrontMatter([
                YamlFrontMatterNode("key", ["- not a list"])
            ])

        assertRenderedEquals(doc, "---\nkey: '- not a list'\n---\n\nMarkdown content\n")
    }

    func testValueStartingWithUnmatchedBracket() {
        let doc =
            buildDocumentWithFrontMatter([
                YamlFrontMatterNode("key", ["[broken"])
            ])

        assertRenderedEquals(doc, "---\nkey: '[broken'\n---\n\nMarkdown content\n")
    }

    func testValueStartingWithMatchedBrackets() {
        // Valid flow list - should NOT be quoted
        let doc =
            buildDocumentWithFrontMatter([
                YamlFrontMatterNode("flowList", ["[1, 2, 3]"])
            ])

        assertRenderedEquals(doc, "---\nflowList: [1, 2, 3]\n---\n\nMarkdown content\n")
    }

    func testValueStartingWithUnmatchedBrace() {
        let doc =
            buildDocumentWithFrontMatter([
                YamlFrontMatterNode("key", ["{broken"])
            ])

        assertRenderedEquals(doc, "---\nkey: '{broken'\n---\n\nMarkdown content\n")
    }

    func testValueStartingWithMatchedBraces() {
        // Valid flow mapping - should NOT be quoted
        let doc =
            buildDocumentWithFrontMatter([
                YamlFrontMatterNode("flowMapping", ["{key: val}"])
            ])

        assertRenderedEquals(doc, "---\nflowMapping: {key: val}\n---\n\nMarkdown content\n")
    }

    func testValueContainingHashComment() {
        let doc =
            buildDocumentWithFrontMatter([
                YamlFrontMatterNode("key", ["value # not a comment"])
            ])

        assertRenderedEquals(doc, "---\nkey: 'value # not a comment'\n---\n\nMarkdown content\n")
    }

    func testValueContainingApostrophe() {
        let doc =
            buildDocumentWithFrontMatter([
                YamlFrontMatterNode("key", ["it's a test"])
            ])

        assertRenderedEquals(doc, "---\nkey: 'it''s a test'\n---\n\nMarkdown content\n")
    }

    func testEmptyStringValue() {
        let doc =
            buildDocumentWithFrontMatter([
                YamlFrontMatterNode("empty", [""])
            ])

        assertRenderedEquals(doc, "---\nempty: ''\n---\n\nMarkdown content\n")
    }

    func testValueStartingWithDoubleQuote() {
        let doc =
            buildDocumentWithFrontMatter([
                YamlFrontMatterNode("key", ["\"quotes within value\""])
            ])

        assertRenderedEquals(doc, "---\nkey: '\"quotes within value\"'\n---\n\nMarkdown content\n")
    }

    private func buildDocumentWithFrontMatter(_ frontMatterNodes: [YamlFrontMatterNode]) -> Document {
        let doc = Document()

        let frontmatter = YamlFrontMatterBlock()
        for frontMatterNode in frontMatterNodes {
            frontmatter.appendChild(frontMatterNode)
        }
        doc.appendChild(frontmatter)

        let para = Paragraph()
        para.appendChild(Text("Markdown content"))
        doc.appendChild(para)

        return doc
    }

    private func assertRoundTrip(_ input: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(renderer.render(parser.parse(input)), input, file: file, line: line)
    }

    private func assertRenderedEquals(_ inputNode: Node, _ expectedOutput: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(renderer.render(inputNode), expectedOutput, file: file, line: line)
    }
}
