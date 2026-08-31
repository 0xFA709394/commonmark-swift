import XCTest
import CommonMark
import CommonMarkExtGFMAlerts

/// 移植自 commonmark-ext-gfm-alerts/.../AlertsMarkdownRendererTest.java
final class AlertsMarkdownRendererTests: XCTestCase {

    private static let extensions: [any Extension] = [AlertsExtension()]
    private static let parser = Parser.builder().extensions(extensions).build()
    private static let renderer = MarkdownRenderer.builder().extensions(extensions).build()

    private static let extensionsCustomTitles: [any Extension] = [
        AlertsExtension(allowsCustomTitles: true)
    ]
    private static let parserCustomTitles = Parser.builder().extensions(extensionsCustomTitles).build()
    private static let rendererCustomTitles = MarkdownRenderer.builder().extensions(extensionsCustomTitles).build()

    func testAlertRoundTrip() {
        assertRoundTrip("> [!WARNING]\n> Be careful\n")
    }

    func testAllStandardTypesRoundTrip() {
        assertRoundTrip("> [!NOTE]\n> Note\n")
        assertRoundTrip("> [!TIP]\n> Tip\n")
        assertRoundTrip("> [!IMPORTANT]\n> Important\n")
        assertRoundTrip("> [!WARNING]\n> Warning\n")
        assertRoundTrip("> [!CAUTION]\n> Caution\n")
    }

    func testLowercaseTypeRendersAsUppercase() {
        // Lowercase input gets normalized to uppercase type
        let rendered = Self.renderer.render(Self.parser.parse("> [!note]\n> Content\n"))
        XCTAssertEqual(rendered, "> [!NOTE]\n> Content\n")
    }

    func testLeadingAndTrailingLinesAreRemoved() {
        let rendered = Self.renderer.render(Self.parser.parse(">\n>  \n>[!NOTE]\n> Content\n>\n>   \n"))
        XCTAssertEqual(rendered, "> [!NOTE]\n> Content\n")
    }

    func testAlertWithMultipleParagraphs() {
        let input = "> [!NOTE]\n> First paragraph\n>\n> Second paragraph\n"
        // MarkdownWriter always writes the prefix including trailing space
        let expected = "> [!NOTE]\n> First paragraph\n> \n> Second paragraph\n"
        let rendered = Self.renderer.render(Self.parser.parse(input))
        XCTAssertEqual(rendered, expected)
    }

    func testCustomTypeRoundTrip() {
        let ext = AlertsExtension(
            allowedTypes: AlertsExtension.standardTypes.merging(["INFO": "Information"]) { _, new in new })

        let parser = Parser.builder().extensions([ext]).build()
        let renderer = MarkdownRenderer.builder().extensions([ext]).build()
        let input = "> [!INFO]\n> Custom type\n"

        assertRoundTrip(input, parser, renderer)
    }

    func testAlertWithList() {
        let input = "> [!NOTE]\n> Items:\n> \n> - First\n> - Second\n"
        assertRoundTrip(input)
    }

    func testAlertNoBody() {
        let input = "> [!NOTE]\n"
        assertRoundTrip(input)
    }

    func testAlertNoBodyOtherBlocks() {
        let input = "- List\n\n> [!NOTE]\n\n- List\n"
        assertRoundTrip(input)
    }

    // Custom titles

    func testCustomTitleRoundTrip() {
        assertRoundTripCustomTitles("> [!WARNING] Custom title\n> Be careful\n")
    }

    func testCustomTitleWithFormattingRoundTrip() {
        assertRoundTripCustomTitles(
            "> [!WARNING] Custom _title **with `formatting`**_\n> Be careful\n")
    }

    func testCustomTitleWithMultipleBlocks() {
        let input =
            "> [!NOTE]Title\n> First paragraph\n>\n> Second paragraph\n>\n> - > Nested blocks\n"
        // MarkdownWriter always writes the prefix including trailing space
        let expected =
            "> [!NOTE] Title\n> First paragraph\n> \n> Second paragraph\n> \n> - > Nested blocks\n"
        let rendered = Self.rendererCustomTitles.render(Self.parserCustomTitles.parse(input))
        XCTAssertEqual(rendered, expected)
    }

    func testCustomTitleNoBody() {
        let input = "> [!WARNING] Custom title\n"
        assertRoundTripCustomTitles(input)
    }

    func testCustomTitleNoBodyOtherBlocks() {
        let input = "1. Ordered list\n\n> [!WARNING] Custom title\n\n1. Ordered list\n"
        assertRoundTripCustomTitles(input)
    }

    // Helpers

    private func assertRoundTrip(_ input: String, _ parser: Parser, _ renderer: MarkdownRenderer, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(renderer.render(parser.parse(input)), input, file: file, line: line)
    }

    private func assertRoundTrip(_ input: String, file: StaticString = #filePath, line: UInt = #line) {
        assertRoundTrip(input, Self.parser, Self.renderer, file: file, line: line)
    }

    private func assertRoundTripCustomTitles(_ input: String, file: StaticString = #filePath, line: UInt = #line) {
        assertRoundTrip(input, Self.parserCustomTitles, Self.rendererCustomTitles, file: file, line: line)
    }
}
