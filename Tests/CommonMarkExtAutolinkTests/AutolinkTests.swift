import XCTest
import CommonMark
import CommonMarkExtAutolink
import CommonMarkTestUtil

/// 移植自 commonmark-ext-autolink/src/test/java/org/commonmark/ext/autolink/AutolinkTest.java
final class AutolinkTests: XCTestCase, RenderingTestCase {

    private static let extensions: [any Extension] = [AutolinkExtension()]
    private static let parser = Parser { $0.extensions = extensions }
    private static let renderer = HtmlRenderer { $0.extensions = extensions }

    private static let noWwwExtensions: [any Extension] = [
        AutolinkExtension(linkTypes: [.url, .email])
    ]
    private static let noWwwParser = Parser { $0.extensions = noWwwExtensions }
    private static let noWwwRenderer = HtmlRenderer { $0.extensions = noWwwExtensions }

    func testOneTextNode() {
        assertRendering(
            "foo http://one.org/ bar http://two.org/",
            "<p>foo <a href=\"http://one.org/\">http://one.org/</a> bar <a href=\"http://two.org/\">http://two.org/</a></p>\n")
    }

    func testTextNodeAndOthers() {
        assertRendering(
            "foo http://one.org/ bar `code` baz http://two.org/",
            "<p>foo <a href=\"http://one.org/\">http://one.org/</a> bar <code>code</code> baz <a href=\"http://two.org/\">http://two.org/</a></p>\n")
    }

    func testTricky() {
        assertRendering(
            "http://example.com/one. Example 2 (see http://example.com/two). Example 3: http://example.com/foo_(bar)",
            "<p><a href=\"http://example.com/one\">http://example.com/one</a>. "
                + "Example 2 (see <a href=\"http://example.com/two\">http://example.com/two</a>). "
                + "Example 3: <a href=\"http://example.com/foo_(bar)\">http://example.com/foo_(bar)</a></p>\n")
    }

    func testEmailUsesMailto() {
        assertRendering(
            "foo@example.com",
            "<p><a href=\"mailto:foo@example.com\">foo@example.com</a></p>\n")
    }

    func testEmailWithTldNotLinked() {
        assertRendering("foo@com", "<p>foo@com</p>\n")
    }

    func testDontLinkTextWithinLinks() {
        assertRendering(
            "<http://example.com>",
            "<p><a href=\"http://example.com\">http://example.com</a></p>\n")
    }

    func testWwwLinks() {
        assertRendering(
            "www.example.com",
            "<p><a href=\"http://www.example.com\">www.example.com</a></p>\n")
    }

    func testNoWwwLinks() {
        let html = Self.noWwwRenderer.render(Self.noWwwParser.parse("www.example.com"))
        XCTAssertEqual(html, "<p>www.example.com</p>\n")
    }

    func testSourceSpans() {
        let parser = Parser {
            $0.extensions = Self.extensions
            $0.includeSourceSpans = .blocksAndInlines
        }
        let s = """
            abc
            http://example.com/one
            def http://example.com/two
            ghi http://example.com/three jkl

            """
        let document = parser.parse(s)

        let paragraph = document.firstChild as! Paragraph
        let abc = paragraph.firstChild as! Text
        XCTAssertEqual(abc.sourceSpans, [SourceSpan(lineIndex: 0, columnIndex: 0, inputIndex: 0, length: 3)])

        XCTAssertTrue(abc.next is SoftLineBreak)

        let one = abc.next!.next as! Link
        XCTAssertEqual(one.destination, "http://example.com/one")
        XCTAssertEqual(one.sourceSpans, [SourceSpan(lineIndex: 1, columnIndex: 0, inputIndex: 4, length: 22)])

        XCTAssertTrue(one.next is SoftLineBreak)

        let def = one.next!.next as! Text
        XCTAssertEqual(def.literal, "def ")
        XCTAssertEqual(def.sourceSpans, [SourceSpan(lineIndex: 2, columnIndex: 0, inputIndex: 27, length: 4)])

        let two = def.next as! Link
        XCTAssertEqual(two.destination, "http://example.com/two")
        XCTAssertEqual(two.sourceSpans, [SourceSpan(lineIndex: 2, columnIndex: 4, inputIndex: 31, length: 22)])

        XCTAssertTrue(two.next is SoftLineBreak)

        let ghi = two.next!.next as! Text
        XCTAssertEqual(ghi.literal, "ghi ")
        XCTAssertEqual(ghi.sourceSpans, [SourceSpan(lineIndex: 3, columnIndex: 0, inputIndex: 54, length: 4)])

        let three = ghi.next as! Link
        XCTAssertEqual(three.destination, "http://example.com/three")
        XCTAssertEqual(three.sourceSpans, [SourceSpan(lineIndex: 3, columnIndex: 4, inputIndex: 58, length: 24)])

        let jkl = three.next as! Text
        XCTAssertEqual(jkl.literal, " jkl")
        XCTAssertEqual(jkl.sourceSpans, [SourceSpan(lineIndex: 3, columnIndex: 28, inputIndex: 82, length: 4)])
    }

    func render(_ source: String) -> String {
        Self.renderer.render(Self.parser.parse(source))
    }
}
