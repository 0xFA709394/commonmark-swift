import XCTest
import CommonMark
import CommonMarkExtGFMAlerts
import CommonMarkTestUtil

/// 移植自 commonmark-ext-gfm-alerts/.../AlertsTextContentRendererTest.java
final class AlertsTextContentRendererTests: XCTestCase {

    private static let extensions: [any Extension] = [AlertsExtension.create()]
    private static let parser = Parser.builder().extensions(extensions).build()

    private static let compactRenderer = TextContentRenderer.builder().extensions(extensions).build()
    private static let separateRenderer =
        TextContentRenderer.builder().extensions(extensions).lineBreakRendering(.separateBlocks).build()
    private static let strippedRenderer =
        TextContentRenderer.builder().extensions(extensions).lineBreakRendering(.strip).build()

    private static let extensionsCustomTitles: [any Extension] = [
        AlertsExtension.builder().allowCustomTitles(true).allowNestedAlerts(true).build()
    ]
    private static let parserCustomTitles = Parser.builder().extensions(extensionsCustomTitles).build()

    private static let compactRendererCustom =
        TextContentRenderer.builder().extensions(extensionsCustomTitles).build()
    private static let separateRendererCustom =
        TextContentRenderer.builder().extensions(extensionsCustomTitles).lineBreakRendering(.separateBlocks).build()
    private static let strippedRendererCustom =
        TextContentRenderer.builder().extensions(extensionsCustomTitles).lineBreakRendering(.strip).build()

    func testAlertNoBody() {
        let source = "> [!NOTE]"
        assertCompact(source, "Note")
        assertSeparate(source, "Note")
        assertStripped(source, "Note")
    }

    func testAlertWithBody() {
        let source = "> [!NOTE]\n> Body text"
        assertCompact(source, "Note\nBody text")
        assertSeparate(source, "Note\n\nBody text")
        assertStripped(source, "Note: Body text")
    }

    func testAlertWithMultilineBody() {
        let source = "> [!WARNING]\n> First line\n> Second line"
        assertCompact(source, "Warning\nFirst line\nSecond line")
        assertSeparate(source, "Warning\n\nFirst line\nSecond line")
        assertStripped(source, "Warning: First line Second line")
    }

    func testAlertWithParagraphBody() {
        let source = "> [!IMPORTANT]\n>\n> First paragraph\n>\n> Second paragraph"
        assertCompact(source, "Important\nFirst paragraph\nSecond paragraph")
        assertSeparate(source, "Important\n\nFirst paragraph\n\nSecond paragraph")
        assertStripped(source, "Important: First paragraph Second paragraph")
    }

    func testMultipleAlerts() {
        let source = "> [!NOTE]\n> First\n\n> [!TIP]\n> Second"
        assertCompact(source, "Note\nFirst\nTip\nSecond")
        assertSeparate(source, "Note\n\nFirst\n\nTip\n\nSecond")
        assertStripped(source, "Note: First Tip: Second")
    }

    func testAlertWithInlineFormatting() {
        let source = "> [!NOTE]\n> This has *emphasis* and **strong**"
        assertCompact(source, "Note\nThis has emphasis and strong")
        assertSeparate(source, "Note\n\nThis has emphasis and strong")
        assertStripped(source, "Note: This has emphasis and strong")
    }

    // Custom titles

    func testAlertWithCustomTitle() {
        let source = "> [!NOTE] Custom title\n> This has *emphasis* and **strong**"
        assertCompactCustomTitles(source, "Custom title\nThis has emphasis and strong")
        assertSeparateCustomTitles(source, "Custom title\n\nThis has emphasis and strong")
        assertStrippedCustomTitles(source, "Custom title: This has emphasis and strong")
    }

    func testAlertWithCustomTitleNoBody() {
        let source = "> [!NOTE] Custom _title_"
        assertCompactCustomTitles(source, "Custom title")
        assertSeparateCustomTitles(source, "Custom title")
        assertStrippedCustomTitles(source, "Custom title")
    }

    // Nested alerts

    func testAlertWithinList() {
        let source = "- > [!WARNING]\n  > This has _emphasis_ and `code`"
        assertCompactCustomTitles(source, "- Warning\n  This has emphasis and \"code\"")
        assertSeparateCustomTitles(source, "- Warning\n  This has emphasis and \"code\"")
        assertStrippedCustomTitles(source, "Warning: This has emphasis and \"code\"")
    }

    func testAlertWithinBlockQuote() {
        let source = ">\n> > [!WARNING]\n> > This has _emphasis_ and **strong**"
        assertCompactCustomTitles(source, "\u{AB}Warning\nThis has emphasis and strong\u{BB}")
        assertSeparateCustomTitles(source, "\u{AB}Warning\n\nThis has emphasis and strong\u{BB}")
        assertStrippedCustomTitles(source, "\u{AB}Warning: This has emphasis and strong\u{BB}")
    }

    func testAlertWithinAlert() {
        let source = "> [!NOTE] Custom title\n> Body text\n> > [!WARNING]\n> > Nested body text"
        assertCompactCustomTitles(source, "Custom title\nBody text\nWarning\nNested body text")
        assertSeparateCustomTitles(
            source, "Custom title\n\nBody text\n\nWarning\n\nNested body text")
        assertStrippedCustomTitles(source, "Custom title: Body text Warning: Nested body text")
    }

    // Helpers

    private func assertCompact(_ source: String, _ expected: String) {
        let doc = Self.parser.parse(source)
        Asserts.assertRendering(source, expected: expected, actual: Self.compactRenderer.render(doc))
    }

    private func assertSeparate(_ source: String, _ expected: String) {
        let doc = Self.parser.parse(source)
        Asserts.assertRendering(source, expected: expected, actual: Self.separateRenderer.render(doc))
    }

    private func assertStripped(_ source: String, _ expected: String) {
        let doc = Self.parser.parse(source)
        Asserts.assertRendering(source, expected: expected, actual: Self.strippedRenderer.render(doc))
    }

    private func assertCompactCustomTitles(_ source: String, _ expected: String) {
        let doc = Self.parserCustomTitles.parse(source)
        Asserts.assertRendering(source, expected: expected, actual: Self.compactRendererCustom.render(doc))
    }

    private func assertSeparateCustomTitles(_ source: String, _ expected: String) {
        let doc = Self.parserCustomTitles.parse(source)
        Asserts.assertRendering(source, expected: expected, actual: Self.separateRendererCustom.render(doc))
    }

    private func assertStrippedCustomTitles(_ source: String, _ expected: String) {
        let doc = Self.parserCustomTitles.parse(source)
        Asserts.assertRendering(source, expected: expected, actual: Self.strippedRendererCustom.render(doc))
    }
}
