/// 移植自 org.commonmark.internal.BlockQuoteParser
final class BlockQuoteParser: AbstractBlockParser {

    private let blockQuoteBlock = BlockQuote()

    override var isContainer: Bool { true }

    override func canContain(_ childBlock: Block) -> Bool { true }

    override var block: BlockQuote { blockQuoteBlock }

    override func tryContinue(_ parserState: ParserState) -> BlockContinue? {
        let nextNonSpace = parserState.nextNonSpaceIndex
        if BlockQuoteParser.isMarker(parserState, nextNonSpace) {
            var newColumn = parserState.column + parserState.indent + 1
            // optional following space or tab
            if Characters.isSpaceOrTab(parserState.line.content, nextNonSpace + 1) {
                newColumn += 1
            }
            return BlockContinue.atColumn(newColumn)
        } else {
            return BlockContinue.none()
        }
    }

    private static func isMarker(_ state: ParserState, _ index: Int) -> Bool {
        let line = state.line.content
        return state.indent < Parsing.codeBlockIndent
            && index < line.utf16Count
            && line.charAt(index) == ">"
    }

    final class Factory: AbstractBlockParserFactory {
        override func tryStart(_ state: ParserState, _ matchedBlockParser: MatchedBlockParser) -> BlockStart? {
            let nextNonSpace = state.nextNonSpaceIndex
            if BlockQuoteParser.isMarker(state, nextNonSpace) {
                var newColumn = state.column + state.indent + 1
                // optional following space or tab
                if Characters.isSpaceOrTab(state.line.content, nextNonSpace + 1) {
                    newColumn += 1
                }
                return BlockStart.of(BlockQuoteParser()).atColumn(newColumn)
            } else {
                return BlockStart.none()
            }
        }
    }
}
