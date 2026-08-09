import XCTest
@testable import CommonMark
import CommonMarkTestUtil

/// 移植自 commonmark/src/test/java/org/commonmark/test/RegressionTest.java
final class RegressionTests: XCTestCase, RenderingTestCase {

    private static let parser = Parser.builder().build()
    // The spec says URL-escaping is optional, but the examples assume that it's enabled.
    private static let renderer = HtmlRenderer.builder().percentEncodeUrls(true).build()

    // The only difference is that we don't change `%28` and `%29` to `(` and `)` (percent
    // encoding is preserved)
    private static let overriddenExamples: [String: String] = [
        "[XSS](javascript&amp;colon;alert%28&#039;XSS&#039;%29)\n":
            "<p><a href=\"javascript&amp;colon;alert%28'XSS'%29\">XSS</a></p>\n",
        // Callers should handle BOMs
        "\u{FEFF}# Hi\n": "<p>\u{FEFF}# Hi</p>\n",
    ]

    func testHtmlRendering() {
        for url in TestResources.regressions(in: testResourceBundle) {
            for example in ExampleReader.readExamples(url) {
                let expectedHtml = Self.overriddenExamples[example.source] ?? example.html
                let actual = render(example.source)
                let expectedShown = Asserts.showTabs(expectedHtml + "\n\n" + example.source)
                let actualShown = Asserts.showTabs(actual + "\n\n" + example.source)
                XCTAssertEqual(actualShown, expectedShown, "\(example)")
            }
        }
    }

    func render(_ source: String) -> String {
        Self.renderer.render(Self.parser.parse(source))
    }
}
