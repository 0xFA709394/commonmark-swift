import XCTest
@testable import CommonMark
import CommonMarkTestUtil

/// 移植自 commonmark/src/test/java/org/commonmark/test/FencedCodeBlockParserTest.java
final class FencedCodeBlockParserTests: XCTestCase, RenderingTestCase {

    private static let parser = Parser.builder().build()
    private static let renderer = HtmlRenderer.builder().build()

    func testBacktickInfo() {
        let s = "```info ~ test\ncode\n```"
        let document = Self.parser.parse(s)
        let codeBlock = document.firstChild as! FencedCodeBlock
        XCTAssertEqual(codeBlock.info, "info ~ test")
        XCTAssertEqual(codeBlock.literal, "code\n")
    }

    func testBacktickInfoDoesntAllowBacktick() {
        assertRendering(
            "```info ` test\ncode\n```",
            "<p>```info ` test\ncode</p>\n<pre><code></code></pre>\n")
    }

    func testBacktickAndTildeCantBeMixed() {
        assertRendering(
            "``~`\ncode\n``~`",
            "<p><code>~` code </code>~`</p>\n")
    }

    func testClosingCanHaveSpacesAfter() {
        assertRendering(
            "```\ncode\n```  \n",
            "<pre><code>code\n</code></pre>\n")
    }

    func testClosingCanNotHaveNonSpaces() {
        assertRendering(
            "```\ncode\n``` a\n",
            "<pre><code>code\n``` a\n</code></pre>\n")
    }

    func testIssue151() {
        assertRendering(
            "```\nthis code\n\nshould not have BRs or paragraphs in it\nok\n```\n",
            "<pre><code>this code\n\nshould not have BRs or paragraphs in it\nok\n</code></pre>\n")
    }

    func render(_ source: String) -> String {
        Self.renderer.render(Self.parser.parse(source))
    }
}
