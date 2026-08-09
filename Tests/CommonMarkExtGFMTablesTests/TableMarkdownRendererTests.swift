import XCTest
import CommonMark
import CommonMarkExtGFMTables

/// 移植自 commonmark-ext-gfm-tables/.../TableMarkdownRendererTest.java
final class TableMarkdownRendererTests: XCTestCase {

    private static let extensions: [any Extension] = [TablesExtension.create()]
    private static let parser = Parser.builder().extensions(extensions).build()
    private static let renderer = MarkdownRenderer.builder().extensions(extensions).build()

    func testHeadNoBody() {
        assertRoundTrip("|Abc|\n|---|\n")
        assertRoundTrip("|Abc|Def|\n|---|---|\n")
        assertRoundTrip("|Abc||\n|---|---|\n")
    }

    func testHeadAndBody() {
        assertRoundTrip("|Abc|\n|---|\n|1|\n")
        assertRoundTrip("|Abc|Def|\n|---|---|\n|1|2|\n")
    }

    func testBodyHasFewerColumns() {
        // Could try not to write empty trailing cells but this is fine too
        assertRoundTrip("|Abc|Def|\n|---|---|\n|1||\n")
    }

    func testAlignment() {
        assertRoundTrip("|Abc|Def|\n|:---|---|\n|1|2|\n")
        assertRoundTrip("|Abc|Def|\n|---|---:|\n|1|2|\n")
        assertRoundTrip("|Abc|Def|\n|:---:|:---:|\n|1|2|\n")
    }

    func testInsideBlockQuote() {
        assertRoundTrip("> |Abc|Def|\n> |---|---|\n> |1|2|\n")
    }

    func testMultipleTables() {
        assertRoundTrip("|Abc|Def|\n|---|---|\n\n|One|\n|---|\n|Only|\n")
    }

    func testEscaping() {
        assertRoundTrip("|Abc|Def|\n|---|---|\n|Pipe in|text \\||\n")
        assertRoundTrip("|Abc|Def|\n|---|---|\n|Pipe in|code `\\|`|\n")
        assertRoundTrip("|Abc|Def|\n|---|---|\n|Inline HTML|<span>Foo\\|bar</span>|\n")
    }

    func testEscaped() {
        // `|` in Text nodes needs to be escaped, otherwise the generated Markdown does not get
        // parsed back as a table
        assertRoundTrip("\\|Abc\\|\n\\|---\\|\n")
    }

    private func render(_ source: String) -> String {
        Self.renderer.render(Self.parser.parse(source))
    }

    private func assertRoundTrip(_ input: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(render(input), input, file: file, line: line)
    }
}
