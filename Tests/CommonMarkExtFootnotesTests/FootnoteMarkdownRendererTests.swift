import XCTest
import CommonMark
import CommonMarkExtFootnotes

/// 移植自 commonmark-ext-footnotes/.../FootnoteMarkdownRendererTest.java
final class FootnoteMarkdownRendererTests: XCTestCase {

    private static let extensions: [any Extension] = [
        FootnotesExtension.builder().inlineFootnotes(true).build()
    ]
    private static let parser = Parser.builder().extensions(extensions).build()
    private static let renderer = MarkdownRenderer.builder().extensions(extensions).build()

    func testSimple() {
        assertRoundTrip("Test [^foo]\n\n[^foo]: note\n")
    }

    func testUnreferenced() {
        // Whether a reference has a corresponding definition or vice versa shouldn't matter for
        // Markdown rendering.
        assertRoundTrip("Test [^foo]\n\n[^foo]: one\n\n[^bar]: two\n")
    }

    func testFootnoteWithBlock() {
        assertRoundTrip("Test [^foo]\n\n[^foo]: - foo\n    - bar\n")
    }

    func testBackslashInLabel() {
        assertRoundTrip("[^\\foo]\n\n[^\\foo]: note\n")
    }

    func testMultipleLines() {
        assertRoundTrip("Test [^1]\n\n[^1]: footnote l1\n    footnote l2\n")
    }

    func testMultipleParagraphs() {
        // Note that the line between p1 and p2 could be blank too (instead of 4 spaces), but we
        // currently don't preserve that information.
        assertRoundTrip("Test [^1]\n\n[^1]: footnote p1\n    \n    footnote p2\n")
    }

    func testInline() {
        assertRoundTrip("^[test *foo*]\n")
    }

    private func assertRoundTrip(_ input: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(parseAndRender(input), input, file: file, line: line)
    }

    private func parseAndRender(_ source: String) -> String {
        Self.renderer.render(Self.parser.parse(source))
    }
}
