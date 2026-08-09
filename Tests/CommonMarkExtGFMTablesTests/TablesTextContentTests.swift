import XCTest
import CommonMark
import CommonMarkExtGFMTables
import CommonMarkTestUtil

/// 移植自 commonmark-ext-gfm-tables/.../TablesTextContentTest.java
final class TablesTextContentTests: XCTestCase {

    private static let extensions: [any Extension] = [TablesExtension.create()]
    private static let parser = Parser.builder().extensions(extensions).build()
    private static let compactRenderer = TextContentRenderer.builder().extensions(extensions).build()
    private static let separateRenderer =
        TextContentRenderer.builder().extensions(extensions).lineBreakRendering(.separateBlocks).build()
    private static let strippedRenderer =
        TextContentRenderer.builder().extensions(extensions).lineBreakRendering(.strip).build()

    func testOneHeadNoBody() {
        assertCompact("Abc|Def\n---|---", "Abc| Def")
    }

    func testOneColumnOneHeadNoBody() {
        let expected = "Abc"
        assertCompact("|Abc\n|---\n", expected)
        assertCompact("|Abc|\n|---|\n", expected)
        assertCompact("Abc|\n---|\n", expected)

        // Pipe required on separator
        assertCompact("|Abc\n---\n", "|Abc")
        // Pipe required on head
        assertCompact("Abc\n|---\n", "Abc\n|---")
    }

    func testOneColumnOneHeadOneBody() {
        let expected = "Abc\n1"
        assertCompact("|Abc\n|---\n|1", expected)
        assertCompact("|Abc|\n|---|\n|1|", expected)
        assertCompact("Abc|\n---|\n1|", expected)

        // Pipe required on separator
        assertCompact("|Abc\n---\n|1", "|Abc\n|1")
    }

    func testOneHeadOneBody() {
        assertCompact("Abc|Def\n---|---\n1|2", "Abc| Def\n1| 2")
    }

    func testSeparatorMustNotHaveLessPartsThanHead() {
        assertCompact("Abc|Def|Ghi\n---|---\n1|2|3", "Abc|Def|Ghi\n---|---\n1|2|3")
    }

    func testPadding() {
        assertCompact(" Abc  | Def \n --- | --- \n 1 | 2 ", "Abc| Def\n1| 2")
    }

    func testPaddingWithCodeBlockIndentation() {
        assertCompact("Abc|Def\n---|---\n    1|2", "Abc| Def\n1| 2")
    }

    func testPipesOnOutside() {
        assertCompact("|Abc|Def|\n|---|---|\n|1|2|", "Abc| Def\n1| 2")
    }

    func testInlineElements() {
        assertCompact("*Abc*|Def\n---|---\n1|2", "Abc| Def\n1| 2")
    }

    func testEscapedPipe() {
        assertCompact("Abc|Def\n---|---\n1\\|2|20", "Abc| Def\n1|2| 20")
    }

    func testAlignLeft() {
        assertCompact("Abc|Def\n:---|---\n1|2", "Abc| Def\n1| 2")
    }

    func testAlignRight() {
        assertCompact("Abc|Def\n---:|---\n1|2", "Abc| Def\n1| 2")
    }

    func testAlignCenter() {
        assertCompact("Abc|Def\n:---:|---\n1|2", "Abc| Def\n1| 2")
    }

    func testAlignCenterSecond() {
        assertCompact("Abc|Def\n---|:---:\n1|2", "Abc| Def\n1| 2")
    }

    func testAlignLeftWithSpaces() {
        assertCompact("Abc|Def\n :--- |---\n1|2", "Abc| Def\n1| 2")
    }

    func testAlignmentMarkerMustBeNextToDashes() {
        assertCompact("Abc|Def\n: ---|---", "Abc|Def\n: ---|---")
        assertCompact("Abc|Def\n--- :|---", "Abc|Def\n--- :|---")
        assertCompact("Abc|Def\n---|: ---", "Abc|Def\n---|: ---")
        assertCompact("Abc|Def\n---|--- :", "Abc|Def\n---|--- :")
    }

    func testBodyCanNotHaveMoreColumnsThanHead() {
        assertCompact("Abc|Def\n---|---\n1|2|3", "Abc| Def\n1| 2")
    }

    func testBodyWithFewerColumnsThanHeadResultsInEmptyCells() {
        assertCompact("Abc|Def|Ghi\n---|---|---\n1|2", "Abc| Def| Ghi\n1| 2| ")
    }

    func testInsideBlockQuote() {
        assertCompact("> Abc|Def\n> ---|---\n> 1|2", "\u{AB}Abc| Def\n1| 2\u{BB}")
    }

    func testTableWithLazyContinuationLine() {
        assertCompact("Abc|Def\n---|---\n1|2\nlazy", "Abc| Def\n1| 2\nlazy| ")
    }

    func testTableBetweenOtherBlocks() {
        let s = "Foo\n\nAbc|Def\n---|---\n1|2\n\nBar"
        assertCompact(s, "Foo\nAbc| Def\n1| 2\nBar")
        assertSeparate(s, "Foo\n\nAbc| Def\n1| 2\n\nBar")
        assertStripped(s, "Foo Abc| Def 1| 2 Bar")
    }

    private func assertCompact(_ source: String, _ expected: String) {
        let doc = Self.parser.parse(source)
        let actualRendering = Self.compactRenderer.render(doc)
        Asserts.assertRendering(source, expected: expected, actual: actualRendering)
    }

    private func assertSeparate(_ source: String, _ expected: String) {
        let doc = Self.parser.parse(source)
        let actualRendering = Self.separateRenderer.render(doc)
        Asserts.assertRendering(source, expected: expected, actual: actualRendering)
    }

    private func assertStripped(_ source: String, _ expected: String) {
        let doc = Self.parser.parse(source)
        let actualRendering = Self.strippedRenderer.render(doc)
        Asserts.assertRendering(source, expected: expected, actual: actualRendering)
    }
}
