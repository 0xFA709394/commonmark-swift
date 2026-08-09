import XCTest
import CommonMark
import CommonMarkExtIns
import CommonMarkTestUtil

/// 移植自 commonmark-ext-ins/src/test/java/org/commonmark/ext/ins/InsTest.java
final class InsTests: XCTestCase, RenderingTestCase {

    private static let extensions: [any Extension] = [InsExtension.create()]
    private static let parser = Parser.builder().extensions(extensions).build()
    private static let renderer = HtmlRenderer.builder().extensions(extensions).build()
    private static let contentRenderer = TextContentRenderer.builder().extensions(extensions).build()

    func testOnePlusIsNotEnough() {
        assertRendering("+foo+", "<p>+foo+</p>\n")
    }

    func testTwoPlusesYay() {
        assertRendering("++foo++", "<p><ins>foo</ins></p>\n")
    }

    func testFourPlusesNope() {
        assertRendering("foo ++++", "<p>foo ++++</p>\n")
    }

    func testUnmatched() {
        assertRendering("++foo", "<p>++foo</p>\n")
        assertRendering("foo++", "<p>foo++</p>\n")
    }

    func testThreeInnerThree() {
        assertRendering("+++foo+++", "<p>+<ins>foo</ins>+</p>\n")
    }

    func testTwoInnerThree() {
        assertRendering("++foo+++", "<p><ins>foo</ins>+</p>\n")
    }

    func testPlusesInside() {
        assertRendering("++foo+bar++", "<p><ins>foo+bar</ins></p>\n")
        assertRendering("++foo++bar++", "<p><ins>foo</ins>bar++</p>\n")
        assertRendering("++foo+++bar++", "<p><ins>foo</ins>+bar++</p>\n")
        assertRendering("++foo++++bar++", "<p><ins>foo</ins><ins>bar</ins></p>\n")
        assertRendering("++foo+++++bar++", "<p><ins>foo</ins>+<ins>bar</ins></p>\n")
        assertRendering("++foo++++++bar++", "<p><ins>foo</ins>++<ins>bar</ins></p>\n")
        assertRendering("++foo+++++++bar++", "<p><ins>foo</ins>+++<ins>bar</ins></p>\n")
    }

    func testInsWholeParagraphWithOtherDelimiters() {
        assertRendering(
            "++Paragraph with *emphasis* and __strong emphasis__++",
            "<p><ins>Paragraph with <em>emphasis</em> and <strong>strong emphasis</strong></ins></p>\n")
    }

    func testInsideBlockQuote() {
        assertRendering(
            "> underline ++that++",
            "<blockquote>\n<p>underline <ins>that</ins></p>\n</blockquote>\n")
    }

    func testDelimited() {
        let document = Self.parser.parse("++foo++")
        let ins = document.firstChild!.firstChild as! Ins
        XCTAssertEqual(ins.openingDelimiter, "++")
        XCTAssertEqual(ins.closingDelimiter, "++")
    }

    func testTextContentRenderer() {
        let document = Self.parser.parse("++foo++")
        XCTAssertEqual(Self.contentRenderer.render(document), "foo")
    }

    func testSourceSpans() {
        let parser =
            Parser.builder()
            .extensions(Self.extensions)
            .includeSourceSpans(.blocksAndInlines)
            .build()

        let document = parser.parse("hey ++there++\n")
        let block = document.firstChild as! Paragraph
        let ins = block.lastChild!
        XCTAssertEqual(ins.sourceSpans, [SourceSpan.of(0, 4, 4, 9)])
    }

    func render(_ source: String) -> String {
        Self.renderer.render(Self.parser.parse(source))
    }
}
