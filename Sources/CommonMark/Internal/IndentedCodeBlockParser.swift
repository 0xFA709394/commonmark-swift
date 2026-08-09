/// 移植自 org.commonmark.internal.IndentedCodeBlockParser
final class IndentedCodeBlockParser: AbstractBlockParser {

    private let indentedCodeBlock = IndentedCodeBlock()
    private var lines: [String] = []

    override var block: IndentedCodeBlock { indentedCodeBlock }

    override func tryContinue(_ parserState: ParserState) -> BlockContinue? {
        if parserState.indent >= Parsing.codeBlockIndent {
            return BlockContinue.atColumn(parserState.column + Parsing.codeBlockIndent)
        } else if parserState.isBlank {
            return BlockContinue.atIndex(parserState.nextNonSpaceIndex)
        } else {
            return BlockContinue.none()
        }
    }

    override func addLine(_ line: SourceLine) {
        lines.append(line.content)
    }

    override func closeBlock() {
        var lastNonBlank = lines.count - 1
        while lastNonBlank >= 0 {
            if !Characters.isBlank(lines[lastNonBlank]) {
                break
            }
            lastNonBlank -= 1
        }

        var sb = ""
        for i in 0..<(lastNonBlank + 1) {
            sb.append(lines[i])
            sb.append("\n")
        }

        indentedCodeBlock.literal = sb
    }

    final class Factory: AbstractBlockParserFactory {
        override func tryStart(_ state: ParserState, _ matchedBlockParser: MatchedBlockParser) -> BlockStart? {
            // An indented code block cannot interrupt a paragraph.
            if state.indent >= Parsing.codeBlockIndent
                && !state.isBlank
                && !(state.activeBlockParser.block is Paragraph)
            {
                return BlockStart.of(IndentedCodeBlockParser())
                    .atColumn(state.column + Parsing.codeBlockIndent)
            } else {
                return BlockStart.none()
            }
        }
    }
}
