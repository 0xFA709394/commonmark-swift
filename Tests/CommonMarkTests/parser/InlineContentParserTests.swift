import XCTest
@testable import CommonMark

/// 移植自 commonmark/src/test/java/org/commonmark/parser/InlineContentParserTest.java
final class InlineContentParserTests: XCTestCase {

    func testCustomInlineContentParser() {
        let parser =
            Parser {
                $0.customInlineContentParserFactories = [DollarInlineParser.Factory()]
            }
        let doc = parser.parse("Test: $hey *there*$ $you$\n\n# Heading $heading$\n")
        let inline1: DollarInline = Nodes.find(doc, DollarInline.self)
        XCTAssertEqual(inline1.literal, "hey *there*")

        let inline2 = doc.firstChild!.lastChild as! DollarInline
        XCTAssertEqual(inline2.literal, "you")

        let heading: Heading = Nodes.find(doc, Heading.self)
        let inline3 = heading.lastChild as! DollarInline
        XCTAssertEqual(inline3.literal, "heading")

        // Parser is created for each inline snippet, which is why the index resets for the
        // second snippet.
        XCTAssertEqual(inline1.index, 0)
        XCTAssertEqual(inline2.index, 1)
        XCTAssertEqual(inline3.index, 0)
    }

    func testBangInlineContentParser() {
        // See if using ! for a custom inline content parser works.
        // ![] is used for images, but if it's not followed by a [, it should be possible to
        // parse it differently.
        let parser =
            Parser {
                $0.customInlineContentParserFactories = [BangInlineParser.Factory()]
            }
        let doc = parser.parse("![image](url) !notimage")
        let image: Image = Nodes.find(doc, Image.self)
        XCTAssertEqual(image.destination, "url")
        XCTAssertEqual((image.next as! Text).literal, " ")
        XCTAssertTrue(image.next!.next is BangInline)
        XCTAssertEqual((image.next!.next!.next as! Text).literal, "notimage")
    }

    private final class DollarInline: CustomNode {
        let literal: String
        let index: Int

        init(_ literal: String, _ index: Int) {
            self.literal = literal
            self.index = index
        }
    }

    private final class DollarInlineParser: InlineContentParser {

        private var index = 0

        func parse(_ inlineParserState: InlineParserState) -> ParsedInline? {
            let scanner = inlineParserState.scanner()
            scanner.next()
            let pos = scanner.currentPosition

            let end = scanner.find("$")
            if end == -1 {
                return ParsedInline.none()
            }
            let content = scanner.source(from: pos, to: scanner.currentPosition).content
            scanner.next()
            defer { index += 1 }
            return ParsedInline(node: DollarInline(content, index), position: scanner.currentPosition)
        }

        final class Factory: InlineContentParserFactory {
            var triggerCharacters: Set<Character> { ["$"] }

            func create() -> InlineContentParser {
                DollarInlineParser()
            }
        }
    }

    private final class BangInline: CustomNode {}

    private final class BangInlineParser: InlineContentParser {

        func parse(_ inlineParserState: InlineParserState) -> ParsedInline? {
            let scanner = inlineParserState.scanner()
            scanner.next()
            return ParsedInline(node: BangInline(), position: scanner.currentPosition)
        }

        final class Factory: InlineContentParserFactory {
            var triggerCharacters: Set<Character> { ["!"] }

            func create() -> InlineContentParser {
                BangInlineParser()
            }
        }
    }
}
