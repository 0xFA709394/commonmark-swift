/// Attempt to parse backticks, returning either a backtick code span or a literal sequence of
/// backticks.
///
/// 移植自 org.commonmark.internal.inline.BackticksInlineParser
final class BackticksInlineParser: InlineContentParser {

    // Keep track of positions of backtick runs to avoid repeated scanning with pathological inputs
    private var backtickPositions: [Int: Position] = [:]
    private var scannedToEnd = false

    func parse(_ inlineParserState: InlineParserState) -> ParsedInline? {
        let scanner = inlineParserState.scanner()
        let start = scanner.currentPosition
        let openingLength = scanner.matchMultiple("`")
        let afterOpening = scanner.currentPosition

        if scannedToEnd {
            let potentialCloser = backtickPositions[openingLength]
            if potentialCloser == nil || potentialCloser! <= start {
                // We have already scanned the whole input before and know there's no matching
                // closer, so no need to scan again; this is plain text.
                let text = Text(scanner.source(from: start, to: afterOpening).content)
                return ParsedInline(node: text, position: afterOpening)
            }
        }

        while scanner.find("`") > 0 {
            let beforeClosing = scanner.currentPosition
            let length = scanner.matchMultiple("`")
            // Keep track of last position of backticks run of this length
            backtickPositions[length] = beforeClosing
            if length == openingLength {
                let node = Code()

                var content = scanner.source(from: afterOpening, to: beforeClosing).content
                content = content.replacingOccurrences(of: "\n", with: " ")

                // spec: If the resulting string both begins and ends with a space character, but
                // does not consist entirely of space characters, a single space character is
                // removed from the front and back.
                if content.utf16Count >= 3
                    && content.charAt(0) == " "
                    && content.charAt(content.utf16Count - 1) == " "
                    && content.hasNonSpace
                {
                    content = content.utf16Substring(from: 1, to: content.utf16Count - 1)
                }

                node.literal = content
                return ParsedInline(node: node, position: scanner.currentPosition)
            }
        }

        // Once we've scanned through the whole input, we have positions of any potential closing
        // backticks (of any length).
        scannedToEnd = true

        // If we got here, we didn't find a matching closing backtick sequence.
        let text = Text(scanner.source(from: start, to: afterOpening).content)
        return ParsedInline(node: text, position: afterOpening)
    }

    final class Factory: InlineContentParserFactory {
        var triggerCharacters: Set<Character> { ["`"] }

        func create() -> InlineContentParser {
            BackticksInlineParser()
        }
    }
}
