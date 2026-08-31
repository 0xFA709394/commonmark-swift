import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/test/BlockParserFactoryTest.java
final class BlockParserFactoryTests: XCTestCase {

    private final class DashBlock: CustomBlock {}

    private final class DashBlockParser: AbstractBlockParser {

        private let dash = DashBlock()

        override var block: Block { dash }

        override func continueParsing(_ parserState: ParserState) -> BlockContinue? {
            nil
        }

        final class Factory: AbstractBlockParserFactory {
            override func start(_ state: ParserState, matched matchedBlockParser: MatchedBlockParser) -> BlockStart? {
                if state.line.content == "---" {
                    return BlockStart(DashBlockParser())
                }
                return nil
            }
        }
    }

    func testCustomBlockParserFactory() {
        let parser =
            Parser { $0.customBlockParserFactories = [DashBlockParser.Factory()] }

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

        override func continueParsing(_ parserState: ParserState) -> BlockContinue? {
            nil
        }

        override func parseInlines(_ inlineParser: InlineParser) {
            inlineParser.parse(content, heading)
        }

        final class Factory: AbstractBlockParserFactory {
            override func start(_ state: ParserState, matched matchedBlockParser: MatchedBlockParser) -> BlockStart? {
                let lines = matchedBlockParser.paragraphLines
                if state.line.content.hasPrefix("***") {
                    return BlockStart(StarHeadingBlockParser(lines))
                        .replacingActiveBlockParser()
                } else {
                    return nil
                }
            }
        }
    }

    func testReplaceActiveBlockParser() {
        let parser =
            Parser {
                $0.customBlockParserFactories = [StarHeadingBlockParser.Factory()]
                $0.includeSourceSpans = .blocksAndInlines
            }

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
                SourceSpan(lineIndex: 0, columnIndex: 0, inputIndex: 0, length: 1),
                SourceSpan(lineIndex: 1, columnIndex: 0, inputIndex: 2, length: 2),
                SourceSpan(lineIndex: 2, columnIndex: 0, inputIndex: 5, length: 3),
            ])
        XCTAssertEqual(a!.sourceSpans, [SourceSpan(lineIndex: 0, columnIndex: 0, inputIndex: 0, length: 1)])
        XCTAssertEqual(bc!.sourceSpans, [SourceSpan(lineIndex: 1, columnIndex: 0, inputIndex: 2, length: 2)])
    }
}
