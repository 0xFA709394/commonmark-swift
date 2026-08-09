/// Attempts to parse an HTML entity or numeric character reference.
///
/// 移植自 org.commonmark.internal.inline.EntityInlineParser
final class EntityInlineParser: InlineContentParser {

    private static let hex =
        AsciiMatcher.builder().range("0", "9").range("A", "F").range("a", "f").build()
    private static let dec = AsciiMatcher.builder().range("0", "9").build()
    private static let entityStart =
        AsciiMatcher.builder().range("A", "Z").range("a", "z").build()
    private static let entityContinue =
        entityStart.newBuilder().range("0", "9").build()

    func tryParse(_ inlineParserState: InlineParserState) -> ParsedInline? {
        let scanner = inlineParserState.scanner()
        let start = scanner.position()
        // Skip `&`
        scanner.next()

        let c = scanner.peek()
        if c == "#" {
            // Numeric
            scanner.next()
            if scanner.next("x") || scanner.next("X") {
                let digits = scanner.match(EntityInlineParser.hex)
                if 1 <= digits && digits <= 6 && scanner.next(";") {
                    return entity(scanner, start)
                }
            } else {
                let digits = scanner.match(EntityInlineParser.dec)
                if 1 <= digits && digits <= 7 && scanner.next(";") {
                    return entity(scanner, start)
                }
            }
        } else if EntityInlineParser.entityStart.matches(c) {
            scanner.match(EntityInlineParser.entityContinue)
            if scanner.next(";") {
                return entity(scanner, start)
            }
        }

        return ParsedInline.none()
    }

    private func entity(_ scanner: Scanner, _ start: Position) -> ParsedInline? {
        let text = scanner.getSource(start, scanner.position()).getContent()
        return ParsedInline.of(Text(Html5Entities.entityToString(text)), scanner.position())
    }

    final class Factory: InlineContentParserFactory {
        var triggerCharacters: Set<Character> { ["&"] }

        func create() -> InlineContentParser {
            EntityInlineParser()
        }
    }
}
