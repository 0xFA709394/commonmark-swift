import XCTest
import CommonMark
import CommonMarkExtAutolink
import CommonMarkTestUtil

/// 移植自 commonmark-ext-autolink/src/test/java/org/commonmark/ext/autolink/AutolinkTest.java
final class AutolinkTests: XCTestCase, RenderingTestCase {

    private static let extensions: [any Extension] = [AutolinkExtension.create()]
    private static let parser = Parser.builder().extensions(extensions).build()
    private static let renderer = HtmlRenderer.builder().extensions(extensions).build()

    private static let noWwwExtensions: [any Extension] = [
        AutolinkExtension.builder().linkTypes(.url, .email).build()
    ]
    private static let noWwwParser = Parser.builder().extensions(noWwwExtensions).build()
    private static let noWwwRenderer = HtmlRenderer.builder().extensions(noWwwExtensions).build()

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
        let parser =
            Parser.builder()
            .extensions(Self.extensions)
            .includeSourceSpans(.blocksAndInlines)
            .build()
        let s = """
            abc
            http://example.com/one
            def http://example.com/two
            ghi http://example.com/three jkl

            """
        let document = parser.parse(s)

        let paragraph = document.firstChild as! Paragraph
        let abc = paragraph.firstChild as! Text
        XCTAssertEqual(abc.sourceSpans, [SourceSpan.of(0, 0, 0, 3)])

        XCTAssertTrue(abc.next is SoftLineBreak)

        let one = abc.next!.next as! Link
        XCTAssertEqual(one.destination, "http://example.com/one")
        XCTAssertEqual(one.sourceSpans, [SourceSpan.of(1, 0, 4, 22)])

        XCTAssertTrue(one.next is SoftLineBreak)

        let def = one.next!.next as! Text
        XCTAssertEqual(def.literal, "def ")
        XCTAssertEqual(def.sourceSpans, [SourceSpan.of(2, 0, 27, 4)])

        let two = def.next as! Link
        XCTAssertEqual(two.destination, "http://example.com/two")
        XCTAssertEqual(two.sourceSpans, [SourceSpan.of(2, 4, 31, 22)])

        XCTAssertTrue(two.next is SoftLineBreak)

        let ghi = two.next!.next as! Text
        XCTAssertEqual(ghi.literal, "ghi ")
        XCTAssertEqual(ghi.sourceSpans, [SourceSpan.of(3, 0, 54, 4)])

        let three = ghi.next as! Link
        XCTAssertEqual(three.destination, "http://example.com/three")
        XCTAssertEqual(three.sourceSpans, [SourceSpan.of(3, 4, 58, 24)])

        let jkl = three.next as! Text
        XCTAssertEqual(jkl.literal, " jkl")
        XCTAssertEqual(jkl.sourceSpans, [SourceSpan.of(3, 28, 82, 4)])
    }

    func render(_ source: String) -> String {
        Self.renderer.render(Self.parser.parse(source))
    }
}
