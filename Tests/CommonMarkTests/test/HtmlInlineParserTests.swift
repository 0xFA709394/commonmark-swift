import XCTest
@testable import CommonMark
import CommonMarkTestUtil

/// 移植自 commonmark/src/test/java/org/commonmark/test/HtmlInlineParserTest.java
final class HtmlInlineParserTests: XCTestCase, RenderingTestCase {

    private static let parser = Parser.builder().build()
    private static let renderer = HtmlRenderer.builder().build()

    func testComment() {
        assertRendering("inline <!---->", "<p>inline <!----></p>\n")
        assertRendering("inline <!-- -> -->", "<p>inline <!-- -> --></p>\n")
        assertRendering("inline <!-- -- -->", "<p>inline <!-- -- --></p>\n")
        assertRendering("inline <!-- --->", "<p>inline <!-- ---></p>\n")
        assertRendering("inline <!-- ---->", "<p>inline <!-- ----></p>\n")
        assertRendering("inline <!-->-->", "<p>inline <!-->--&gt;</p>\n")
        assertRendering("inline <!--->-->", "<p>inline <!--->--&gt;</p>\n")
    }

    func testCdata() {
        assertRendering("inline <![CDATA[]]>", "<p>inline <![CDATA[]]></p>\n")
        assertRendering("inline <![CDATA[ ] ]] ]]>", "<p>inline <![CDATA[ ] ]] ]]></p>\n")
    }

    func testAfterFailedAttempt() {
        // A `<` that doesn't start inline HTML must not stop a later one from being parsed
        assertRendering("inline <!- <!-- a -->", "<p>inline &lt;!- <!-- a --></p>\n")
        assertRendering("inline <?? <?php ?>", "<p>inline &lt;?? <?php ?></p>\n")
        assertRendering("inline <![x]]> <![CDATA[a]]>", "<p>inline &lt;![x]]&gt; <![CDATA[a]]></p>\n")
        assertRendering("inline <!foo> <!bar baz>", "<p>inline &lt;!foo&gt; <!bar baz></p>\n")
    }

    func testUnterminatedConstructDoesNotAffectLaterParagraph() {
        // A scan that reaches the end of the input only says something about the inline snippet
        // it ran in, and a parser is created for each of those
        assertRendering("x <?a\n\nx <?b?>", "<p>x &lt;?a</p>\n<p>x <?b?></p>\n")
        assertRendering("x <!--a\n\nx <!--b-->", "<p>x &lt;!--a</p>\n<p>x <!--b--></p>\n")
        assertRendering(
            "x <![CDATA[a\n\nx <![CDATA[b]]>", "<p>x &lt;![CDATA[a</p>\n<p>x <![CDATA[b]]></p>\n")
        assertRendering("x <!A a\n\nx <!A b>", "<p>x &lt;!A a</p>\n<p>x <!A b></p>\n")
    }

    func testDeclaration() {
        // Whitespace is mandatory
        assertRendering("inline <!FOO>", "<p>inline &lt;!FOO&gt;</p>\n")
        assertRendering("inline <!FOO >", "<p>inline <!FOO ></p>\n")
        assertRendering("inline <!FOO 'bar'>", "<p>inline <!FOO 'bar'></p>\n")

        // Lowercase
        assertRendering("inline <!foo bar>", "<p>inline <!foo bar></p>\n")
    }

    func render(_ source: String) -> String {
        Self.renderer.render(Self.parser.parse(source))
    }
}
