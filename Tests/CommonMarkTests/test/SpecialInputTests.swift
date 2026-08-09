import XCTest
@testable import CommonMark
import CommonMarkTestUtil

/// 移植自 commonmark/src/test/java/org/commonmark/test/SpecialInputTest.java
final class SpecialInputTests: XCTestCase, RenderingTestCase {

    private static let parser = Parser.builder().build()
    private static let renderer = HtmlRenderer.builder().build()

    func testEmpty() {
        assertRendering("", "")
    }

    func testNullCharacterShouldBeReplaced() {
        assertRendering("foo\0bar", "<p>foo\u{FFFD}bar</p>\n")
    }

    func testNullCharacterEntityShouldBeReplaced() {
        assertRendering("foo&#0;bar", "<p>foo\u{FFFD}bar</p>\n")
    }

    func testCrLfAsLineSeparatorShouldBeParsed() {
        assertRendering("foo\r\nbar", "<p>foo\nbar</p>\n")
    }

    func testCrLfAtEndShouldBeParsed() {
        assertRendering("foo\r\n", "<p>foo</p>\n")
    }

    func testMixedLineSeparators() {
        assertRendering(
            "- a\n- b\r- c\r\n- d",
            "<ul>\n<li>a</li>\n<li>b</li>\n<li>c</li>\n<li>d</li>\n</ul>\n")
        assertRendering(
            "a\n\nb\r\rc\r\n\r\nd\n\re", "<p>a</p>\n<p>b</p>\n<p>c</p>\n<p>d</p>\n<p>e</p>\n")
    }

    func testSurrogatePair() {
        assertRendering("surrogate pair: \u{1D11E}", "<p>surrogate pair: \u{1D11E}</p>\n")
    }

    func testSurrogatePairInLinkDestination() {
        assertRendering("[title](\u{1D11E})", "<p><a href=\"\u{1D11E}\">title</a></p>\n")
    }

    func testIndentedCodeBlockWithMixedTabsAndSpaces() {
        assertRendering("    foo\n\tbar", "<pre><code>foo\nbar\n</code></pre>\n")
    }

    func testTightListInBlockQuote() {
        assertRendering(
            "> *\n> * a\n",
            """
            <blockquote>
            <ul>
            <li></li>
            <li>a</li>
            </ul>
            </blockquote>

            """)
    }

    func testLooseListInBlockQuote() {
        // Second line in block quote is considered blank for purpose of loose list
        assertRendering(
            "> *\n>\n> * a\n",
            """
            <blockquote>
            <ul>
            <li></li>
            <li>
            <p>a</p>
            </li>
            </ul>
            </blockquote>

            """)
    }

    func testLineWithOnlySpacesAfterListBullet() {
        assertRendering(
            "- \n \n  foo\n",
            """
            <ul>
            <li></li>
            </ul>
            <p>foo</p>

            """)
    }

    func testListWithTwoSpacesForFirstBullet() {
        // We have two spaces after the bullet, but no content. With content, the next line would
        // be required
        assertRendering(
            "* \n  foo\n",
            """
            <ul>
            <li>foo</li>
            </ul>

            """)
    }

    func testOrderedListMarkerOnly() {
        assertRendering(
            "2.\n",
            """
            <ol start="2">
            <li></li>
            </ol>

            """)
    }

    func testColumnIsInTabOnPreviousLine() {
        assertRendering(
            "- foo\n\n\tbar\n\n# baz\n",
            """
            <ul>
            <li>
            <p>foo</p>
            <p>bar</p>
            </li>
            </ul>
            <h1>baz</h1>

            """)
        assertRendering(
            "- foo\n\n\tbar\n# baz\n",
            """
            <ul>
            <li>
            <p>foo</p>
            <p>bar</p>
            </li>
            </ul>
            <h1>baz</h1>

            """)
    }

    func testLinkLabelWithBracket() {
        assertRendering(
            "[a[b]\n\n[a[b]: /\n",
            """
            <p>[a[b]</p>
            <p>[a[b]: /</p>

            """)
        assertRendering(
            "[a]b]\n\n[a]b]: /\n",
            """
            <p>[a]b]</p>
            <p>[a]b]: /</p>

            """)
        assertRendering(
            "[a[b]]\n\n[a[b]]: /\n",
            """
            <p>[a[b]]</p>
            <p>[a[b]]: /</p>

            """)
    }

    func testLinkLabelLength() {
        let label1 = String(repeating: "a", count: 999)
        assertRendering(
            "[foo][\(label1)]\n\n[\(label1)]: /\n",
            """
            <p><a href="/">foo</a></p>

            """)
        assertRendering(
            "[foo][x\(label1)]\n\n[x\(label1)]: /\n",
            """
            <p>[foo][x\(label1)]</p>
            <p>[x\(label1)]: /</p>

            """)
        assertRendering(
            "[foo][\n\(label1)]\n\n[\n\(label1)]: /\n",
            """
            <p>[foo][
            \(label1)]</p>
            <p>[
            \(label1)]: /</p>

            """)

        let label2 = String(repeating: "a\n", count: 499)
        assertRendering(
            "[foo][\(label2)]\n\n[\(label2)]: /\n",
            """
            <p><a href="/">foo</a></p>

            """)
        assertRendering(
            "[foo][12\(label2)]\n\n[12\(label2)]: /\n",
            """
            <p>[foo][12\(label2)]</p>
            <p>[12\(label2)]: /</p>

            """)
    }

    func testLinkDestinationEscaping() {
        // Backslash escapes `)`
        assertRendering("[foo](\\))", "<p><a href=\")\">foo</a></p>\n")
        // ` ` is not escapable, so the backslash is a literal backslash and there's an optional
        // space at the end
        assertRendering("[foo](\\ )", "<p><a href=\"\\\">foo</a></p>\n")
        // Backslash is a literal, so valid
        assertRendering("[foo](<a\\b>)", "<p><a href=\"a\\b\">foo</a></p>\n")
        // Backslash escapes `>` but there's another `>`, valid
        assertRendering("[foo](<a\\>>)", "<p><a href=\"a&gt;\">foo</a></p>\n")

        // This is a tricky one. There's `<` so we try to parse it as a `<` link but fail.
        assertRendering("[foo](<\\>)", "<p>[foo](&lt;&gt;)</p>\n")
    }

    // commonmark/CommonMark#468
    func testLinkReferenceBackslash() {
        // Backslash escapes ']', so not a valid link label
        assertRendering("[\\]: test", "<p>[]: test</p>\n")
        // Backslash is a literal, so valid
        assertRendering(
            "[a\\b]\n\n[a\\b]: test\n",
            """
            <p><a href="test">a\\b</a></p>

            """)
        // Backslash escapes `]` but there's another `]`, valid
        assertRendering(
            "[a\\]]\n\n[a\\]]: test\n",
            """
            <p><a href="test">a]</a></p>

            """)
    }

    // commonmark/cmark#177
    func testEmphasisMultipleOf3Rule() {
        assertRendering("a***b* c*", "<p>a*<em><em>b</em> c</em></p>\n")
    }

    // https://github.com/commonmark/cmark/issues/383
    func testEmphasis() {
        assertRendering(
            "*****Hello*world****", "<p>**<em><strong>Hello<em>world</em></strong></em></p>\n")
    }

    func testRenderEvenRegexpProducesStackoverflow() {
        _ = render(
            "Contents: <!--[if gte mso 9]> <w:LatentStyles DefLockedState=\"false\" DefUnhideWhenUsed=\"false\" DefSemiHidden=\"false\" DefQFormat=\"false\" DefPriority=\"99\" LatentStyleCount=\"371\">  <w:xxx Locked=\"false\" Priority=\"52\" Name=\"Grid Table 7 Colorful 6\"/> <w:xxx Locked=\"false\" Priority=\"46\" Name=\"List Table 1 Light\"/> <w:xxx Locked=\"false\" Priority=\"47\" Name=\"List Table 2\"/> <w:xxx Locked=\"false\" Priority=\"48\" Name=\"List Table 3\"/> <w:xxx Locked=\"false\" Priority=\"49\" Name=\"List Table 4\"/> <w:xxx Locked=\"false\" Priority=\"50\" Name=\"List Table 5 Dark\"/> <w:xxx Locked=\"false\" Priority=\"51\" Name=\"List Table 6 Colorful\"/> <w:xxx Locked=\"false\" Priority=\"52\" Name=\"List Table 7 Colorful\"/> <w:xxx Locked=\"false\" Priority=\"46\" Name=\"List Table 1 Light Accent 1\"/> <w:xxx Locked=\"false\" Priority=\"47\" Name=\"List Table 2 Accent 1\"/> <w:xxx Locked=\"false\" Priority=\"48\" Name=\"List Table 3 Accent 1\"/> <w:xxx Locked=\"false\" Priority=\"49\" Name=\"List Table 4 Accent 1\"/> <w:xxx Locked=\"false\" Priority=\"50\" Name=\"List Table 5 Dark Accent 1\"/>  <w:xxx Locked=\"false\" Priority=\"52\" Name=\"List Table 7 Colorful Accent 1\"/> <w:xxx Locked=\"false\" Priority=\"46\" Name=\"List Table 1 Light Accent 2\"/> <w:xxx Locked=\"false\" Priority=\"47\" Name=\"List Table 2 Accent 2\"/> <w:xxx Locked=\"false\" Priority=\"48\" Name=\"List Table 3 Accent 2\"/> <w:xxx Locked=\"false\" Priority=\"49\" Name=\"List Table 4 Accent 2\"/> <w:xxx Locked=\"false\" Priority=\"50\" Name=\"List Table 5 Dark Accent 2\"/> <w:xxx Locked=\"false\" Priority=\"51\" Name=\"List Table 6 Colorful Accent 2\"/> <w:xxx Locked=\"false\" Priority=\"52\" Name=\"List Table 7 Colorful Accent 2\"/> <w:xxx Locked=\"false\" Priority=\"46\" Name=\"List Table 1 Light Accent 3\"/> <w:xxx Locked=\"false\" Priority=\"47\" Name=\"List Table 2 Accent 3\"/> <w:xxx Locked=\"false\" Priority=\"48\" Name=\"List Table 3 Accent 3\"/> <w:xxx Locked=\"false\" Priority=\"49\" Name=\"List Table 4 Accent 3\" /> <w:xxx Locked=\"false\" Priority=\"50\" Name=\"List Table 5 Dark Accent 3\"/><w:xxx Locked=\"false\" Priority=\"51\" Name=\"List Table 6 Colorful Accent 3\"/></xml>")
    }

    func testDeeplyIndentedList() {
        assertRendering(
            "* one\n  * two\n    * three\n      * four\n",
            """
            <ul>
            <li>one
            <ul>
            <li>two
            <ul>
            <li>three
            <ul>
            <li>four</li>
            </ul>
            </li>
            </ul>
            </li>
            </ul>
            </li>
            </ul>

            """)
    }

    func testTrailingTabs() {
        // The tab is not treated as 4 spaces here and so does not result in a hard line break,
        // but is just preserved. This matches what commonmark.js did at the time of writing.
        assertRendering("a\t\nb\n", "<p>a\t\nb</p>\n")
    }

    func testUnicodePunctuationEmphasis() {
        // The character here is: U+12470 CUNEIFORM PUNCTUATION SIGN OLD ASSYRIAN WORD DIVIDER
        // Which is in Unicode category "Po" and needs 2 code units in UTF-16. That means to
        // implement it correctly, we need to check code points, not UTF-16 code units.
        // Note that currently the reference implementation doesn't implement this correctly
        // (resulting in no <em>).
        assertRendering("foo\u{12470}_(bar)_", "<p>foo\u{12470}<em>(bar)</em></p>\n")
    }

    func testHtmlBlockInterruptingList() {
        assertRendering(
            "- <script>\n- some text\nsome other text\n</script>\n",
            """
            <ul>
            <li>
            <script>
            </li>
            <li>some text
            some other text
            </script></li>
            </ul>

            """)

        assertRendering(
            "- <script>\n- some text\nsome other text\n\n</script>\n",
            """
            <ul>
            <li>
            <script>
            </li>
            <li>some text
            some other text</li>
            </ul>
            </script>

            """)
    }

    func testEmphasisAfterHardLineBreak() {
        assertRendering(
            "Hello  \n**Bar**\nFoo\n",
            """
            <p>Hello<br />
            <strong>Bar</strong>
            Foo</p>

            """)

        assertRendering(
            "Hello  \n**Bar**  \nFoo\n",
            """
            <p>Hello<br />
            <strong>Bar</strong><br />
            Foo</p>

            """)
    }

    func render(_ source: String) -> String {
        Self.renderer.render(Self.parser.parse(source))
    }
}
