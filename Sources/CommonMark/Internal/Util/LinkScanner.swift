import Foundation

/// 移植自 org.commonmark.internal.util.LinkScanner
enum LinkScanner {

    /// Attempt to scan the contents of a link label (inside the brackets), stopping after the
    /// content or returning false. The stopped position can be either the closing `]`, or the
    /// end of the line if the label continues on the next line.
    static func scanLinkLabelContent(_ scanner: Scanner) -> Bool {
        while scanner.hasNext() {
            switch scanner.peek() {
            case "\\":
                scanner.next()
                if isEscapable(scanner.peek()) {
                    scanner.next()
                }
            case "]":
                return true
            case "[":
                // spec: Unescaped square bracket characters are not allowed inside the opening
                // and closing square brackets of link labels.
                return false
            default:
                scanner.next()
            }
        }
        return true
    }

    /// Attempt to scan a link destination, stopping after the destination or returning false.
    static func scanLinkDestination(_ scanner: Scanner) -> Bool {
        if !scanner.hasNext() {
            return false
        }

        if scanner.next("<") {
            while scanner.hasNext() {
                switch scanner.peek() {
                case "\\":
                    scanner.next()
                    if isEscapable(scanner.peek()) {
                        scanner.next()
                    }
                case "\n", "<":
                    return false
                case ">":
                    scanner.next()
                    return true
                default:
                    scanner.next()
                }
            }
            return false
        } else {
            return scanLinkDestinationWithBalancedParens(scanner)
        }
    }

    static func scanLinkTitle(_ scanner: Scanner) -> Bool {
        if !scanner.hasNext() {
            return false
        }

        let endDelimiter: Character
        switch scanner.peek() {
        case "\"":
            endDelimiter = "\""
        case "'":
            endDelimiter = "'"
        case "(":
            endDelimiter = ")"
        default:
            return false
        }
        scanner.next()

        if !scanLinkTitleContent(scanner, endDelimiter) {
            return false
        }
        if !scanner.hasNext() {
            return false
        }
        scanner.next()
        return true
    }

    static func scanLinkTitleContent(_ scanner: Scanner, _ endDelimiter: Character) -> Bool {
        while scanner.hasNext() {
            let c = scanner.peek()
            if c == "\\" {
                scanner.next()
                if isEscapable(scanner.peek()) {
                    scanner.next()
                }
            } else if c == endDelimiter {
                return true
            } else if endDelimiter == ")" && c == "(" {
                // unescaped '(' in title within parens is invalid
                return false
            } else {
                scanner.next()
            }
        }
        return true
    }

    // spec: a nonempty sequence of characters that does not start with <, does not include ASCII
    // space or control characters, and includes parentheses only if (a) they are backslash-escaped
    // or (b) they are part of a balanced pair of unescaped parentheses
    private static func scanLinkDestinationWithBalancedParens(_ scanner: Scanner) -> Bool {
        var parens = 0
        var empty = true
        while scanner.hasNext() {
            let c = scanner.peek()
            switch c {
            case " ":
                return !empty
            case "\\":
                scanner.next()
                if isEscapable(scanner.peek()) {
                    scanner.next()
                }
            case "(":
                parens += 1
                // Limit to 32 nested parens for pathological cases
                if parens > 32 {
                    return false
                }
                scanner.next()
            case ")":
                if parens == 0 {
                    return true
                } else {
                    parens -= 1
                }
                scanner.next()
            default:
                // or control character
                if isISOControl(c) {
                    return !empty
                }
                scanner.next()
            }
            empty = false
        }
        return true
    }

    /// 等价 Java `Character.isISOControl`:U+0000-U+001F 与 U+007F-U+009F(即 Unicode Cc 类别)
    private static func isISOControl(_ c: Character) -> Bool {
        guard let scalar = c.unicodeScalars.first, c.unicodeScalars.count == 1 else { return false }
        return scalar.properties.generalCategory == .control
    }

    private static func isEscapable(_ c: Character) -> Bool {
        switch c {
        case "!", "\"", "#", "$", "%", "&", "'", "(", ")", "*", "+", ",", "-", ".", "/", ":", ";",
            "<", "=", ">", "?", "@", "[", "\\", "]", "^", "_", "`", "{", "|", "}", "~":
            return true
        default:
            return false
        }
    }
}
