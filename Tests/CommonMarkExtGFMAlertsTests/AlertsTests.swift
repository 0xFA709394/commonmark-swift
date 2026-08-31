import XCTest
import CommonMark
import CommonMarkExtGFMAlerts
import CommonMarkTestUtil

/// 移植自 commonmark-ext-gfm-alerts/.../AlertsTest.java
///
/// 偏差说明:6 个验证配置异常的用例(customTypeMustBeUppercase 等)在 Java 中断言
/// IllegalArgumentException;Swift 版为 preconditionFailure(不可捕获),不移植。
final class AlertsTests: XCTestCase, RenderingTestCase {

    private static let extensions: [any Extension] = [AlertsExtension()]
    private static let parser = Parser {
        $0.extensions = extensions
        $0.includeSourceSpans = .blocksAndInlines
    }
    private static let htmlRenderer = HtmlRenderer { $0.extensions = extensions }

    private static let extensionsCustomTitles: [any Extension] = [
        AlertsExtension(allowsCustomTitles: true)
    ]
    private static let parserCustomTitles = Parser {
        $0.extensions = extensionsCustomTitles
        $0.includeSourceSpans = .blocksAndInlines
    }
    private static let htmlRendererCustomTitles =
        HtmlRenderer { $0.extensions = extensionsCustomTitles }

    func render(_ source: String) -> String {
        Self.htmlRenderer.render(Self.parser.parse(source))
    }

    private func assertRenderingCustomTitles(_ source: String, _ expectedResult: String) {
        XCTAssertEqual(Self.htmlRendererCustomTitles.render(Self.parserCustomTitles.parse(source)), expectedResult)
    }

    // Custom types

    func testCustomType() {
        let ext = AlertsExtension(
            allowedTypes: AlertsExtension.standardTypes.merging(["INFO": "Information"]) { _, new in new })

        let parser = Parser { $0.extensions = [ext] }
        let renderer = HtmlRenderer { $0.extensions = [ext] }

        XCTAssertEqual(
            renderer.render(parser.parse("> [!INFO]\n> Custom alert")),
            """
            <div class="markdown-alert markdown-alert-info" data-alert-type="info">
            <p class="markdown-alert-title">Information</p>
            <p>Custom alert</p>
            </div>

            """)
    }

    func testMultipleCustomTypes() {
        let ext = AlertsExtension(
            allowedTypes: AlertsExtension.standardTypes.merging([
                "INFO": "Information",
                "SUCCESS": "Success!",
                "DANGER": "Danger!",
            ]) { _, new in new })

        let parser = Parser { $0.extensions = [ext] }
        let renderer = HtmlRenderer { $0.extensions = [ext] }

        let s = """
            > [!INFO]
            > Info content

            > [!SUCCESS]
            > Success content

            > [!DANGER]
            > Danger content
            """
        XCTAssertEqual(
            renderer.render(parser.parse(s)),
            """
            <div class="markdown-alert markdown-alert-info" data-alert-type="info">
            <p class="markdown-alert-title">Information</p>
            <p>Info content</p>
            </div>
            <div class="markdown-alert markdown-alert-success" data-alert-type="success">
            <p class="markdown-alert-title">Success!</p>
            <p>Success content</p>
            </div>
            <div class="markdown-alert markdown-alert-danger" data-alert-type="danger">
            <p class="markdown-alert-title">Danger!</p>
            <p>Danger content</p>
            </div>

            """)
    }

    func testStandardTypesWithCustomConfigured() {
        let ext = AlertsExtension(
            allowedTypes: AlertsExtension.standardTypes.merging(["INFO": "Information"]) { _, new in new })

        let parser = Parser { $0.extensions = [ext] }
        let renderer = HtmlRenderer { $0.extensions = [ext] }

        let s = "> [!NOTE]\n> Standard type\n"
        XCTAssertEqual(
            renderer.render(parser.parse(s)),
            """
            <div class="markdown-alert markdown-alert-note" data-alert-type="note">
            <p class="markdown-alert-title">Note</p>
            <p>Standard type</p>
            </div>

            """)
    }

    func testOverrideStandardTypeTitle() {
        let ext = AlertsExtension(
            allowedTypes: AlertsExtension.standardTypes.merging(["NOTE": "Nota"]) { _, new in new })

        let parser = Parser { $0.extensions = [ext] }
        let renderer = HtmlRenderer { $0.extensions = [ext] }

        let s = "> [!NOTE]\n> Localized title\n"
        XCTAssertEqual(
            renderer.render(parser.parse(s)),
            """
            <div class="markdown-alert markdown-alert-note" data-alert-type="note">
            <p class="markdown-alert-title">Nota</p>
            <p>Localized title</p>
            </div>

            """)
    }

    // Overwriting types

    func testOverwriteStandardTypes() {
        let allowedTypes = ["IMPORTANT": "Important"]
        let ext = AlertsExtension(
            allowedTypes: allowedTypes.merging(["BUG": "Known Bug"]) { _, new in new })
        let parser = Parser { $0.extensions = [ext] }
        let renderer = HtmlRenderer { $0.extensions = [ext] }

        var s = "> [!NOTE]\n> Regular block quote\n"
        XCTAssertEqual(
            renderer.render(parser.parse(s)),
            """
            <blockquote>
            <p>[!NOTE]
            Regular block quote</p>
            </blockquote>

            """)

        s = "> [!TIP]\n> Regular block quote\n"
        XCTAssertEqual(
            renderer.render(parser.parse(s)),
            """
            <blockquote>
            <p>[!TIP]
            Regular block quote</p>
            </blockquote>

            """)

        s = "> [!IMPORTANT]\n> Alert\n"
        XCTAssertEqual(
            renderer.render(parser.parse(s)),
            """
            <div class="markdown-alert markdown-alert-important" data-alert-type="important">
            <p class="markdown-alert-title">Important</p>
            <p>Alert</p>
            </div>

            """)

        s = "> [!BUG]\n> Alert\n"
        XCTAssertEqual(
            renderer.render(parser.parse(s)),
            """
            <div class="markdown-alert markdown-alert-bug" data-alert-type="bug">
            <p class="markdown-alert-title">Known Bug</p>
            <p>Alert</p>
            </div>

            """)
    }

    // Custom titles

    func testCustomTitle() {
        assertRenderingCustomTitles(
            "> [!NOTE] Custom title\n> Note with a custom title\n",
            """
            <div class="markdown-alert markdown-alert-note" data-alert-type="note">
            <p class="markdown-alert-title">Custom title</p>
            <p>Note with a custom title</p>
            </div>

            """)
    }

    func testCustomTitleNoSpace() {
        assertRenderingCustomTitles(
            "> [!NOTE]Custom title\n> Note with a custom title\n",
            """
            <div class="markdown-alert markdown-alert-note" data-alert-type="note">
            <p class="markdown-alert-title">Custom title</p>
            <p>Note with a custom title</p>
            </div>

            """)
    }

    func testCustomTitleExtraSpace() {
        assertRenderingCustomTitles(
            "> [!NOTE]            Custom title \n>    Note with a custom title\n",
            """
            <div class="markdown-alert markdown-alert-note" data-alert-type="note">
            <p class="markdown-alert-title">Custom title</p>
            <p>Note with a custom title</p>
            </div>

            """)
    }

    func testCustomTitleNoHardLineBreak() {
        assertRenderingCustomTitles(
            "> [!NOTE] Custom title\\\\\n>    Note with a custom title\n",
            """
            <div class="markdown-alert markdown-alert-note" data-alert-type="note">
            <p class="markdown-alert-title">Custom title\\</p>
            <p>Note with a custom title</p>
            </div>

            """)
    }

    func testCustomTitleWithComment() {
        assertRenderingCustomTitles(
            "> [!NOTE] Custom title <!-- Comment --> \n>    Note with a custom title\n",
            """
            <div class="markdown-alert markdown-alert-note" data-alert-type="note">
            <p class="markdown-alert-title">Custom title <!-- Comment --></p>
            <p>Note with a custom title</p>
            </div>

            """)
    }

    func testCustomTitleWithInlineFormatting() {
        assertRenderingCustomTitles(
            "> [!NOTE] Custom _title <ins>with **formatting**</ins>_\n> Note with a custom title\n",
            """
            <div class="markdown-alert markdown-alert-note" data-alert-type="note">
            <p class="markdown-alert-title">Custom <em>title <ins>with <strong>formatting</strong></ins></em></p>
            <p>Note with a custom title</p>
            </div>

            """)
    }

    func testCustomTitleWithLinkAndCode() {
        assertRenderingCustomTitles(
            "> [!IMPORTANT] See [docs](https://example.com) or `run()`\n> Note with a custom title\n",
            """
            <div class="markdown-alert markdown-alert-important" data-alert-type="important">
            <p class="markdown-alert-title">See <a href="https://example.com">docs</a> or <code>run()</code></p>
            <p>Note with a custom title</p>
            </div>

            """)
    }

    func testCustomTitleLeadingEmptyLines() {
        assertRenderingCustomTitles(
            ">\n> \n> [!NOTE] Custom **title**\n> Note with a custom title\n",
            """
            <div class="markdown-alert markdown-alert-note" data-alert-type="note">
            <p class="markdown-alert-title">Custom <strong>title</strong></p>
            <p>Note with a custom title</p>
            </div>

            """)
    }

    func testCustomTitleNoOverlappingInlines() {
        assertRenderingCustomTitles(
            "> [!NOTE] Custom _title with **opening `delimiters\n> Note` with** closing delimiters_\n",
            """
            <div class="markdown-alert markdown-alert-note" data-alert-type="note">
            <p class="markdown-alert-title">Custom _title with **opening `delimiters</p>
            <p>Note` with** closing delimiters_</p>
            </div>

            """)
    }

    func testCustomTitleIgnoresBlockContent() {
        assertRenderingCustomTitles(
            "> [!NOTE] ## Custom title looks like an ATX heading\n>But it's not\n",
            """
            <div class="markdown-alert markdown-alert-note" data-alert-type="note">
            <p class="markdown-alert-title">## Custom title looks like an ATX heading</p>
            <p>But it's not</p>
            </div>

            """)
    }

    func testCustomTitleNoBody() {
        // Alerts with no body are allowed.
        assertRenderingCustomTitles(
            "> [!NOTE] Custom _title_\n> \n>\n>\n",
            """
            <div class="markdown-alert markdown-alert-note" data-alert-type="note">
            <p class="markdown-alert-title">Custom <em>title</em></p>
            </div>

            """)
    }

    func testCustomTitleNoBodyNoSpace() {
        assertRenderingCustomTitles(
            "> [!NOTE] Custom _title_\n",
            """
            <div class="markdown-alert markdown-alert-note" data-alert-type="note">
            <p class="markdown-alert-title">Custom <em>title</em></p>
            </div>

            """)
    }

    func testOnlyTrailingWhitespaceIsNotCustomTitle() {
        assertRenderingCustomTitles(
            "> [!NOTE]  \n> Body text\n",
            """
            <div class="markdown-alert markdown-alert-note" data-alert-type="note">
            <p class="markdown-alert-title">Note</p>
            <p>Body text</p>
            </div>

            """)
    }

    // Lazy continuation

    func testNoLazyContinuationAfterMarker() {
        assertRendering(
            "> [!NOTE]\nBody text\n",
            """
            <div class="markdown-alert markdown-alert-note" data-alert-type="note">
            <p class="markdown-alert-title">Note</p>
            </div>
            <p>Body text</p>

            """)
    }

    func testNoLazyContinuationAfterTitle() {
        assertRenderingCustomTitles(
            "> [!NOTE] Custom title\nBody text\n",
            """
            <div class="markdown-alert markdown-alert-note" data-alert-type="note">
            <p class="markdown-alert-title">Custom title</p>
            </div>
            <p>Body text</p>

            """)
    }

    // Alert markers take precedence over link reference definitions

    func testAlertTakesPrecedence() {
        assertRenderingCustomTitles(
            "> [!NOTE]: https://example.com\n> Body text\n\n[!NOTE]\n",
            """
            <div class="markdown-alert markdown-alert-note" data-alert-type="note">
            <p class="markdown-alert-title">: https://example.com</p>
            <p>Body text</p>
            </div>
            <p>[!NOTE]</p>

            """)
    }

    func testAlertTakesPrecedenceBefore() {
        assertRenderingCustomTitles(
            "> [!NOTE]\n> Body text\n\n[!NOTE]: https://example.com\n",
            """
            <div class="markdown-alert markdown-alert-note" data-alert-type="note">
            <p class="markdown-alert-title">Note</p>
            <p>Body text</p>
            </div>

            """)
    }

    func testAlertTakesPrecedenceAfter() {
        assertRenderingCustomTitles(
            "[!NOTE]: https://example.com\n\n> [!NOTE]\n> Body text\n",
            """
            <div class="markdown-alert markdown-alert-note" data-alert-type="note">
            <p class="markdown-alert-title">Note</p>
            <p>Body text</p>
            </div>

            """)
    }

    // Nested alerts

    func testNoNestedAlertsByDefault() {
        assertRendering(
            "> [!TIP]\n> Body\n\n- > [!TIP]\n   > Nested body\n",
            """
            <div class="markdown-alert markdown-alert-tip" data-alert-type="tip">
            <p class="markdown-alert-title">Tip</p>
            <p>Body</p>
            </div>
            <ul>
            <li>
            <blockquote>
            <p>[!TIP]
            Nested body</p>
            </blockquote>
            </li>
            </ul>

            """)
    }

    func testNoNestedAlertsByDefaultLeadingEmptyLines() {
        assertRendering(
            ">\n>  \n> [!TIP]\n> Body\n\n- > [!TIP]\n   > Nested body\n",
            """
            <div class="markdown-alert markdown-alert-tip" data-alert-type="tip">
            <p class="markdown-alert-title">Tip</p>
            <p>Body</p>
            </div>
            <ul>
            <li>
            <blockquote>
            <p>[!TIP]
            Nested body</p>
            </blockquote>
            </li>
            </ul>

            """)
    }

    func testNestedAlerts() {
        let ext = AlertsExtension(allowsNestedAlerts: true)
        let parser = Parser { $0.extensions = [ext] }
        let renderer = HtmlRenderer { $0.extensions = [ext] }

        let source = """
            > [!TIP]
            > Tip body
            > > [!IMPORTANT]
            > > Important body

            - > [!NOTE]
              > Nested body
              >
              > 1. Ordered list body
              >
              >    > [!CAUTION]
              >    >
              >    > Deeply nested body
            """
        let expected = """
            <div class="markdown-alert markdown-alert-tip" data-alert-type="tip">
            <p class="markdown-alert-title">Tip</p>
            <p>Tip body</p>
            <div class="markdown-alert markdown-alert-important" data-alert-type="important">
            <p class="markdown-alert-title">Important</p>
            <p>Important body</p>
            </div>
            </div>
            <ul>
            <li>
            <div class="markdown-alert markdown-alert-note" data-alert-type="note">
            <p class="markdown-alert-title">Note</p>
            <p>Nested body</p>
            <ol>
            <li>
            <p>Ordered list body</p>
            <div class="markdown-alert markdown-alert-caution" data-alert-type="caution">
            <p class="markdown-alert-title">Caution</p>
            <p>Deeply nested body</p>
            </div>
            </li>
            </ol>
            </div>
            </li>
            </ul>

            """
        XCTAssertEqual(renderer.render(parser.parse(source)), expected)
    }

    // Unregistered (manually constructed) alert types

    func testRenderManuallyConstructedAlertWithUnregisteredType() {
        // 手工构造、未经 Builder 注册的 type:渲染不得崩溃,标题回退为 type 原名。
        let alert = Alert("CUSTOM")
        let paragraph = Paragraph()
        paragraph.appendChild(Text("Body text"))
        alert.appendChild(paragraph)
        let document = Document()
        document.appendChild(alert)

        let ext = AlertsExtension()
        let renderer = HtmlRenderer { $0.extensions = [ext] }
        XCTAssertEqual(
            renderer.render(document),
            """
            <div class="markdown-alert markdown-alert-custom" data-alert-type="custom">
            <p class="markdown-alert-title">CUSTOM</p>
            <p>Body text</p>
            </div>

            """)
    }

    func testTextContentRenderManuallyConstructedAlertWithUnregisteredType() {
        // 同上,针对 TextContentRenderer
        let alert = Alert("CUSTOM")
        let paragraph = Paragraph()
        paragraph.appendChild(Text("Body text"))
        alert.appendChild(paragraph)
        let document = Document()
        document.appendChild(alert)

        let ext = AlertsExtension()
        let renderer = TextContentRenderer { $0.extensions = [ext] }
        XCTAssertEqual(renderer.render(document), "CUSTOM\nBody text")
    }

    // AST

    func testAlertParsedAsAlertNode() {
        let document = Self.parser.parse("> [!NOTE]\n> This is a note\n")
        let firstChild = document.firstChild
        XCTAssertTrue(firstChild is Alert)
        let alert = firstChild as! Alert
        XCTAssertEqual(alert.type, "NOTE")
    }

    func testCustomTypeParsedAsAlertNode() {
        let ext = AlertsExtension(
            allowedTypes: AlertsExtension.standardTypes.merging(["INFO": "Information"]) { _, new in new })
        let parser = Parser { $0.extensions = [ext] }

        let document = parser.parse("> [!INFO]\n> Custom alert")
        let alert = document.firstChild as! Alert

        XCTAssertEqual(alert.type, "INFO")
    }

    // Source positions

    func testTitleSourcePositionPreserved() {
        let source = "> [!NOTE] Custom title\n> Body text\n"
        let document = Self.parserCustomTitles.parse(source)
        let alert = document.firstChild as! Alert
        let title = alert.firstChild as! AlertTitle

        // "Custom title" is at column 10, length 12 in line 0
        XCTAssertEqual(title.sourceSpans, [SourceSpan(lineIndex: 0, columnIndex: 10, inputIndex: 10, length: 12)])
    }

    func testTitleSourcePositionPreservedBetweenBlocks() {
        let source = "- List\n\n> [!NOTE] Custom title\n> Body text\n\nPlain paragraph\n"
        let document = Self.parserCustomTitles.parse(source)
        let alert = document.firstChild!.next as! Alert
        let title = alert.firstChild as! AlertTitle

        // "Custom title" is at column 10, length 12 in line 2
        XCTAssertEqual(title.sourceSpans, [SourceSpan(lineIndex: 2, columnIndex: 10, inputIndex: 18, length: 12)])
    }

    func testTitleSourcePositionWithLeadingAndTrailingSpaces() {
        let source = "> [!NOTE]    Custom title  \n> Body text\n"
        let document = Self.parserCustomTitles.parse(source)
        let alert = document.firstChild as! Alert
        let title = alert.firstChild as! AlertTitle

        // Both leading and trailing spaces are trimmed
        XCTAssertEqual(title.sourceSpans, [SourceSpan(lineIndex: 0, columnIndex: 13, inputIndex: 13, length: 12)])
    }

    func testTitleWithInlineFormattingSourcePosition() {
        let source = "> [!NOTE] Custom _title_\n> Body text\n"
        let document = Self.parserCustomTitles.parse(source)
        let alert = document.firstChild as! Alert
        let title = alert.firstChild as! AlertTitle

        // "Custom _title_" is at column 10, length 14
        XCTAssertEqual(title.sourceSpans, [SourceSpan(lineIndex: 0, columnIndex: 10, inputIndex: 10, length: 14)])

        // First child: "Custom " text node
        let firstText = title.firstChild
        XCTAssertTrue(firstText is Text)
        XCTAssertEqual((firstText as! Text).literal, "Custom ")
        XCTAssertEqual(firstText!.sourceSpans, [SourceSpan(lineIndex: 0, columnIndex: 10, inputIndex: 10, length: 7)])

        // Second child: emphasis node containing "title"
        let emphasis = firstText!.next
        XCTAssertTrue(emphasis is Emphasis)
        XCTAssertEqual(emphasis!.sourceSpans, [SourceSpan(lineIndex: 0, columnIndex: 17, inputIndex: 17, length: 7)])

        // Text inside emphasis: "title"
        let titleText = emphasis!.firstChild
        XCTAssertTrue(titleText is Text)
        XCTAssertEqual((titleText as! Text).literal, "title")
        XCTAssertEqual(titleText!.sourceSpans, [SourceSpan(lineIndex: 0, columnIndex: 18, inputIndex: 18, length: 5)])
    }

    func testTitleWithNestedInlineFormattingSourcePosition() {
        let source = "> [!NOTE] Text with **bold _and italic_**\n> Body text\n"
        let document = Self.parserCustomTitles.parse(source)
        let alert = document.firstChild as! Alert
        let title = alert.firstChild as! AlertTitle

        XCTAssertEqual(title.sourceSpans, [SourceSpan(lineIndex: 0, columnIndex: 10, inputIndex: 10, length: 31)])

        // First child: "Text with " text node
        let firstText = title.firstChild
        XCTAssertTrue(firstText is Text)
        XCTAssertEqual((firstText as! Text).literal, "Text with ")
        XCTAssertEqual(firstText!.sourceSpans, [SourceSpan(lineIndex: 0, columnIndex: 10, inputIndex: 10, length: 10)])

        // Second child: strong emphasis node
        let strong = firstText!.next
        XCTAssertTrue(strong is StrongEmphasis)
        XCTAssertEqual(strong!.sourceSpans, [SourceSpan(lineIndex: 0, columnIndex: 20, inputIndex: 20, length: 21)])

        // Inside strong: "bold " text
        let boldText = strong!.firstChild
        XCTAssertTrue(boldText is Text)
        XCTAssertEqual((boldText as! Text).literal, "bold ")
        XCTAssertEqual(boldText!.sourceSpans, [SourceSpan(lineIndex: 0, columnIndex: 22, inputIndex: 22, length: 5)])

        // Inside strong: emphasis node with "and italic"
        let emphasis = boldText!.next
        XCTAssertTrue(emphasis is Emphasis)
        XCTAssertEqual(emphasis!.sourceSpans, [SourceSpan(lineIndex: 0, columnIndex: 27, inputIndex: 27, length: 12)])

        // Text inside emphasis: "and italic"
        let italicText = emphasis!.firstChild
        XCTAssertTrue(italicText is Text)
        XCTAssertEqual((italicText as! Text).literal, "and italic")
        XCTAssertEqual(italicText!.sourceSpans, [SourceSpan(lineIndex: 0, columnIndex: 28, inputIndex: 28, length: 10)])
    }

    /// `>` 后紧跟 tab:GitHub 语义下 `[!TYPE]` 不在引用内容行首,不构成 alert。
    /// 此前 Case A(新起一行以 > 开头)接受 tab 而 Case B(提升已有空引用)不接受,
    /// 同一写法因引用块是否已开启而结果不同;现统一为不识别。
    func testTabAfterQuoteMarkerIsNotAlert() {
        assertRendering(
            ">\t[!NOTE]\n> body\n",
            "<blockquote>\n<p>[!NOTE]\nbody</p>\n</blockquote>\n")
        // 提升路径(引用块已存在)同样不识别
        assertRendering(
            ">\n>\t[!NOTE]\n> body\n",
            "<blockquote>\n<p>[!NOTE]\nbody</p>\n</blockquote>\n")
        // 对照:空格分隔仍是 alert
        assertRendering(
            "> [!NOTE]\n> body\n",
            """
            <div class="markdown-alert markdown-alert-note" data-alert-type="note">
            <p class="markdown-alert-title">Note</p>
            <p>body</p>
            </div>

            """)
    }
}

