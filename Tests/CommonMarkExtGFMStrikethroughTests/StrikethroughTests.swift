import XCTest
import CommonMark
import CommonMarkExtGFMStrikethrough
import CommonMarkTestUtil

/// 移植自 commonmark-ext-gfm-strikethrough/src/test/java/.../StrikethroughTest.java
final class StrikethroughTests: XCTestCase, RenderingTestCase {

    private static let extensions: [any Extension] = [StrikethroughExtension()]
    private static let parser = Parser { $0.extensions = extensions }
    private static let htmlRenderer = HtmlRenderer { $0.extensions = extensions }
    private static let contentRenderer = TextContentRenderer { $0.extensions = extensions }

    func testOneTildeIsEnough() {
        assertRendering("~foo~", "<p><del>foo</del></p>\n")
    }

    func testTwoTildesWorksToo() {
        assertRendering("~~foo~~", "<p><del>foo</del></p>\n")
    }

    func testFourTildesNope() {
        assertRendering("foo ~~~~", "<p>foo ~~~~</p>\n")
    }

    func testUnmatched() {
        assertRendering("~~foo", "<p>~~foo</p>\n")
        assertRendering("foo~~", "<p>foo~~</p>\n")
    }

    func testThreeInnerThree() {
        assertRendering("a ~~~foo~~~", "<p>a ~~~foo~~~</p>\n")
    }

    func testTwoInnerThree() {
        assertRendering("~~foo~~~", "<p>~~foo~~~</p>\n")
    }

    func testTildesInside() {
        assertRendering("~~foo~bar~~", "<p><del>foo~bar</del></p>\n")
        assertRendering("~~foo~~bar~~", "<p><del>foo</del>bar~~</p>\n")
        assertRendering("~~foo~~~bar~~", "<p><del>foo~~~bar</del></p>\n")
        assertRendering("~~foo~~~~bar~~", "<p><del>foo~~~~bar</del></p>\n")
        assertRendering("~~foo~~~~~bar~~", "<p><del>foo~~~~~bar</del></p>\n")
        assertRendering("~~foo~~~~~~bar~~", "<p><del>foo~~~~~~bar</del></p>\n")
    }

    func testStrikethroughWholeParagraphWithOtherDelimiters() {
        assertRendering(
            "~~Paragraph with *emphasis* and __strong emphasis__~~",
            "<p><del>Paragraph with <em>emphasis</em> and <strong>strong emphasis</strong></del></p>\n")
    }

    func testInsideBlockQuote() {
        assertRendering(
            "> strike ~~that~~",
            "<blockquote>\n<p>strike <del>that</del></p>\n</blockquote>\n")
    }

    func testDelimited() {
        let document = Self.parser.parse("~~foo~~")
        let strikethrough = document.firstChild!.firstChild as! Strikethrough
        XCTAssertEqual(strikethrough.openingDelimiter, "~~")
        XCTAssertEqual(strikethrough.closingDelimiter, "~~")
    }

    func testTextContentRenderer() {
        let document = Self.parser.parse("~~foo~~")
        XCTAssertEqual(Self.contentRenderer.render(document), "/foo/")
    }

    func testRequireTwoTildesOption() {
        let parser = Parser {
            $0.extensions = [StrikethroughExtension(requiresTwoTildes: true)]
            $0.customDelimiterProcessors = [SubscriptDelimiterProcessor()]
        }

        let document = parser.parse("~foo~ ~~bar~~")
        XCTAssertEqual(Self.contentRenderer.render(document), "(sub)foo(/sub) /bar/")
    }

    func testSourceSpans() {
        let parser = Parser {
            $0.extensions = Self.extensions
            $0.includeSourceSpans = .blocksAndInlines
        }

        let document = parser.parse("hey ~~there~~\n")
        let block = document.firstChild as! Paragraph
        let strikethrough = block.lastChild!
        XCTAssertEqual(strikethrough.sourceSpans, [SourceSpan(lineIndex: 0, columnIndex: 4, inputIndex: 4, length: 9)])
    }

    func render(_ source: String) -> String {
        Self.htmlRenderer.render(Self.parser.parse(source))
    }

    private final class SubscriptDelimiterProcessor: DelimiterProcessor {
        var openingCharacter: Character { "~" }
        var closingCharacter: Character { "~" }
        var minLength: Int { 1 }

        func process(_ openingRun: DelimiterRun, _ closingRun: DelimiterRun) -> Int {
            openingRun.opener.insertAfter(Text("(sub)"))
            closingRun.closer.insertBefore(Text("(/sub)"))
            return 1
        }
    }
}
