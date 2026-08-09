import Foundation
import XCTest
@testable import CommonMark
import CommonMarkTestUtil

/// 移植自 commonmark/src/test/java/org/commonmark/test/ParserTest.java
///
/// 偏差说明:ioReaderTest(parseReader)不移植;异常断言(precondition)用例不移植。
final class ParserTests: XCTestCase {

    func testEnabledBlockTypes() {
        let given = "# heading 1\n\nnot a heading"

        var parser = Parser.builder().build()  // all core parsers by default
        var document = parser.parse(given)
        XCTAssertTrue(document.firstChild is Heading)

        parser = Parser.builder().enabledBlockTypes([Heading.self]).build()
        document = parser.parse(given)
        XCTAssertTrue(document.firstChild is Heading)

        parser = Parser.builder().enabledBlockTypes([]).build()
        document = parser.parse(given)
        XCTAssertFalse(document.firstChild is Heading)
    }

    func testIndentation() {
        let given = " - 1 space\n   - 3 spaces\n     - 5 spaces\n\t - tab + space"
        let parser = Parser.builder().build()
        let document = parser.parse(given)

        XCTAssertTrue(document.firstChild is BulletList)

        var list = document.firstChild!  // first level list
        XCTAssertEqual(
            list.lastChild === list.firstChild, true, "expect one child")
        XCTAssertEqual(firstText(list.firstChild!), "1 space")

        list = list.firstChild!.lastChild!  // second level list
        XCTAssertEqual(list.lastChild === list.firstChild, true, "expect one child")
        XCTAssertEqual(firstText(list.firstChild!), "3 spaces")

        list = list.firstChild!.lastChild!  // third level list
        XCTAssertEqual(firstText(list.firstChild!), "5 spaces")
        XCTAssertEqual(firstText(list.firstChild!.next!), "tab + space")
    }

    private final class FakeInlineParser: InlineParser {
        func parse(_ lines: SourceLines, _ node: Node) {
            node.appendChild(ThematicBreak())
        }
    }

    private struct FakeInlineParserFactory: InlineParserFactory {
        func create(_ inlineParserContext: InlineParserContext) -> InlineParser {
            FakeInlineParser()
        }
    }

    func testInlineParser() {
        let parser = Parser.builder().inlineParserFactory(FakeInlineParserFactory()).build()
        let input = "**bold** **bold** ~~strikethrough~~"

        XCTAssertTrue(parser.parse(input).firstChild!.firstChild is ThematicBreak)
    }

    func testThreading() throws {
        let parser = Parser.builder().build()
        let spec = TestResources.readAsString(TestResources.spec(in: testResourceBundle))

        let renderer = HtmlRenderer.builder().build()
        let expectedRendering = renderer.render(parser.parse(spec))

        // Parse in parallel using the same Parser instance.
        var results = [Node?](repeating: nil, count: 40)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: 40) { i in
            results[i] = parser.parse(spec)
            lock.lock()
            lock.unlock()
        }

        for node in results {
            XCTAssertEqual(renderer.render(node!), expectedRendering)
        }
    }

    func testMaxOpenBlockParsersIsOptIn() {
        let parser = Parser.builder().build()

        let document = parser.parse(alternatingNestedList(9))

        XCTAssertEqual(renderText(deepestStructuredParagraph(document, 9)), "level9")
    }

    func testMaxOpenBlockParsersPreservesSevenLogicalListLevelsAtSeventeenBlocks() {
        let parser = Parser.builder().maxOpenBlockParsers(17).build()

        let document = parser.parse(alternatingNestedList(7))

        XCTAssertEqual(renderText(deepestStructuredParagraph(document, 7)), "level7")
    }

    func testMaxOpenBlockParsersPreservesEightLogicalListLevelsAtSeventeenBlocks() {
        let parser = Parser.builder().maxOpenBlockParsers(17).build()

        let document = parser.parse(alternatingNestedList(8))

        XCTAssertEqual(renderText(deepestStructuredParagraph(document, 8)), "level8")
    }

    func testMaxOpenBlockParsersDegradesTheNinthLogicalListLevelToPlainText() {
        let parser = Parser.builder().maxOpenBlockParsers(17).build()

        let document = parser.parse(alternatingNestedList(9))
        let deepestParagraph = deepestStructuredParagraph(document, 8)

        XCTAssertEqual(renderText(deepestParagraph), "level8\n\\- level9")
        XCTAssertNil(deepestParagraph.next)
    }

    func testMaxOpenBlockParsersAlsoLimitsMixedListAndBlockQuoteNesting() {
        let parser = Parser.builder().maxOpenBlockParsers(5).build()

        let document =
            parser.parse(
                ["- level1", "  > level2", "  > > level3", "  > > > level4"].joined(separator: "\n"))

        let listBlock = document.firstChild
        XCTAssertTrue(listBlock is BulletList)

        let listItem = listBlock!.firstChild
        let blockQuote1 = listItem!.lastChild
        XCTAssertTrue(blockQuote1 is BlockQuote)

        let blockQuote2 = blockQuote1!.lastChild
        XCTAssertTrue(blockQuote2 is BlockQuote)

        let deepestParagraph = blockQuote2!.lastChild
        XCTAssertTrue(deepestParagraph is Paragraph)
        XCTAssertEqual(renderText(deepestParagraph!), "level3\n\\> level4")
        XCTAssertNil(deepestParagraph!.next)
    }

    func testMaxInlineNestingLimitsEmphasisNestingDepth() {
        let parser = Parser.builder().maxInlineNesting(3).build()

        let document = parser.parse(String(repeating: "*", count: 20) + "x" + String(repeating: "*", count: 20))

        let paragraph = document.firstChild!
        XCTAssertTrue(paragraph is Paragraph)

        // Leftover, un-nested delimiters remain as literal text either side.
        XCTAssertTrue(paragraph.firstChild is Text)
        XCTAssertEqual((paragraph.firstChild as! Text).literal, String(repeating: "*", count: 14))
        XCTAssertTrue(paragraph.lastChild is Text)
        XCTAssertEqual((paragraph.lastChild as! Text).literal, String(repeating: "*", count: 14))

        // Nesting itself is capped at the configured depth.
        var depth = 0
        var node: Node? = paragraph.firstChild!.next
        while node is StrongEmphasis {
            depth += 1
            node = node!.firstChild
        }
        XCTAssertEqual(depth, 3)
        XCTAssertTrue(node is Text)
        XCTAssertEqual((node as! Text).literal, "x")
    }

    func testMaxInlineNestingZeroTreatsAllInlineStructureAsText() {
        let parser = Parser.builder().maxInlineNesting(0).build()
        let renderer = HtmlRenderer.builder().build()

        XCTAssertEqual(renderer.render(parser.parse("*a*")), "<p>*a*</p>\n")
        XCTAssertEqual(renderer.render(parser.parse("[a](u)")), "<p>[a](u)</p>\n")
        XCTAssertEqual(renderer.render(parser.parse("![a](u)")), "<p>![a](u)</p>\n")
    }

    func testMaxInlineNestingTreatsBracketsOverLimitAsText() {
        let parser = Parser.builder().maxInlineNesting(1).build()
        let renderer = HtmlRenderer.builder().build()

        // The inner image is within the limit; the outer one would nest a level deeper, so its
        // brackets are treated as plain text.
        XCTAssertEqual(
            renderer.render(parser.parse("![![a](u)](v)")),
            "<p>![<img src=\"u\" alt=\"a\" />](v)</p>\n")
    }

    func testMaxInlineNestingCanBeExceededByOneLevelInsideBrackets() {
        // The limit is checked when the closing bracket is parsed, but emphasis inside the
        // brackets is only processed after that, so it isn't counted for the link itself (only
        // for anything wrapping the link). That means brackets can exceed the limit by one level:
        // documenting, not prescribing, this behavior. Note the asymmetry with emphasis on the
        // outside, where the link's depth is visible and the emphasis is treated as text.
        let parser = Parser.builder().maxInlineNesting(1).build()
        let renderer = HtmlRenderer.builder().build()

        XCTAssertEqual(
            renderer.render(parser.parse("[*a*](u)")), "<p><a href=\"u\"><em>a</em></a></p>\n")
        XCTAssertEqual(
            renderer.render(parser.parse("*[a](u)*")), "<p>*<a href=\"u\">a</a>*</p>\n")
    }

    func testDeeplyNestedInlineDoesNotOverflowParsing() {
        // Deeply nested inline emphasis previously overflowed the stack during inline
        // post-processing: mergeChildTextNodes recursed once per nesting level. Parsing must
        // complete without a stack overflow. maxInlineNesting is disabled here (it would
        // otherwise cap nesting depth) since this test is specifically about the text-merging
        // step, not about the nesting limit itself.
        let n = 50_000
        let md = String(repeating: "*", count: n) + "x" + String(repeating: "*", count: n)

        let document = Parser.builder().maxInlineNesting(Int.max).build().parse(md)

        // Confirm the tree really is deeply nested, descending iteratively (no recursion).
        var nesting = 0
        var node: Node? = document
        while node?.firstChild != nil {
            node = node!.firstChild
            nesting += 1
        }
        XCTAssertGreaterThan(nesting, 1000)
    }

    private func firstText(_ n: Node) -> String {
        var node = n
        while !(node is Text) {
            node = node.firstChild!
        }
        return (node as! Text).literal ?? ""
    }

    private func deepestStructuredParagraph(_ document: Node, _ levels: Int) -> Paragraph {
        var node = document.firstChild
        for level in 1...levels {
            XCTAssertTrue(node is ListBlock)
            let listItem = node!.firstChild
            XCTAssertNotNil(listItem)
            if level == levels {
                XCTAssertTrue(listItem!.firstChild is Paragraph)
                return listItem!.firstChild as! Paragraph
            }
            node = listItem!.lastChild
        }
        fatalError("unreachable")
    }

    private func renderText(_ node: Node) -> String {
        MarkdownRenderer.builder().build().render(node).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func alternatingNestedList(_ levels: Int) -> String {
        var indent = 0
        var lines: [String] = []
        for level in 1...levels {
            let ordered = level % 2 == 0
            let marker = ordered ? "1. " : "- "
            lines.append(String(repeating: " ", count: indent) + marker + "level\(level)")
            indent += marker.utf16Count
        }
        return lines.joined(separator: "\n")
    }
}
