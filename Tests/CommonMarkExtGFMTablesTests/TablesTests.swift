import XCTest
import CommonMark
import CommonMarkExtGFMTables
import CommonMarkTestUtil

/// 移植自 commonmark-ext-gfm-tables/.../TablesTest.java
///
/// 偏差说明:testErrorsWhenMaxCellsLimitExceeded 在 Java 中断言抛 IllegalArgumentException;
/// Swift 版改为静默截断(达到上限后不再新建单元格),见
/// testMaxCellsExceededTruncatesSilently。
final class TablesTests: XCTestCase, RenderingTestCase {

    private static let extensions: [any Extension] = [TablesExtension()]
    private static let parser = Parser { $0.extensions = extensions }
    private static let renderer = HtmlRenderer { $0.extensions = extensions }

    func testMustHaveHeaderAndSeparator() {
        assertRendering("Abc|Def", "<p>Abc|Def</p>\n")
        assertRendering("Abc | Def", "<p>Abc | Def</p>\n")
    }

    func testSeparatorMustBeOneOrMore() {
        let expected = """
            <table>
            <thead>
            <tr>
            <th>Abc</th>
            <th>Def</th>
            </tr>
            </thead>
            </table>

            """
        assertRendering("Abc|Def\n-|-\n", expected)
        assertRendering("Abc|Def\n--|--\n", expected)
    }

    func testSeparatorMustNotContainInvalidChars() {
        assertRendering("Abc|Def\n|-a-|---\n", "<p>Abc|Def\n|-a-|---</p>\n")
        assertRendering("Abc|Def\n|:--a|---\n", "<p>Abc|Def\n|:--a|---</p>\n")
        assertRendering("Abc|Def\n|:--a--:|---\n", "<p>Abc|Def\n|:--a--:|---</p>\n")
    }

    func testSeparatorCanHaveLeadingSpaceThenPipe() {
        assertRendering(
            "Abc|Def\n |---|---\n",
            """
            <table>
            <thead>
            <tr>
            <th>Abc</th>
            <th>Def</th>
            </tr>
            </thead>
            </table>

            """)
    }

    func testSeparatorCanNotHaveAdjacentPipes() {
        assertRendering("Abc|Def\n---||---\n", "<p>Abc|Def\n---||---</p>\n")
    }

    func testSeparatorNeedsPipes() {
        assertRendering("Abc|Def\n|--- ---\n", "<p>Abc|Def\n|--- ---</p>\n")
    }

    func testOneHeadNoBody() {
        assertRendering(
            "Abc|Def\n---|---\n",
            """
            <table>
            <thead>
            <tr>
            <th>Abc</th>
            <th>Def</th>
            </tr>
            </thead>
            </table>

            """)
    }

    func testOneColumnOneHeadNoBody() {
        let expected = """
            <table>
            <thead>
            <tr>
            <th>Abc</th>
            </tr>
            </thead>
            </table>

            """
        assertRendering("|Abc\n|---\n", expected)
        assertRendering("|Abc|\n|---|\n", expected)
        assertRendering("Abc|\n---|\n", expected)

        // Pipe required on separator
        assertRendering("|Abc\n---\n", "<h2>|Abc</h2>\n")
        // Pipe required on head
        assertRendering("Abc\n|---\n", "<p>Abc\n|---</p>\n")
    }

    func testOneColumnOneHeadOneBody() {
        let expected = """
            <table>
            <thead>
            <tr>
            <th>Abc</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td>1</td>
            </tr>
            </tbody>
            </table>

            """
        assertRendering("|Abc\n|---\n|1\n", expected)
        assertRendering("|Abc|\n|---|\n|1|\n", expected)
        assertRendering("Abc|\n---|\n1|\n", expected)

        // Pipe required on separator
        assertRendering("|Abc\n---\n|1\n", "<h2>|Abc</h2>\n<p>|1</p>\n")
    }

    func testOneHeadOneBody() {
        assertRendering(
            "Abc|Def\n---|---\n1|2\n",
            """
            <table>
            <thead>
            <tr>
            <th>Abc</th>
            <th>Def</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td>1</td>
            <td>2</td>
            </tr>
            </tbody>
            </table>

            """)
    }

    func testSpaceBeforeSeparator() {
        assertRendering(
            "|Abc|Def|\n|---|---|\n|1|2|\n",
            """
            <table>
            <thead>
            <tr>
            <th>Abc</th>
            <th>Def</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td>1</td>
            <td>2</td>
            </tr>
            </tbody>
            </table>

            """)
    }

    func testSeparatorMustNotHaveLessPartsThanHead() {
        assertRendering(
            "Abc|Def|Ghi\n---|---\n1|2|3\n",
            "<p>Abc|Def|Ghi\n---|---\n1|2|3</p>\n")
    }

    func testPadding() {
        assertRendering(
            " Abc  | Def \n --- | --- \n 1 | 2 \n",
            """
            <table>
            <thead>
            <tr>
            <th>Abc</th>
            <th>Def</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td>1</td>
            <td>2</td>
            </tr>
            </tbody>
            </table>

            """)
    }

    func testPaddingWithCodeBlockIndentation() {
        assertRendering(
            "Abc|Def\n---|---\n    1|2\n",
            """
            <table>
            <thead>
            <tr>
            <th>Abc</th>
            <th>Def</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td>1</td>
            <td>2</td>
            </tr>
            </tbody>
            </table>

            """)
    }

    func testPipesOnOutside() {
        assertRendering(
            "|Abc|Def|\n|---|---|\n|1|2|\n",
            """
            <table>
            <thead>
            <tr>
            <th>Abc</th>
            <th>Def</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td>1</td>
            <td>2</td>
            </tr>
            </tbody>
            </table>

            """)
    }

    func testPipesOnOutsideWhitespaceAfterHeader() {
        assertRendering(
            "|Abc|Def| \n|---|---|\n|1|2|\n",
            """
            <table>
            <thead>
            <tr>
            <th>Abc</th>
            <th>Def</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td>1</td>
            <td>2</td>
            </tr>
            </tbody>
            </table>

            """)
    }

    func testPipesOnOutsideZeroLengthHeaders() {
        // This is literally what someone has done IRL - it helped to expose
        // an issue with parsing the last header cell correctly
        assertRendering(
            "||center header||\n-|-------------|-\n1|      2      |3\n",
            """
            <table>
            <thead>
            <tr>
            <th></th>
            <th>center header</th>
            <th></th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td>1</td>
            <td>2</td>
            <td>3</td>
            </tr>
            </tbody>
            </table>

            """)
    }

    func testInlineElements() {
        assertRendering(
            "*Abc*|Def\n---|---\n1|2\n",
            """
            <table>
            <thead>
            <tr>
            <th><em>Abc</em></th>
            <th>Def</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td>1</td>
            <td>2</td>
            </tr>
            </tbody>
            </table>

            """)
    }

    func testEscapedPipe() {
        assertRendering(
            "Abc|Def\n---|---\n1\\|2|20\n",
            """
            <table>
            <thead>
            <tr>
            <th>Abc</th>
            <th>Def</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td>1|2</td>
            <td>20</td>
            </tr>
            </tbody>
            </table>

            """)
    }

    func testEscapedBackslash() {
        // This is a bit weird in the GFM spec IMO. `1\\|2` looks like an escaped backslash,
        // followed by a pipe (so two cells). Instead, the `\|` is parsed as an escaped pipe
        // first, so just a single cell. The inline parser then gets `1\|2` which renders as
        // `1|2`.
        assertRendering(
            "Abc|Def\n---|---\n1\\\\|2\n",
            """
            <table>
            <thead>
            <tr>
            <th>Abc</th>
            <th>Def</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td>1|2</td>
            <td></td>
            </tr>
            </tbody>
            </table>

            """)
    }

    func testEscapedOther() {
        // This is a tricky one. For \`, we don't want to remove the backslash when we parse the
        // table, otherwise inline parsing is wrong. So we have to be careful where we do/don't
        // consume the backslash.
        assertRendering(
            "Abc|Def\n---|---\n1|\\`not code`\n",
            """
            <table>
            <thead>
            <tr>
            <th>Abc</th>
            <th>Def</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td>1</td>
            <td>`not code`</td>
            </tr>
            </tbody>
            </table>

            """)
    }

    func testBackslashAtEnd() {
        assertRendering(
            "Abc|Def\n---|---\n1|2\\\n",
            """
            <table>
            <thead>
            <tr>
            <th>Abc</th>
            <th>Def</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td>1</td>
            <td>2\\</td>
            </tr>
            </tbody>
            </table>

            """)
    }

    func testAlignLeft() {
        let expected = """
            <table>
            <thead>
            <tr>
            <th align="left">Abc</th>
            <th>Def</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td align="left">1</td>
            <td>2</td>
            </tr>
            </tbody>
            </table>

            """
        assertRendering("Abc|Def\n:-|-\n1|2\n", expected)
        assertRendering("Abc|Def\n:--|--\n1|2\n", expected)
        assertRendering("Abc|Def\n:---|---\n1|2\n", expected)
    }

    func testAlignRight() {
        let expected = """
            <table>
            <thead>
            <tr>
            <th align="right">Abc</th>
            <th>Def</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td align="right">1</td>
            <td>2</td>
            </tr>
            </tbody>
            </table>

            """
        assertRendering("Abc|Def\n-:|-\n1|2\n", expected)
        assertRendering("Abc|Def\n--:|--\n1|2\n", expected)
        assertRendering("Abc|Def\n---:|---\n1|2\n", expected)
    }

    func testAlignCenter() {
        let expected = """
            <table>
            <thead>
            <tr>
            <th align="center">Abc</th>
            <th>Def</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td align="center">1</td>
            <td>2</td>
            </tr>
            </tbody>
            </table>

            """
        assertRendering("Abc|Def\n:-:|-\n1|2\n", expected)
        assertRendering("Abc|Def\n:--:|--\n1|2\n", expected)
        assertRendering("Abc|Def\n:---:|---\n1|2\n", expected)
    }

    func testAlignCenterSecond() {
        assertRendering(
            "Abc|Def\n---|:---:\n1|2\n",
            """
            <table>
            <thead>
            <tr>
            <th>Abc</th>
            <th align="center">Def</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td>1</td>
            <td align="center">2</td>
            </tr>
            </tbody>
            </table>

            """)
    }

    func testAlignLeftWithSpaces() {
        assertRendering(
            "Abc|Def\n :--- |---\n1|2\n",
            """
            <table>
            <thead>
            <tr>
            <th align="left">Abc</th>
            <th>Def</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td align="left">1</td>
            <td>2</td>
            </tr>
            </tbody>
            </table>

            """)
    }

    func testAlignmentMarkerMustBeNextToDashes() {
        assertRendering("Abc|Def\n: ---|---\n", "<p>Abc|Def\n: ---|---</p>\n")
        assertRendering("Abc|Def\n--- :|---\n", "<p>Abc|Def\n--- :|---</p>\n")
        assertRendering("Abc|Def\n---|: ---\n", "<p>Abc|Def\n---|: ---</p>\n")
        assertRendering("Abc|Def\n---|--- :\n", "<p>Abc|Def\n---|--- :</p>\n")
    }

    func testBodyCanNotHaveMoreColumnsThanHead() {
        assertRendering(
            "Abc|Def\n---|---\n1|2|3\n",
            """
            <table>
            <thead>
            <tr>
            <th>Abc</th>
            <th>Def</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td>1</td>
            <td>2</td>
            </tr>
            </tbody>
            </table>

            """)
    }

    func testBodyWithFewerColumnsThanHeadResultsInEmptyCells() {
        assertRendering(
            "Abc|Def|Ghi\n---|---|---\n1|2\n",
            """
            <table>
            <thead>
            <tr>
            <th>Abc</th>
            <th>Def</th>
            <th>Ghi</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td>1</td>
            <td>2</td>
            <td></td>
            </tr>
            </tbody>
            </table>

            """)
    }

    func testInsideBlockQuote() {
        assertRendering(
            "> Abc|Def\n> ---|---\n> 1|2\n",
            """
            <blockquote>
            <table>
            <thead>
            <tr>
            <th>Abc</th>
            <th>Def</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td>1</td>
            <td>2</td>
            </tr>
            </tbody>
            </table>
            </blockquote>

            """)
    }

    func testTableWithLazyContinuationLine() {
        assertRendering(
            "Abc|Def\n---|---\n1|2\nlazy\n",
            """
            <table>
            <thead>
            <tr>
            <th>Abc</th>
            <th>Def</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td>1</td>
            <td>2</td>
            </tr>
            <tr>
            <td>lazy</td>
            <td></td>
            </tr>
            </tbody>
            </table>

            """)
    }

    func testIssue142() {
        assertRendering(
            "||Alveolar|Bilabial\n|:--|:-:|:-:\n|**Plosive**|t, d|b\n|**Tap**|ɾ|",
            """
            <table>
            <thead>
            <tr>
            <th align="left"></th>
            <th align="center">Alveolar</th>
            <th align="center">Bilabial</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td align="left"><strong>Plosive</strong></td>
            <td align="center">t, d</td>
            <td align="center">b</td>
            </tr>
            <tr>
            <td align="left"><strong>Tap</strong></td>
            <td align="center">ɾ</td>
            <td align="center"></td>
            </tr>
            </tbody>
            </table>

            """)
    }

    func testDanglingPipe() {
        let expected = """
            <table>
            <thead>
            <tr>
            <th>Abc</th>
            <th>Def</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td>1</td>
            <td>2</td>
            </tr>
            </tbody>
            </table>
            <p>|</p>

            """
        assertRendering("Abc|Def\n---|---\n1|2\n|\n", expected)
        assertRendering("Abc|Def\n---|---\n1|2\n  | \n", expected)
    }

    func testInterruptsParagraph() {
        assertRendering(
            "text\n|a  |\n|---|\n|b  |\n",
            """
            <p>text</p>
            <table>
            <thead>
            <tr>
            <th>a</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td>b</td>
            </tr>
            </tbody>
            </table>

            """)
    }

    func testMaxCellsExceededTruncatesSilently() {
        // 达到上限后不再新建单元格(多余单元格被丢弃),不崩溃,保留已解析部分。
        // maxCells = 3:表头 Abc/Def 占 2 个,第一行体单元格只剩 1 个名额("2" 被丢弃),
        // 第二行体单元格全部丢弃(空行)。
        let ext = TablesExtension(maxCells: 3)
        let parser = Parser { $0.extensions = [ext] }
        let renderer = HtmlRenderer { $0.extensions = [ext] }
        XCTAssertEqual(
            renderer.render(parser.parse("Abc|Def\n---|---\n1|2\n3|4\n")),
            """
            <table>
            <thead>
            <tr>
            <th>Abc</th>
            <th>Def</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td>1</td>
            </tr>
            <tr></tr>
            </tbody>
            </table>

            """)
    }

    func testMaxCellsNotExceededRendersFullTable() {
        // 恰好达到上限(4 个单元格)时不截断
        let ext = TablesExtension(maxCells: 4)
        let parser = Parser { $0.extensions = [ext] }
        let renderer = HtmlRenderer { $0.extensions = [ext] }
        XCTAssertEqual(
            renderer.render(parser.parse("Abc|Def\n---|---\n1|2\n")),
            """
            <table>
            <thead>
            <tr>
            <th>Abc</th>
            <th>Def</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td>1</td>
            <td>2</td>
            </tr>
            </tbody>
            </table>

            """)
    }

    private final class TableAttributeProvider: AttributeProvider {
        func setAttributes(_ node: Node, _ tagName: String, _ attributes: OrderedMap) {
            if node is TableBlock {
                attributes["test"] = "block"
            } else if node is TableHead {
                attributes["test"] = "head"
            } else if node is TableBody {
                attributes["test"] = "body"
            } else if node is TableRow {
                attributes["test"] = "row"
            } else if node is TableCell {
                attributes["test"] = "cell"
            }
        }
    }

    private struct TableAttributeProviderFactory: AttributeProviderFactory {
        func create(_ context: AttributeProviderContext) -> AttributeProvider {
            TableAttributeProvider()
        }
    }

    func testAttributeProviderIsApplied() {
        let renderer = HtmlRenderer {
            $0.attributeProviderFactories = [TableAttributeProviderFactory()]
            $0.extensions = Self.extensions
        }
        let rendered = renderer.render(Self.parser.parse("Abc|Def\n---|---\n1|2"))
        XCTAssertEqual(
            rendered,
            """
            <table test="block">
            <thead test="head">
            <tr test="row">
            <th test="cell">Abc</th>
            <th test="cell">Def</th>
            </tr>
            </thead>
            <tbody test="body">
            <tr test="row">
            <td test="cell">1</td>
            <td test="cell">2</td>
            </tr>
            </tbody>
            </table>

            """)
    }

    private final class WidthAttributeProvider: AttributeProvider {
        func setAttributes(_ node: Node, _ tagName: String, _ attributes: OrderedMap) {
            if let cell = node as? TableCell, tagName == "th" {
                attributes["width"] = "\(cell.width)em"
            }
        }
    }

    private struct WidthAttributeProviderFactory: AttributeProviderFactory {
        func create(_ context: AttributeProviderContext) -> AttributeProvider {
            WidthAttributeProvider()
        }
    }

    func testColumnWidthIsRecorded() {
        let renderer = HtmlRenderer {
            $0.attributeProviderFactories = [WidthAttributeProviderFactory()]
            $0.extensions = Self.extensions
        }
        let rendered = renderer.render(Self.parser.parse("Abc|Def\n-----|---\n1|2"))
        XCTAssertEqual(
            rendered,
            """
            <table>
            <thead>
            <tr>
            <th width="5em">Abc</th>
            <th width="3em">Def</th>
            </tr>
            </thead>
            <tbody>
            <tr>
            <td>1</td>
            <td>2</td>
            </tr>
            </tbody>
            </table>

            """)
    }

    func testSourceSpans() {
        let parser = Parser {
            $0.extensions = Self.extensions
            $0.includeSourceSpans = .blocksAndInlines
        }
        let document = parser.parse("Abc|Def\n---|---\n|1|2\n 3|four|\n|||\n")

        let block = document.firstChild as! TableBlock
        XCTAssertEqual(
            block.sourceSpans,
            [
                SourceSpan(lineIndex: 0, columnIndex: 0, inputIndex: 0, length: 7),
                SourceSpan(lineIndex: 1, columnIndex: 0, inputIndex: 8, length: 7),
                SourceSpan(lineIndex: 2, columnIndex: 0, inputIndex: 16, length: 4),
                SourceSpan(lineIndex: 3, columnIndex: 0, inputIndex: 21, length: 8),
                SourceSpan(lineIndex: 4, columnIndex: 0, inputIndex: 30, length: 3),
            ])

        let head = block.firstChild as! TableHead
        XCTAssertEqual(head.sourceSpans, [SourceSpan(lineIndex: 0, columnIndex: 0, inputIndex: 0, length: 7)])

        let headRow = head.firstChild as! TableRow
        XCTAssertEqual(headRow.sourceSpans, [SourceSpan(lineIndex: 0, columnIndex: 0, inputIndex: 0, length: 7)])
        let headRowCell1 = headRow.firstChild as! TableCell
        let headRowCell2 = headRow.lastChild as! TableCell
        XCTAssertEqual(headRowCell1.sourceSpans, [SourceSpan(lineIndex: 0, columnIndex: 0, inputIndex: 0, length: 3)])
        XCTAssertEqual(headRowCell1.firstChild!.sourceSpans, [SourceSpan(lineIndex: 0, columnIndex: 0, inputIndex: 0, length: 3)])
        XCTAssertEqual(headRowCell2.sourceSpans, [SourceSpan(lineIndex: 0, columnIndex: 4, inputIndex: 4, length: 3)])
        XCTAssertEqual(headRowCell2.firstChild!.sourceSpans, [SourceSpan(lineIndex: 0, columnIndex: 4, inputIndex: 4, length: 3)])

        let body = block.lastChild as! TableBody
        XCTAssertEqual(
            body.sourceSpans,
            [
                SourceSpan(lineIndex: 2, columnIndex: 0, inputIndex: 16, length: 4),
                SourceSpan(lineIndex: 3, columnIndex: 0, inputIndex: 21, length: 8),
                SourceSpan(lineIndex: 4, columnIndex: 0, inputIndex: 30, length: 3),
            ])

        let bodyRow1 = body.firstChild as! TableRow
        XCTAssertEqual(bodyRow1.sourceSpans, [SourceSpan(lineIndex: 2, columnIndex: 0, inputIndex: 16, length: 4)])
        let bodyRow1Cell1 = bodyRow1.firstChild as! TableCell
        let bodyRow1Cell2 = bodyRow1.lastChild as! TableCell
        XCTAssertEqual(bodyRow1Cell1.sourceSpans, [SourceSpan(lineIndex: 2, columnIndex: 1, inputIndex: 17, length: 1)])
        XCTAssertEqual(bodyRow1Cell1.firstChild!.sourceSpans, [SourceSpan(lineIndex: 2, columnIndex: 1, inputIndex: 17, length: 1)])
        XCTAssertEqual(bodyRow1Cell2.sourceSpans, [SourceSpan(lineIndex: 2, columnIndex: 3, inputIndex: 19, length: 1)])
        XCTAssertEqual(bodyRow1Cell2.firstChild!.sourceSpans, [SourceSpan(lineIndex: 2, columnIndex: 3, inputIndex: 19, length: 1)])

        let bodyRow2 = body.firstChild!.next as! TableRow
        XCTAssertEqual(bodyRow2.sourceSpans, [SourceSpan(lineIndex: 3, columnIndex: 0, inputIndex: 21, length: 8)])
        let bodyRow2Cell1 = bodyRow2.firstChild as! TableCell
        let bodyRow2Cell2 = bodyRow2.lastChild as! TableCell
        XCTAssertEqual(bodyRow2Cell1.sourceSpans, [SourceSpan(lineIndex: 3, columnIndex: 1, inputIndex: 22, length: 1)])
        XCTAssertEqual(bodyRow2Cell1.firstChild!.sourceSpans, [SourceSpan(lineIndex: 3, columnIndex: 1, inputIndex: 22, length: 1)])
        XCTAssertEqual(bodyRow2Cell2.sourceSpans, [SourceSpan(lineIndex: 3, columnIndex: 3, inputIndex: 24, length: 4)])
        XCTAssertEqual(bodyRow2Cell2.firstChild!.sourceSpans, [SourceSpan(lineIndex: 3, columnIndex: 3, inputIndex: 24, length: 4)])

        let bodyRow3 = body.lastChild as! TableRow
        XCTAssertEqual(bodyRow3.sourceSpans, [SourceSpan(lineIndex: 4, columnIndex: 0, inputIndex: 30, length: 3)])
        let bodyRow3Cell1 = bodyRow3.firstChild as! TableCell
        let bodyRow3Cell2 = bodyRow3.lastChild as! TableCell
        XCTAssertEqual(bodyRow3Cell1.sourceSpans, [])
        XCTAssertEqual(bodyRow3Cell2.sourceSpans, [])
    }

    func testSourceSpansWhenInterrupting() {
        let parser = Parser {
            $0.extensions = Self.extensions
            $0.includeSourceSpans = .blocksAndInlines
        }
        let document = parser.parse("a\nbc\n|de|\n|---|\n|fg|\n")

        let paragraph = document.firstChild as! Paragraph
        let text = paragraph.firstChild as! Text
        XCTAssertEqual(text.literal, "a")
        XCTAssertTrue(text.next is SoftLineBreak)
        let text2 = text.next!.next as! Text
        XCTAssertEqual(text2.literal, "bc")

        XCTAssertEqual(
            paragraph.sourceSpans,
            [SourceSpan(lineIndex: 0, columnIndex: 0, inputIndex: 0, length: 1), SourceSpan(lineIndex: 1, columnIndex: 0, inputIndex: 2, length: 2)])

        let table = document.lastChild as! TableBlock
        XCTAssertEqual(
            table.sourceSpans,
            [
                SourceSpan(lineIndex: 2, columnIndex: 0, inputIndex: 5, length: 4),
                SourceSpan(lineIndex: 3, columnIndex: 0, inputIndex: 10, length: 5),
                SourceSpan(lineIndex: 4, columnIndex: 0, inputIndex: 16, length: 4),
            ])
    }

    func render(_ source: String) -> String {
        Self.renderer.render(Self.parser.parse(source))
    }
}
