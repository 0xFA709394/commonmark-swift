/// Attempt to parse inline HTML.
///
/// 移植自 org.commonmark.internal.inline.HtmlInlineParser
final class HtmlInlineParser: InlineContentParser {

    private static let asciiLetter = AsciiMatcher()
        .including(range: "A", through: "Z")
        .including(range: "a", through: "z")

    // spec: A tag name consists of an ASCII letter followed by zero or more ASCII letters,
    // digits, or hyphens (-).
    private static let tagNameStart = asciiLetter
    private static let tagNameContinue = AsciiMatcher(tagNameStart)
        .including(range: "0", through: "9")
        .including("-")

    // spec: An attribute name consists of an ASCII letter, _, or :, followed by zero or more
    // ASCII letters, digits, _, ., :, or -. (Note: This is the XML specification restricted to
    // ASCII. HTML5 is laxer.)
    private static let attributeStart = AsciiMatcher(asciiLetter).including("_").including(":")
    private static let attributeContinue = AsciiMatcher(attributeStart)
        .including(range: "0", through: "9")
        .including(".")
        .including("-")
    // spec: An unquoted attribute value is a nonempty string of characters not including
    // whitespace, ", ', =, <, >, or `.
    private static let attributeValueEnd = AsciiMatcher(" \t\n\u{B}\u{C}\r\"'=<>`")

    // A scan that ran to the end of the input without finding the terminator it was looking for
    // proves that no later scan in the same inline snippet can find it either (inline parsing only
    // moves forward). Remembering that stops each `<` from scanning the rest of the input again,
    // which would be quadratic for input like `<!--` repeated many times. A parser is created for
    // each inline snippet, so these don't need to be reset.
    private var noProcessingInstructionEnd = false
    private var noCommentEnd = false
    private var noCdataEnd = false
    private var noDeclarationEnd = false

    func parse(_ inlineParserState: InlineParserState) -> ParsedInline? {
        let scanner = inlineParserState.scanner()
        let start = scanner.currentPosition
        // Skip over `<`
        scanner.next()

        var c = scanner.peek()
        if HtmlInlineParser.tagNameStart.matches(c) {
            if HtmlInlineParser.tryOpenTag(scanner) {
                return HtmlInlineParser.htmlInline(start, scanner)
            }
        } else if c == "/" {
            if HtmlInlineParser.tryClosingTag(scanner) {
                return HtmlInlineParser.htmlInline(start, scanner)
            }
        } else if c == "?" {
            if tryProcessingInstruction(scanner) {
                return HtmlInlineParser.htmlInline(start, scanner)
            }
        } else if c == "!" {
            // comment, declaration or CDATA
            scanner.next()
            c = scanner.peek()
            if c == "-" {
                if tryComment(scanner) {
                    return HtmlInlineParser.htmlInline(start, scanner)
                }
            } else if c == "[" {
                if tryCdata(scanner) {
                    return HtmlInlineParser.htmlInline(start, scanner)
                }
            } else if HtmlInlineParser.asciiLetter.matches(c) {
                if tryDeclaration(scanner) {
                    return HtmlInlineParser.htmlInline(start, scanner)
                }
            }
        }

        return nil
    }

    private static func htmlInline(_ start: Position, _ scanner: Scanner) -> ParsedInline? {
        let text = scanner.source(from: start, to: scanner.currentPosition).content
        let node = HtmlInline()
        node.literal = text
        return ParsedInline(node: node, position: scanner.currentPosition)
    }

    private static func tryOpenTag(_ scanner: Scanner) -> Bool {
        // spec: An open tag consists of a < character, a tag name, zero or more attributes,
        // optional whitespace, an optional / character, and a > character.
        scanner.next()
        scanner.match(tagNameContinue)
        var whitespace = scanner.whitespace() >= 1
        // spec: An attribute consists of whitespace, an attribute name, and an optional
        // attribute value specification.
        while whitespace && scanner.match(attributeStart) >= 1 {
            scanner.match(attributeContinue)
            // spec: An attribute value specification consists of optional whitespace, a =
            // character, optional whitespace, and an attribute value.
            whitespace = scanner.whitespace() >= 1
            if scanner.next("=") {
                scanner.whitespace()
                let valueStart = scanner.peek()
                if valueStart == "'" {
                    scanner.next()
                    if scanner.find("'") < 0 {
                        return false
                    }
                    scanner.next()
                } else if valueStart == "\"" {
                    scanner.next()
                    if scanner.find("\"") < 0 {
                        return false
                    }
                    scanner.next()
                } else {
                    if scanner.find(attributeValueEnd) <= 0 {
                        return false
                    }
                }

                // Whitespace is required between attributes
                whitespace = scanner.whitespace() >= 1
            }
        }

        scanner.next("/")
        return scanner.next(">")
    }

    private static func tryClosingTag(_ scanner: Scanner) -> Bool {
        // spec: A closing tag consists of the string </, a tag name, optional whitespace, and
        // the character >.
        scanner.next()
        if scanner.match(tagNameStart) >= 1 {
            scanner.match(tagNameContinue)
            scanner.whitespace()
            return scanner.next(">")
        }
        return false
    }

    private func tryProcessingInstruction(_ scanner: Scanner) -> Bool {
        // spec: A processing instruction consists of the string <?, a string of characters not
        // including the string ?>, and the string ?>.
        if noProcessingInstructionEnd {
            return false
        }
        scanner.next()
        var found = 0
        while true {
            found = scanner.find("?")
            guard found > 0 else { break }
            scanner.next()
            if scanner.next(">") {
                return true
            }
        }
        // The loop also ends when a `?` is found directly at the current position (`found == 0`),
        // which is not the end of the input, so only remember the miss when the scan really did
        // reach the end.
        noProcessingInstructionEnd = found < 0
        return false
    }

    private func tryComment(_ scanner: Scanner) -> Bool {
        // spec: An HTML comment consists of `<!-->`, `<!--->`, or  `<!--`, a string of
        // characters not including the string `-->`, and `-->` (see the HTML spec).

        if noCommentEnd {
            // Both `<!-->` and `<!--->` contain `-->` themselves, so this can't skip a valid
            // short comment either.
            return false
        }

        // Skip first `-`
        scanner.next()
        if !scanner.next("-") {
            return false
        }

        if scanner.next(">") || scanner.next("->") {
            return true
        }

        while scanner.find("-") >= 0 {
            if scanner.next("-->") {
                return true
            } else {
                scanner.next()
            }
        }

        // The loop above only ends when the scan reached the end of the input.
        noCommentEnd = true
        return false
    }

    private func tryCdata(_ scanner: Scanner) -> Bool {
        // spec: A CDATA section consists of the string <![CDATA[, a string of characters not
        // including the string ]]>, and the string ]]>.

        if noCdataEnd {
            return false
        }

        // Skip `[`
        scanner.next()

        if scanner.next("CDATA[") {
            while scanner.find("]") >= 0 {
                if scanner.next("]]>") {
                    return true
                } else {
                    scanner.next()
                }
            }
            // The loop above only ends when the scan reached the end of the input.
            noCdataEnd = true
        }

        return false
    }

    private func tryDeclaration(_ scanner: Scanner) -> Bool {
        // spec: A declaration consists of the string <!, an ASCII letter, zero or more characters
        // not including the character >, and the character >.
        if noDeclarationEnd {
            return false
        }
        scanner.match(HtmlInlineParser.asciiLetter)
        if scanner.whitespace() <= 0 {
            return false
        }
        if scanner.find(">") >= 0 {
            scanner.next()
            return true
        }
        // `find` only returns a negative value when it reached the end of the input.
        noDeclarationEnd = true
        return false
    }

    final class Factory: InlineContentParserFactory {
        var triggerCharacters: Set<Character> { ["<"] }

        func create() -> InlineContentParser {
            HtmlInlineParser()
        }
    }
}
