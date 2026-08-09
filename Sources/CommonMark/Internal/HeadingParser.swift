/// 移植自 org.commonmark.internal.HeadingParser(ATX + Setext 双逻辑)
final class HeadingParser: AbstractBlockParser {

    private let headingBlock = Heading()
    private let content: SourceLines

    init(_ level: Int, _ content: SourceLines) {
        headingBlock.level = level
        self.content = content
    }

    override var block: Heading { headingBlock }

    override func tryContinue(_ parserState: ParserState) -> BlockContinue? {
        // In both ATX and Setext headings, once we have the heading markup, there's nothing more
        // to parse.
        BlockContinue.none()
    }

    override func parseInlines(_ inlineParser: InlineParser) {
        inlineParser.parse(content, headingBlock)
    }

    final class Factory: AbstractBlockParserFactory {
        override func tryStart(_ state: ParserState, _ matchedBlockParser: MatchedBlockParser) -> BlockStart? {
            if state.indent >= Parsing.codeBlockIndent {
                return BlockStart.none()
            }

            let line = state.line
            let nextNonSpace = state.nextNonSpaceIndex
            if line.content.charAt(nextNonSpace) == "#" {
                if let atxHeading = HeadingParser.getAtxHeading(
                    line.substring(nextNonSpace, line.content.utf16Count))
                {
                    return BlockStart.of(atxHeading).atIndex(line.content.utf16Count)
                }
            }

            let setextHeadingLevel = HeadingParser.getSetextHeadingLevel(line.content, nextNonSpace)
            if setextHeadingLevel > 0 {
                let paragraph = matchedBlockParser.paragraphLines
                if !paragraph.isEmpty {
                    return BlockStart.of(HeadingParser(setextHeadingLevel, paragraph))
                        .atIndex(line.content.utf16Count)
                        .replaceParagraphLines(paragraph.getLines().count)
                }
            }

            return BlockStart.none()
        }
    }

    // spec: An ATX heading consists of a string of characters, parsed as inline content, between
    // an opening sequence of 1-6 unescaped # characters and an optional closing sequence of any
    // number of unescaped # characters. The opening sequence of # characters must be followed by
    // a space or by the end of line. The optional closing sequence of #s must be preceded by a
    // space and may be followed by spaces only.
    private static func getAtxHeading(_ line: SourceLine) -> HeadingParser? {
        let scanner = Scanner.of(SourceLines.of(line))
        let level = scanner.matchMultiple("#")

        if level == 0 || level > 6 {
            return nil
        }

        if !scanner.hasNext() {
            // End of line after markers is an empty heading
            return HeadingParser(level, SourceLines.empty())
        }

        let next = scanner.peek()
        if !(next == " " || next == "\t") {
            return nil
        }

        scanner.whitespace()
        let start = scanner.position()
        var end = start
        var hashCanEnd = true

        while scanner.hasNext() {
            let c = scanner.peek()
            switch c {
            case "#":
                if hashCanEnd {
                    scanner.matchMultiple("#")
                    let whitespace = scanner.whitespace()
                    // If there's other characters, the hashes and spaces were part of the heading
                    if scanner.hasNext() {
                        end = scanner.position()
                    }
                    hashCanEnd = whitespace > 0
                } else {
                    scanner.next()
                    end = scanner.position()
                }
            case " ", "\t":
                hashCanEnd = true
                scanner.next()
            default:
                hashCanEnd = false
                scanner.next()
                end = scanner.position()
            }
        }

        let source = scanner.getSource(start, end)
        let content = source.getContent()
        if content.isEmpty {
            return HeadingParser(level, SourceLines.empty())
        }
        return HeadingParser(level, source)
    }

    // spec: A setext heading underline is a sequence of = characters or a sequence of -
    // characters, with no more than 3 spaces indentation and any number of trailing spaces.
    private static func getSetextHeadingLevel(_ line: String, _ index: Int) -> Int {
        switch line.charAt(index) {
        case "=":
            if isSetextHeadingRest(line, index + 1, "=") {
                return 1
            }
        case "-":
            if isSetextHeadingRest(line, index + 1, "-") {
                return 2
            }
        default:
            break
        }
        return 0
    }

    private static func isSetextHeadingRest(_ line: String, _ index: Int, _ marker: Character) -> Bool {
        let afterMarker = Characters.skip(marker, line, index, line.utf16Count)
        let afterSpace = Characters.skipSpaceTab(line, afterMarker, line.utf16Count)
        return afterSpace >= line.utf16Count
    }
}
