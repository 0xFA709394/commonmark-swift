/// Attempts to parse an HTML entity or numeric character reference.
///
/// 移植自 org.commonmark.internal.inline.EntityInlineParser
final class EntityInlineParser: InlineContentParser {

    private static let hex = AsciiMatcher()
        .including(range: "0", through: "9")
        .including(range: "A", through: "F")
        .including(range: "a", through: "f")
    private static let dec = AsciiMatcher().including(range: "0", through: "9")
    private static let entityStart = AsciiMatcher()
        .including(range: "A", through: "Z")
        .including(range: "a", through: "z")
    private static let entityContinue = AsciiMatcher(entityStart).including(range: "0", through: "9")

    func parse(_ inlineParserState: InlineParserState) -> ParsedInline? {
        let scanner = inlineParserState.scanner()
        let start = scanner.currentPosition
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

        return nil
    }

    private func entity(_ scanner: Scanner, _ start: Position) -> ParsedInline? {
        let text = scanner.source(from: start, to: scanner.currentPosition).content
        return ParsedInline(node: Text(Html5Entities.entityToString(text)), position: scanner.currentPosition)
    }

    final class Factory: InlineContentParserFactory {
        var triggerCharacters: Set<Character> { ["&"] }

        func create() -> InlineContentParser {
            EntityInlineParser()
        }
    }
}
