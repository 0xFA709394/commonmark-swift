import XCTest
@testable import CommonMark
import CommonMarkTestUtil

/// 移植自 commonmark/src/test/java/org/commonmark/renderer/markdown/SpecMarkdownRendererTest.java
///
/// Tests Markdown rendering using the examples in the spec like this:
///
/// 1. Parses the source to an AST and then renders it back to Markdown
/// 2. Parses that to an AST and then renders it to HTML
/// 3. Compares that HTML to the expected HTML of the example: If it's the same, then the
///    expected elements were preserved in the Markdown rendering
final class SpecMarkdownRendererTests: XCTestCase {

    private static let markdownRenderer = MarkdownRenderer.builder().build()
    // The spec says URL-escaping is optional, but the examples assume that it's enabled.
    private static let htmlRenderer = HtmlRenderer.builder().percentEncodeUrls(true).build()

    func testCoverage() {
        let examples = ExampleReader.readExamples(TestResources.spec(in: testResourceBundle))
        var passes: [Example] = []
        var fails: [(Example, String, String)] = []
        for example in examples {
            let markdown = renderMarkdown(example.source)
            let rendered = renderHtml(markdown)
            if rendered == example.html {
                passes.append(example)
            } else {
                fails.append((example, markdown, rendered))
            }
        }

        for (fail, markdown, rendered) in fails {
            print("Failed: \(fail)")
            print("````````````````````````````````")
            print(fail.source, terminator: "")
            print("````````````````````````````````")
            print("Rendered markdown:")
            print("````````````````````````````````")
            print(markdown, terminator: "")
            print("````````````````````````````````")
            print("Expected HTML: \(fail.html)")
            print("Actual HTML: \(rendered)")
        }

        XCTAssertGreaterThanOrEqual(passes.count, 652)
        XCTAssertTrue(fails.isEmpty)
    }

    private func parse(_ source: String) -> Node {
        Parser.builder().build().parse(source)
    }

    private func renderMarkdown(_ source: String) -> String {
        Self.markdownRenderer.render(parse(source))
    }

    private func renderHtml(_ source: String) -> String {
        // The spec uses "rightwards arrow" to show tabs
        Self.htmlRenderer.render(parse(source)).replacingOccurrences(of: "\t", with: "\u{2192}")
    }
}
