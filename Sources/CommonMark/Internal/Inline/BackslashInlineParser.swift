import Foundation

/// Parse a backslash-escaped special character, adding either the escaped character, a hard line
/// break (if the backslash is followed by a newline), or a literal backslash to the block's
/// children.
///
/// 移植自 org.commonmark.internal.inline.BackslashInlineParser
final class BackslashInlineParser: InlineContentParser {

    /// Java: Pattern.compile('^' + Escaping.ESCAPABLE)
    private static let escapable = try! NSRegularExpression(pattern: "^" + Escaping.escapable)

    func tryParse(_ inlineParserState: InlineParserState) -> ParsedInline? {
        let scanner = inlineParserState.scanner()
        // Backslash
        scanner.next()

        let next = scanner.peek()
        if next == "\n" {
            scanner.next()
            return ParsedInline.of(HardLineBreak(), scanner.position())
        } else {
            // Java: ESCAPABLE.matcher(String.valueOf(next)).matches()
            let nextString = String(next)
            let range = NSRange(location: 0, length: nextString.utf16Count)
            if let match = BackslashInlineParser.escapable.firstMatch(in: nextString, range: range),
                match.range.length == nextString.utf16Count
            {
                scanner.next()
                return ParsedInline.of(Text(nextString), scanner.position())
            } else {
                return ParsedInline.of(Text("\\"), scanner.position())
            }
        }
    }

    final class Factory: InlineContentParserFactory {
        var triggerCharacters: Set<Character> { ["\\"] }

        func create() -> InlineContentParser {
            BackslashInlineParser()
        }
    }
}
