import XCTest
import CommonMark
import CommonMarkExtYAMLFrontMatter

/// 移植自 commonmark-ext-yaml-front-matter/.../YamlFrontMatterMarkdownRendererRawContentTest.java
final class YamlFrontMatterMarkdownRendererRawContentTests: XCTestCase {

    private static let extensions: [any Extension] = [
        YamlFrontMatterExtension(parserFactory: RawContentParser.Factory())
    ]
    private let parser = Parser.builder().extensions(YamlFrontMatterMarkdownRendererRawContentTests.extensions).build()
    private let renderer = MarkdownRenderer.builder().extensions(YamlFrontMatterMarkdownRendererRawContentTests.extensions).build()

    func testRoundTripSimple() {
        assertRoundTrip("---\ntitle: My Document\n---\n\nMarkdown content\n")
    }

    func testAppendMissingTrailingNewline() {
        let input = "---\nhello: world\n---\n\ngreat"

        let document = parser.parse(input)
        let contentNode = document.firstChild!.firstChild as! YamlFrontMatterRawContent

        contentNode.content = "see: you    "

        assertRenderedEquals(document, "---\nsee: you    \n---\n\ngreat\n")
    }

    private func assertRoundTrip(_ input: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(renderer.render(parser.parse(input)), input, file: file, line: line)
    }

    private func assertRenderedEquals(_ inputNode: Node, _ expectedOutput: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(renderer.render(inputNode), expectedOutput, file: file, line: line)
    }
}
