import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/test/SourceSpansTest.java
///
/// 偏差说明:Java 版每个 assertSpans 同时用 parse(String) 与 parseReader 验证;
/// parseReader 未移植,仅保留 parse(String) 路径。
final class SourceSpansTests: XCTestCase {

    private static let parser = Parser.builder().includeSourceSpans(.blocks).build()
    private static let inlinesParser = Parser.builder().includeSourceSpans(.blocksAndInlines).build()

    func testParagraph() {
        assertSpans("foo\n", Paragraph.self, SourceSpan.of(0, 0, 0, 3))
        assertSpans(
            "foo\nbar\n",
            Paragraph.self,
            SourceSpan.of(0, 0, 0, 3),
            SourceSpan.of(1, 0, 4, 3))
        assertSpans(
            "  foo\n  bar\n",
            Paragraph.self,
            SourceSpan.of(0, 0, 0, 5),
            SourceSpan.of(1, 0, 6, 5))
        assertSpans(
            "> foo\n> bar\n",
            Paragraph.self,
            SourceSpan.of(0, 2, 2, 3),
            SourceSpan.of(1, 2, 8, 3))
        assertSpans(
            "* foo\n  bar\n",
            Paragraph.self,
            SourceSpan.of(0, 2, 2, 3),
            SourceSpan.of(1, 2, 8, 3))
        assertSpans(
            "* foo\nbar\n",
            Paragraph.self,
            SourceSpan.of(0, 2, 2, 3),
            SourceSpan.of(1, 0, 6, 3))
    }

    func testThematicBreak() {
        assertSpans("---\n", ThematicBreak.self, SourceSpan.of(0, 0, 0, 3))
        assertSpans("  ---\n", ThematicBreak.self, SourceSpan.of(0, 0, 0, 5))
        assertSpans("> ---\n", ThematicBreak.self, SourceSpan.of(0, 2, 2, 3))
    }

    func testAtxHeading() {
        assertSpans("# foo", Heading.self, SourceSpan.of(0, 0, 0, 5))
        assertSpans(" # foo", Heading.self, SourceSpan.of(0, 0, 0, 6))
        assertSpans("## foo ##", Heading.self, SourceSpan.of(0, 0, 0, 9))
        assertSpans("> # foo", Heading.self, SourceSpan.of(0, 2, 2, 5))
    }

    func testSetextHeading() {
        assertSpans(
            "foo\n===\n", Heading.self, SourceSpan.of(0, 0, 0, 3), SourceSpan.of(1, 0, 4, 3))
        assertSpans(
            "foo\nbar\n====\n",
            Heading.self,
            SourceSpan.of(0, 0, 0, 3),
            SourceSpan.of(1, 0, 4, 3),
            SourceSpan.of(2, 0, 8, 4))
        assertSpans(
            "  foo\n  ===\n",
            Heading.self,
            SourceSpan.of(0, 0, 0, 5),
            SourceSpan.of(1, 0, 6, 5))
        assertSpans(
            "> foo\n> ===\n",
            Heading.self,
            SourceSpan.of(0, 2, 2, 3),
            SourceSpan.of(1, 2, 8, 3))
    }

    func testIndentedCodeBlock() {
        assertSpans("    foo\n", IndentedCodeBlock.self, SourceSpan.of(0, 0, 0, 7))
        assertSpans("     foo\n", IndentedCodeBlock.self, SourceSpan.of(0, 0, 0, 8))
        assertSpans("\tfoo\n", IndentedCodeBlock.self, SourceSpan.of(0, 0, 0, 4))
        assertSpans(" \tfoo\n", IndentedCodeBlock.self, SourceSpan.of(0, 0, 0, 5))
        assertSpans("  \tfoo\n", IndentedCodeBlock.self, SourceSpan.of(0, 0, 0, 6))
        assertSpans("   \tfoo\n", IndentedCodeBlock.self, SourceSpan.of(0, 0, 0, 7))
        assertSpans("    \tfoo\n", IndentedCodeBlock.self, SourceSpan.of(0, 0, 0, 8))
        assertSpans("    \t foo\n", IndentedCodeBlock.self, SourceSpan.of(0, 0, 0, 9))
        assertSpans("\t foo\n", IndentedCodeBlock.self, SourceSpan.of(0, 0, 0, 5))
        assertSpans("\t  foo\n", IndentedCodeBlock.self, SourceSpan.of(0, 0, 0, 6))
        assertSpans(
            "    foo\n     bar\n",
            IndentedCodeBlock.self,
            SourceSpan.of(0, 0, 0, 7),
            SourceSpan.of(1, 0, 8, 8))
        assertSpans(
            "    foo\n\tbar\n",
            IndentedCodeBlock.self,
            SourceSpan.of(0, 0, 0, 7),
            SourceSpan.of(1, 0, 8, 4))
        assertSpans(
            "    foo\n    \n     \n",
            IndentedCodeBlock.self,
            SourceSpan.of(0, 0, 0, 7),
            SourceSpan.of(1, 0, 8, 4),
            SourceSpan.of(2, 0, 13, 5))
        assertSpans(">     foo\n", IndentedCodeBlock.self, SourceSpan.of(0, 2, 2, 7))
    }

    func testFencedCodeBlock() {
        assertSpans(
            "```\nfoo\n```\n",
            FencedCodeBlock.self,
            SourceSpan.of(0, 0, 0, 3),
            SourceSpan.of(1, 0, 4, 3),
            SourceSpan.of(2, 0, 8, 3))
        assertSpans(
            "```\n foo\n```\n",
            FencedCodeBlock.self,
            SourceSpan.of(0, 0, 0, 3),
            SourceSpan.of(1, 0, 4, 4),
            SourceSpan.of(2, 0, 9, 3))
        assertSpans(
            "```\nfoo\nbar\n```\n",
            FencedCodeBlock.self,
            SourceSpan.of(0, 0, 0, 3),
            SourceSpan.of(1, 0, 4, 3),
            SourceSpan.of(2, 0, 8, 3),
            SourceSpan.of(3, 0, 12, 3))
        assertSpans(
            "   ```\n   foo\n   ```\n",
            FencedCodeBlock.self,
            SourceSpan.of(0, 0, 0, 6),
            SourceSpan.of(1, 0, 7, 6),
            SourceSpan.of(2, 0, 14, 6))
        assertSpans(
            " ```\n foo\nfoo\n```\n",
            FencedCodeBlock.self,
            SourceSpan.of(0, 0, 0, 4),
            SourceSpan.of(1, 0, 5, 4),
            SourceSpan.of(2, 0, 10, 3),
            SourceSpan.of(3, 0, 14, 3))
        assertSpans(
            "```info\nfoo\n```\n",
            FencedCodeBlock.self,
            SourceSpan.of(0, 0, 0, 7),
            SourceSpan.of(1, 0, 8, 3),
            SourceSpan.of(2, 0, 12, 3))
        assertSpans(
            "* ```\n  foo\n  ```\n",
            FencedCodeBlock.self,
            SourceSpan.of(0, 2, 2, 3),
            SourceSpan.of(1, 2, 8, 3),
            SourceSpan.of(2, 2, 14, 3))
        assertSpans(
            "> ```\n> foo\n> ```\n",
            FencedCodeBlock.self,
            SourceSpan.of(0, 2, 2, 3),
            SourceSpan.of(1, 2, 8, 3),
            SourceSpan.of(2, 2, 14, 3))

        let document = Self.parser.parse("```\nfoo\n```\nbar\n")
        let paragraph = document.lastChild as! Paragraph
        XCTAssertEqual(paragraph.sourceSpans, [SourceSpan.of(3, 0, 12, 3)])
    }

    func testHtmlBlock() {
        assertSpans("<div>\n", HtmlBlock.self, SourceSpan.of(0, 0, 0, 5))
        assertSpans(
            " <div>\n foo\n </div>\n",
            HtmlBlock.self,
            SourceSpan.of(0, 0, 0, 6),
            SourceSpan.of(1, 0, 7, 4),
            SourceSpan.of(2, 0, 12, 7))
        assertSpans("* <div>\n", HtmlBlock.self, SourceSpan.of(0, 2, 2, 5))
    }

    func testBlockQuote() {
        assertSpans(">foo\n", BlockQuote.self, SourceSpan.of(0, 0, 0, 4))
        assertSpans("> foo\n", BlockQuote.self, SourceSpan.of(0, 0, 0, 5))
        assertSpans(">  foo\n", BlockQuote.self, SourceSpan.of(0, 0, 0, 6))
        assertSpans(" > foo\n", BlockQuote.self, SourceSpan.of(0, 0, 0, 6))
        assertSpans(
            "   > foo\n  > bar\n",
            BlockQuote.self,
            SourceSpan.of(0, 0, 0, 8),
            SourceSpan.of(1, 0, 9, 7))
        // Lazy continuations
        assertSpans(
            "> foo\nbar\n",
            BlockQuote.self,
            SourceSpan.of(0, 0, 0, 5),
            SourceSpan.of(1, 0, 6, 3))
        assertSpans(
            "> foo\nbar\n> baz\n",
            BlockQuote.self,
            SourceSpan.of(0, 0, 0, 5),
            SourceSpan.of(1, 0, 6, 3),
            SourceSpan.of(2, 0, 10, 5))
        assertSpans(
            "> > foo\nbar\n",
            BlockQuote.self,
            SourceSpan.of(0, 0, 0, 7),
            SourceSpan.of(1, 0, 8, 3))
    }

    func testListBlock() {
        assertSpans("* foo\n", ListBlock.self, SourceSpan.of(0, 0, 0, 5))
        assertSpans(
            "* foo\n  bar\n",
            ListBlock.self,
            SourceSpan.of(0, 0, 0, 5),
            SourceSpan.of(1, 0, 6, 5))
        assertSpans(
            "* foo\n* bar\n",
            ListBlock.self,
            SourceSpan.of(0, 0, 0, 5),
            SourceSpan.of(1, 0, 6, 5))
        assertSpans(
            "* foo\n  # bar\n",
            ListBlock.self,
            SourceSpan.of(0, 0, 0, 5),
            SourceSpan.of(1, 0, 6, 7))
        assertSpans(
            "* foo\n  * bar\n",
            ListBlock.self,
            SourceSpan.of(0, 0, 0, 5),
            SourceSpan.of(1, 0, 6, 7))
        assertSpans("* foo\n> bar\n", ListBlock.self, SourceSpan.of(0, 0, 0, 5))
        assertSpans("> * foo\n", ListBlock.self, SourceSpan.of(0, 2, 2, 5))

        // Lazy continuations
        assertSpans(
            "* foo\nbar\nbaz",
            ListBlock.self,
            SourceSpan.of(0, 0, 0, 5),
            SourceSpan.of(1, 0, 6, 3),
            SourceSpan.of(2, 0, 10, 3))
        assertSpans(
            "* foo\nbar\n* baz",
            ListBlock.self,
            SourceSpan.of(0, 0, 0, 5),
            SourceSpan.of(1, 0, 6, 3),
            SourceSpan.of(2, 0, 10, 5))
        assertSpans(
            "* foo\n  * bar\nbaz",
            ListBlock.self,
            SourceSpan.of(0, 0, 0, 5),
            SourceSpan.of(1, 0, 6, 7),
            SourceSpan.of(2, 0, 14, 3))

        let document = Self.parser.parse("* foo\n  * bar\n")
        let listBlock = document.firstChild!.firstChild!.lastChild as! ListBlock
        XCTAssertEqual(listBlock.sourceSpans, [SourceSpan.of(1, 2, 8, 5)])
    }

    func testListItem() {
        assertSpans("* foo\n", ListItem.self, SourceSpan.of(0, 0, 0, 5))
        assertSpans(" * foo\n", ListItem.self, SourceSpan.of(0, 0, 0, 6))
        assertSpans("  * foo\n", ListItem.self, SourceSpan.of(0, 0, 0, 7))
        assertSpans("   * foo\n", ListItem.self, SourceSpan.of(0, 0, 0, 8))
        assertSpans(
            "*\n  foo\n", ListItem.self, SourceSpan.of(0, 0, 0, 1), SourceSpan.of(1, 0, 2, 5))
        assertSpans(
            "*\n  foo\n  bar\n",
            ListItem.self,
            SourceSpan.of(0, 0, 0, 1),
            SourceSpan.of(1, 0, 2, 5),
            SourceSpan.of(2, 0, 8, 5))
        assertSpans("> * foo\n", ListItem.self, SourceSpan.of(0, 2, 2, 5))

        // Lazy continuations
        assertSpans(
            "* foo\nbar\n",
            ListItem.self,
            SourceSpan.of(0, 0, 0, 5),
            SourceSpan.of(1, 0, 6, 3))
        assertSpans(
            "* foo\nbar\nbaz\n",
            ListItem.self,
            SourceSpan.of(0, 0, 0, 5),
            SourceSpan.of(1, 0, 6, 3),
            SourceSpan.of(2, 0, 10, 3))
    }

    func testLinkReferenceDefinition() {
        // This is tricky due to how link reference definition parsing works. It is stripped from
        // the paragraph if it's successfully parsed, otherwise it stays part of the paragraph.
        let document = Self.parser.parse("[foo]: /url\ntext\n")

        let linkReferenceDefinition = document.firstChild as! LinkReferenceDefinition
        XCTAssertEqual(linkReferenceDefinition.sourceSpans, [SourceSpan.of(0, 0, 0, 11)])

        let paragraph = document.lastChild as! Paragraph
        XCTAssertEqual(paragraph.sourceSpans, [SourceSpan.of(1, 0, 12, 4)])
    }

    func testLinkReferenceDefinitionMultiple() {
        let doc = Self.parser.parse("[foo]: /foo\n[bar]: /bar\n")
        let def1 = doc.firstChild as! LinkReferenceDefinition
        let def2 = doc.lastChild as! LinkReferenceDefinition
        XCTAssertEqual(def1.sourceSpans, [SourceSpan.of(0, 0, 0, 11)])
        XCTAssertEqual(def2.sourceSpans, [SourceSpan.of(1, 0, 12, 11)])
    }

    func testLinkReferenceDefinitionWithTitle() {
        let doc = Self.parser.parse("[1]: #not-code \"Text\"\n[foo]: /foo\n")
        let def1 = doc.firstChild as! LinkReferenceDefinition
        let def2 = doc.lastChild as! LinkReferenceDefinition
        XCTAssertEqual(def1.sourceSpans, [SourceSpan.of(0, 0, 0, 21)])
        XCTAssertEqual(def2.sourceSpans, [SourceSpan.of(1, 0, 22, 11)])
    }

    func testLinkReferenceDefinitionWithTitleInvalid() {
        let doc = Self.parser.parse("[foo]: /url\n\"title\" ok\n")
        let def: LinkReferenceDefinition = Nodes.find(doc, LinkReferenceDefinition.self)
        let paragraph: Paragraph = Nodes.find(doc, Paragraph.self)
        XCTAssertEqual(def.sourceSpans, [SourceSpan.of(0, 0, 0, 11)])
        XCTAssertEqual(paragraph.sourceSpans, [SourceSpan.of(1, 0, 12, 10)])
    }

    func testLinkReferenceDefinitionHeading() {
        // This is probably the trickiest because we have a link reference definition at the
        // start of a paragraph that gets replaced because of a heading. Phew.
        let document = Self.parser.parse("[foo]: /url\nHeading\n===\n")

        let linkReferenceDefinition = document.firstChild as! LinkReferenceDefinition
        XCTAssertEqual(linkReferenceDefinition.sourceSpans, [SourceSpan.of(0, 0, 0, 11)])

        let heading = document.lastChild as! Heading
        XCTAssertEqual(
            heading.sourceSpans,
            [SourceSpan.of(1, 0, 12, 7), SourceSpan.of(2, 0, 20, 3)])
    }

    func testLazyContinuationLines() {
        do {
            // From https://spec.commonmark.org/0.31.2/#example-250
            // Wrong source span for the inner block quote for the second line.
            let doc = Self.parser.parse("> > > foo\nbar\n")

            let bq1 = doc.lastChild as! BlockQuote
            XCTAssertEqual(
                bq1.sourceSpans, [SourceSpan.of(0, 0, 0, 9), SourceSpan.of(1, 0, 10, 3)])
            let bq2 = bq1.lastChild as! BlockQuote
            XCTAssertEqual(
                bq2.sourceSpans, [SourceSpan.of(0, 2, 2, 7), SourceSpan.of(1, 0, 10, 3)])
            let bq3 = bq2.lastChild as! BlockQuote
            XCTAssertEqual(
                bq3.sourceSpans, [SourceSpan.of(0, 4, 4, 5), SourceSpan.of(1, 0, 10, 3)])
            let paragraph = bq3.lastChild as! Paragraph
            XCTAssertEqual(
                paragraph.sourceSpans, [SourceSpan.of(0, 6, 6, 3), SourceSpan.of(1, 0, 10, 3)])
        }

        do {
            // Adding one character to the last line remove blockQuote3 source for the second line
            let doc = Self.parser.parse("> > > foo\nbars\n")

            let bq1 = doc.lastChild as! BlockQuote
            XCTAssertEqual(
                bq1.sourceSpans, [SourceSpan.of(0, 0, 0, 9), SourceSpan.of(1, 0, 10, 4)])
            let bq2 = bq1.lastChild as! BlockQuote
            XCTAssertEqual(
                bq2.sourceSpans, [SourceSpan.of(0, 2, 2, 7), SourceSpan.of(1, 0, 10, 4)])
            let bq3 = bq2.lastChild as! BlockQuote
            XCTAssertEqual(
                bq3.sourceSpans, [SourceSpan.of(0, 4, 4, 5), SourceSpan.of(1, 0, 10, 4)])
            let paragraph = bq3.lastChild as! Paragraph
            XCTAssertEqual(
                paragraph.sourceSpans, [SourceSpan.of(0, 6, 6, 3), SourceSpan.of(1, 0, 10, 4)])
        }

        do {
            // From https://spec.commonmark.org/0.31.2/#example-292
            let doc = Self.parser.parse("> 1. > Blockquote\ncontinued here.")

            let bq1 = doc.lastChild as! BlockQuote
            XCTAssertEqual(
                bq1.sourceSpans, [SourceSpan.of(0, 0, 0, 17), SourceSpan.of(1, 0, 18, 15)])
            let orderedList = bq1.lastChild as! OrderedList
            XCTAssertEqual(
                orderedList.sourceSpans, [SourceSpan.of(0, 2, 2, 15), SourceSpan.of(1, 0, 18, 15)])
            let listItem = orderedList.lastChild as! ListItem
            XCTAssertEqual(
                listItem.sourceSpans, [SourceSpan.of(0, 2, 2, 15), SourceSpan.of(1, 0, 18, 15)])
            let bq2 = listItem.lastChild as! BlockQuote
            XCTAssertEqual(
                bq2.sourceSpans, [SourceSpan.of(0, 5, 5, 12), SourceSpan.of(1, 0, 18, 15)])
            let paragraph = bq2.lastChild as! Paragraph
            XCTAssertEqual(
                paragraph.sourceSpans, [SourceSpan.of(0, 7, 7, 10), SourceSpan.of(1, 0, 18, 15)])
        }

        do {
            // Lazy continuation line for nested blockquote
            let doc = Self.parser.parse("> > foo\n> bar\n")

            let bq1 = doc.lastChild as! BlockQuote
            XCTAssertEqual(
                bq1.sourceSpans, [SourceSpan.of(0, 0, 0, 7), SourceSpan.of(1, 0, 8, 5)])
            let bq2 = bq1.lastChild as! BlockQuote
            XCTAssertEqual(
                bq2.sourceSpans, [SourceSpan.of(0, 2, 2, 5), SourceSpan.of(1, 2, 10, 3)])
            let paragraph = bq2.lastChild as! Paragraph
            XCTAssertEqual(
                paragraph.sourceSpans, [SourceSpan.of(0, 4, 4, 3), SourceSpan.of(1, 2, 10, 3)])
        }
    }

    func testVisualCheck() {
        assertVisualize(
            "> * foo\n>   bar\n> * baz\n",
            "(> {[* <foo>]})\n(> {[  <bar>]})\n(> {⸢* ⸤baz⸥⸣})\n")
        assertVisualize(
            "> * ```\n>   foo\n>   ```\n",
            "(> {[* <```>]})\n(> {[  <foo>]})\n(> {[  <```>]})\n")
    }

    func testInlineText() {
        assertInlineSpans("foo", Text.self, SourceSpan.of(0, 0, 0, 3))
        assertInlineSpans("> foo", Text.self, SourceSpan.of(0, 2, 2, 3))
        assertInlineSpans("* foo", Text.self, SourceSpan.of(0, 2, 2, 3))

        // SourceSpans should be merged: ` is a separate Text node while inline parsing and gets
        // merged at the end
        assertInlineSpans("foo`bar", Text.self, SourceSpan.of(0, 0, 0, 7))
        assertInlineSpans("foo[bar", Text.self, SourceSpan.of(0, 0, 0, 7))
        assertInlineSpans("> foo`bar", Text.self, SourceSpan.of(0, 2, 2, 7))

        assertInlineSpans("[foo](/url)", Text.self, SourceSpan.of(0, 1, 1, 3))
        assertInlineSpans("*foo*", Text.self, SourceSpan.of(0, 1, 1, 3))
    }

    func testInlineHeading() {
        assertInlineSpans("# foo", Text.self, SourceSpan.of(0, 2, 2, 3))
        assertInlineSpans(" # foo", Text.self, SourceSpan.of(0, 3, 3, 3))
        assertInlineSpans("> # foo", Text.self, SourceSpan.of(0, 4, 4, 3))
    }

    func testInlineAutolink() {
        assertInlineSpans("see <https://example.org>", Link.self, SourceSpan.of(0, 4, 4, 21))
    }

    func testInlineBackslash() {
        assertInlineSpans("\\!", Text.self, SourceSpan.of(0, 0, 0, 2))
    }

    func testInlineBackticks() {
        assertInlineSpans("see `code`", Code.self, SourceSpan.of(0, 4, 4, 6))
        assertInlineSpans(
            "`multi\nline`", Code.self, SourceSpan.of(0, 0, 0, 6), SourceSpan.of(1, 0, 7, 5))
        assertInlineSpans("text ```", Text.self, SourceSpan.of(0, 0, 0, 8))
    }

    func testInlineEntity() {
        assertInlineSpans("&amp;", Text.self, SourceSpan.of(0, 0, 0, 5))
    }

    func testInlineHtml() {
        assertInlineSpans("hi <strong>there</strong>", HtmlInline.self, SourceSpan.of(0, 3, 3, 8))
    }

    func testLinks() {
        assertInlineSpans("\n[text](/url)", Link.self, SourceSpan.of(1, 0, 1, 12))
        assertInlineSpans("\n[text](/url)", Text.self, SourceSpan.of(1, 1, 2, 4))

        assertInlineSpans("\n[text]\n\n[text]: /url", Link.self, SourceSpan.of(1, 0, 1, 6))
        assertInlineSpans("\n[text]\n\n[text]: /url", Text.self, SourceSpan.of(1, 1, 2, 4))
        assertInlineSpans("\n[text][]\n\n[text]: /url", Link.self, SourceSpan.of(1, 0, 1, 8))
        assertInlineSpans("\n[text][]\n\n[text]: /url", Text.self, SourceSpan.of(1, 1, 2, 4))
        assertInlineSpans("\n[text][ref]\n\n[ref]: /url", Link.self, SourceSpan.of(1, 0, 1, 11))
        assertInlineSpans("\n[text][ref]\n\n[ref]: /url", Text.self, SourceSpan.of(1, 1, 2, 4))
        assertInlineSpans("\n[notalink]", Text.self, SourceSpan.of(1, 0, 1, 10))
    }

    func testInlineEmphasis() {
        assertInlineSpans("\n*hey*", Emphasis.self, SourceSpan.of(1, 0, 1, 5))
        assertInlineSpans("\n*hey*", Text.self, SourceSpan.of(1, 1, 2, 3))
        assertInlineSpans("\n**hey**", StrongEmphasis.self, SourceSpan.of(1, 0, 1, 7))
        assertInlineSpans("\n**hey**", Text.self, SourceSpan.of(1, 2, 3, 3))

        // This is an interesting one. It renders like this:
        // <p>*<em>hey</em></p>
        // The delimiter processor only uses one of the asterisks.
        // So the first Text node should be the `*` at the beginning with the correct span.
        assertInlineSpans("\n**hey*", Text.self, SourceSpan.of(1, 0, 1, 1))
        assertInlineSpans("\n**hey*", Emphasis.self, SourceSpan.of(1, 1, 2, 5))

        assertInlineSpans("\n***hey**", Text.self, SourceSpan.of(1, 0, 1, 1))
        assertInlineSpans("\n***hey**", StrongEmphasis.self, SourceSpan.of(1, 1, 2, 7))

        let document = Self.inlinesParser.parse("*hey**")
        let lastText = document.firstChild!.lastChild!
        XCTAssertEqual(lastText.sourceSpans, [SourceSpan.of(0, 5, 5, 1)])
    }

    func testTabExpansion() {
        assertInlineSpans(">\tfoo", BlockQuote.self, SourceSpan.of(0, 0, 0, 5))
        assertInlineSpans(">\tfoo", Text.self, SourceSpan.of(0, 2, 2, 3))

        assertInlineSpans("a\tb", Text.self, SourceSpan.of(0, 0, 0, 3))
    }

    func testDifferentLineTerminators() {
        let input = "foo\nbar\rbaz\r\nqux\r\n\r\n> *hi*"
        assertSpans(
            input,
            Paragraph.self,
            SourceSpan.of(0, 0, 0, 3),
            SourceSpan.of(1, 0, 4, 3),
            SourceSpan.of(2, 0, 8, 3),
            SourceSpan.of(3, 0, 13, 3))
        assertSpans(input, BlockQuote.self, SourceSpan.of(5, 0, 20, 6))

        assertInlineSpans(input, Emphasis.self, SourceSpan.of(5, 2, 22, 4))
    }

    private func assertVisualize(_ source: String, _ expected: String) {
        let doc = Self.parser.parse(source)
        XCTAssertEqual(SourceSpanRenderer.renderWithLineColumn(doc, source), expected)
        XCTAssertEqual(SourceSpanRenderer.renderWithInputIndex(doc, source), expected)
    }

    private func assertSpans<T: Node>(
        _ input: String, _ nodeClass: T.Type, _ expectedSourceSpans: SourceSpan...,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        assertSpans(Self.parser.parse(input), nodeClass, expectedSourceSpans, file: file, line: line)
    }

    private func assertInlineSpans<T: Node>(
        _ input: String, _ nodeClass: T.Type, _ expectedSourceSpans: SourceSpan...,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        assertSpans(
            Self.inlinesParser.parse(input), nodeClass, expectedSourceSpans, file: file, line: line)
    }

    private func assertSpans<T: Node>(
        _ rootNode: Node, _ nodeClass: T.Type, _ expectedSourceSpans: [SourceSpan],
        file: StaticString = #filePath, line: UInt = #line
    ) {
        let node = findNode(rootNode, nodeClass, file: file, line: line)
        XCTAssertEqual(node.sourceSpans, expectedSourceSpans, file: file, line: line)
    }

    private func findNode<T: Node>(_ rootNode: Node, _ nodeClass: T.Type, file: StaticString = #filePath, line: UInt = #line) -> T {
        var nodes: [Node] = [rootNode]
        while !nodes.isEmpty {
            let node = nodes.removeFirst()
            if let match = node as? T {
                return match
            }
            if let firstChild = node.firstChild {
                nodes.insert(firstChild, at: 0)
            }
            if let next = node.next {
                nodes.append(next)
            }
        }
        XCTFail("Expected to find \(nodeClass) node", file: file, line: line)
        fatalError("Expected to find \(nodeClass) node")
    }
}
