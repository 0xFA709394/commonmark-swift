import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/test/BlockParserFactoryTest.java
final class BlockParserFactoryTests: XCTestCase {

    private final class DashBlock: CustomBlock {}

    private final class DashBlockParser: AbstractBlockParser {

        private let dash = DashBlock()

        override var block: Block { dash }

        override func tryContinue(_ parserState: ParserState) -> BlockContinue? {
            BlockContinue.none()
        }

        final class Factory: AbstractBlockParserFactory {
            override func tryStart(_ state: ParserState, _ matchedBlockParser: MatchedBlockParser) -> BlockStart? {
                if state.line.content == "---" {
                    return BlockStart.of(DashBlockParser())
                }
                return BlockStart.none()
            }
        }
    }

    func testCustomBlockParserFactory() {
        let parser =
            Parser.builder().customBlockParserFactory(DashBlockParser.Factory()).build()

        // The dashes would normally be a ThematicBreak
        let doc = parser.parse("hey\n\n---\n")

        XCTAssertTrue(doc.firstChild is Paragraph)
        XCTAssertEqual((doc.firstChild!.firstChild as! Text).literal, "hey")
        XCTAssertTrue(doc.lastChild is DashBlock)
    }

    private final class StarHeading: CustomBlock {}

    private final class StarHeadingBlockParser: AbstractBlockParser {

        private let content: SourceLines
        private let heading = StarHeading()

        init(_ content: SourceLines) {
            self.content = content
        }

        override var block: Block { heading }

        override func tryContinue(_ parserState: ParserState) -> BlockContinue? {
            BlockContinue.none()
        }

        override func parseInlines(_ inlineParser: InlineParser) {
            inlineParser.parse(content, heading)
        }

        final class Factory: AbstractBlockParserFactory {
            override func tryStart(_ state: ParserState, _ matchedBlockParser: MatchedBlockParser) -> BlockStart? {
                let lines = matchedBlockParser.paragraphLines
                if state.line.content.hasPrefix("***") {
                    return BlockStart.of(StarHeadingBlockParser(lines))
                        .replacingActiveBlockParser()
                } else {
                    return BlockStart.none()
                }
            }
        }
    }

    func testReplaceActiveBlockParser() {
        let parser =
            Parser.builder()
            .customBlockParserFactory(StarHeadingBlockParser.Factory())
            .includeSourceSpans(.blocksAndInlines)
            .build()

        let doc = parser.parse("a\nbc\n***\n")

        let heading = doc.firstChild
        XCTAssertTrue(heading is StarHeading)
        XCTAssertNil(heading!.next)
        let a = heading!.firstChild
        XCTAssertTrue(a is Text)
        XCTAssertEqual((a as! Text).literal, "a")
        let bc = a!.next!.next
        XCTAssertTrue(bc is Text)
        XCTAssertEqual((bc as! Text).literal, "bc")
        XCTAssertNil(bc!.next)

        XCTAssertEqual(
            heading!.sourceSpans,
            [
                SourceSpan.of(0, 0, 0, 1),
                SourceSpan.of(1, 0, 2, 2),
                SourceSpan.of(2, 0, 5, 3),
            ])
        XCTAssertEqual(a!.sourceSpans, [SourceSpan.of(0, 0, 0, 1)])
        XCTAssertEqual(bc!.sourceSpans, [SourceSpan.of(1, 0, 2, 2)])
    }
}
