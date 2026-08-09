/// 移植自 org.commonmark.internal.FencedCodeBlockParser
final class FencedCodeBlockParser: AbstractBlockParser {

    private let fencedCodeBlock = FencedCodeBlock()
    private let fenceChar: Character
    private let openingFenceLength: Int

    private var firstLine: String?
    private var otherLines = ""

    init(_ fenceChar: Character, _ fenceLength: Int, _ fenceIndent: Int) {
        self.fenceChar = fenceChar
        self.openingFenceLength = fenceLength
        fencedCodeBlock.fenceCharacter = String(fenceChar)
        fencedCodeBlock.openingFenceLength = fenceLength
        fencedCodeBlock.fenceIndent = fenceIndent
    }

    override var block: FencedCodeBlock { fencedCodeBlock }

    override func tryContinue(_ parserState: ParserState) -> BlockContinue? {
        let nextNonSpace = parserState.nextNonSpaceIndex
        var newIndex = parserState.index
        let line = parserState.line.content
        if parserState.indent < Parsing.codeBlockIndent
            && nextNonSpace < line.utf16Count
            && tryClosing(line, nextNonSpace)
        {
            // closing fence - we're at end of line, so we can finalize now
            return BlockContinue.finished()
        } else {
            // skip optional spaces of fence indent
            var i = fencedCodeBlock.fenceIndent
            let length = line.utf16Count
            while i > 0 && newIndex < length && line.charAt(newIndex) == " " {
                newIndex += 1
                i -= 1
            }
        }
        return BlockContinue.atIndex(newIndex)
    }

    override func addLine(_ line: SourceLine) {
        if firstLine == nil {
            firstLine = line.content
        } else {
            otherLines.append(line.content)
            otherLines.append("\n")
        }
    }

    override func closeBlock() {
        // first line becomes info string
        fencedCodeBlock.info = Escaping.unescapeString(Escaping.trim(firstLine ?? ""))
        fencedCodeBlock.literal = otherLines
    }

    final class Factory: AbstractBlockParserFactory {
        override func tryStart(_ state: ParserState, _ matchedBlockParser: MatchedBlockParser) -> BlockStart? {
            let indent = state.indent
            if indent >= Parsing.codeBlockIndent {
                return BlockStart.none()
            }

            let nextNonSpace = state.nextNonSpaceIndex
            if let blockParser = checkOpener(state.line.content, nextNonSpace, indent) {
                return BlockStart.of(blockParser)
                    .atIndex(nextNonSpace + blockParser.block.openingFenceLength!)
            } else {
                return BlockStart.none()
            }
        }
    }

    // spec: A code fence is a sequence of at least three consecutive backtick characters (`) or
    // tildes (~). (Tildes and backticks cannot be mixed.)
    private static func checkOpener(_ line: String, _ index: Int, _ indent: Int) -> FencedCodeBlockParser? {
        var backticks = 0
        var tildes = 0
        let length = line.utf16Count
        var i = index
        loop: while i < length {
            switch line.charAt(i) {
            case "`":
                backticks += 1
            case "~":
                tildes += 1
            default:
                break loop
            }
            i += 1
        }
        if backticks >= 3 && tildes == 0 {
            // spec: If the info string comes after a backtick fence, it may not contain any
            // backtick characters.
            if Characters.find("`", line, index + backticks) != -1 {
                return nil
            }
            return FencedCodeBlockParser("`", backticks, indent)
        } else if tildes >= 3 && backticks == 0 {
            // spec: Info strings for tilde code blocks can contain backticks and tildes
            return FencedCodeBlockParser("~", tildes, indent)
        } else {
            return nil
        }
    }

    // spec: The content of the code block consists of all subsequent lines, until a closing code
    // fence of the same type as the code block began with (backticks or tildes), and with at
    // least as many backticks or tildes as the opening code fence.
    private func tryClosing(_ line: String, _ index: Int) -> Bool {
        let fences = Characters.skip(fenceChar, line, index, line.utf16Count) - index
        if fences < openingFenceLength {
            return false
        }
        // spec: The closing code fence [...] may be followed only by spaces, which are ignored.
        let after = Characters.skipSpaceTab(line, index + fences, line.utf16Count)
        if after == line.utf16Count {
            fencedCodeBlock.closingFenceLength = fences
            return true
        }
        return false
    }
}
