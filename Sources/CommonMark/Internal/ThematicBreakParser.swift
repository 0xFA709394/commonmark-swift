/// 移植自 org.commonmark.internal.ThematicBreakParser
final class ThematicBreakParser: AbstractBlockParser {

    private let thematicBreakBlock = ThematicBreak()

    init(_ literal: String) {
        thematicBreakBlock.literal = literal
    }

    override var block: ThematicBreak { thematicBreakBlock }

    override func tryContinue(_ parserState: ParserState) -> BlockContinue? {
        // a horizontal rule can never contain > 1 line, so fail to match
        BlockContinue.none()
    }

    final class Factory: AbstractBlockParserFactory {
        override func tryStart(_ state: ParserState, _ matchedBlockParser: MatchedBlockParser) -> BlockStart? {
            if state.indent >= 4 {
                return BlockStart.none()
            }
            let nextNonSpace = state.nextNonSpaceIndex
            let line = state.line.content
            if ThematicBreakParser.isThematicBreak(line, nextNonSpace) {
                let literal = line.utf16Substring(from: state.index, to: line.utf16Count)
                return BlockStart.of(ThematicBreakParser(literal)).atIndex(line.utf16Count)
            } else {
                return BlockStart.none()
            }
        }
    }

    // spec: A line consisting of 0-3 spaces of indentation, followed by a sequence of three or
    // more matching -, _, or * characters, each followed optionally by any number of spaces,
    // forms a thematic break.
    private static func isThematicBreak(_ line: String, _ index: Int) -> Bool {
        var dashes = 0
        var underscores = 0
        var asterisks = 0
        let length = line.utf16Count
        for i in index..<length {
            switch line.charAt(i) {
            case "-":
                dashes += 1
            case "_":
                underscores += 1
            case "*":
                asterisks += 1
            case " ", "\t":
                // Allowed, even between markers
                break
            default:
                return false
            }
        }

        return (dashes >= 3 && underscores == 0 && asterisks == 0)
            || (underscores >= 3 && dashes == 0 && asterisks == 0)
            || (asterisks >= 3 && dashes == 0 && underscores == 0)
    }
}
