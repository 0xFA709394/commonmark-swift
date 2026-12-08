/// Parser for link reference definitions at the beginning of a paragraph.
///
/// See [Link reference definitions](https://spec.commonmark.org/0.31.2/#link-reference-definitions)
///
/// 移植自 org.commonmark.internal.LinkReferenceDefinitionParser
final class LinkReferenceDefinitionParser {

    enum State {
        // Looking for the start of a definition, i.e. `[`
        case startDefinition
        // Parsing the label, i.e. `foo` within `[foo]`
        case label
        // Parsing the destination, i.e. `/url` in `[foo]: /url`
        case destination
        // Looking for the start of a title, i.e. the first `"` in `[foo]: /url "title"`
        case startTitle
        // Parsing the content of the title, i.e. `title` in `[foo]: /url "title"`
        case title
        // End state, no matter what kind of lines we add, they won't be references
        case paragraph
    }

    private(set) var state = State.startDefinition

    private var paragraphLines: [SourceLine] = []
    private var definitions: [LinkReferenceDefinition] = []
    private var sourceSpans: [SourceSpan] = []

    private var label: String?
    private var destination: String?
    private var titleDelimiter: Character = "\0"
    private var title: String?
    private var referenceValid = false

    func parse(_ line: SourceLine) {
        paragraphLines.append(line)
        if state == .paragraph {
            // We're in a paragraph now. Link reference definitions can only appear at the
            // beginning, so once we're in a paragraph, there's no going back.
            return
        }

        let scanner = Scanner(lines: SourceLines(line))
        while scanner.hasNext() {
            let success: Bool
            switch state {
            case .startDefinition:
                success = startDefinition(scanner)
            case .label:
                success = self.label(scanner)
            case .destination:
                success = self.destination(scanner)
            case .startTitle:
                success = startTitle(scanner)
            case .title:
                success = self.title(scanner)
            case .paragraph:
                preconditionFailure("Unknown parsing state: \(state)")
            }
            // Parsing failed, which means we fall back to treating text as a paragraph.
            if !success {
                state = .paragraph
                // If parsing of the title part failed, we still have a valid reference that we
                // can add, and we need to do it before the source span for this line is added.
                finishReference()
                return
            }
        }
    }

    func appendSourceSpan(_ sourceSpan: SourceSpan) {
        sourceSpans.append(sourceSpan)
    }

    /// the lines that are normal paragraph content, without newlines
    func getParagraphLines() -> SourceLines {
        SourceLines(paragraphLines)
    }

    func getParagraphSourceSpans() -> [SourceSpan] {
        sourceSpans
    }

    func getDefinitions() -> [LinkReferenceDefinition] {
        finishReference()
        return definitions
    }

    func removeLines(_ lines: Int) -> [SourceSpan] {
        let start = max(sourceSpans.count - lines, 0)
        let removedSpans = Array(sourceSpans[start..<sourceSpans.count])
        LinkReferenceDefinitionParser.removeLast(lines, &paragraphLines)
        LinkReferenceDefinitionParser.removeLast(lines, &sourceSpans)
        return removedSpans
    }

    private func startDefinition(_ scanner: Scanner) -> Bool {
        // Finish any outstanding references now. We don't do this earlier because we need
        // addSourceSpan to have been called before we do it.
        finishReference()

        scanner.whitespace()
        if !scanner.next("[") {
            return false
        }

        state = .label
        label = ""

        if !scanner.hasNext() {
            label!.append("\n")
        }
        return true
    }

    private func label(_ scanner: Scanner) -> Bool {
        let start = scanner.currentPosition
        if !LinkScanner.scanLinkLabelContent(scanner) {
            return false
        }

        label!.append(scanner.source(from: start, to: scanner.currentPosition).content)

        if !scanner.hasNext() {
            // label might continue on next line
            label!.append("\n")
            return true
        } else if scanner.next("]") {
            // end of label
            if !scanner.next(":") {
                return false
            }

            // spec: A link label can have at most 999 characters inside the square brackets.
            if label!.utf16Count > 999 {
                return false
            }

            let normalizedLabel = Escaping.normalizeLabelContent(label!)
            if normalizedLabel.isEmpty {
                return false
            }

            state = .destination

            scanner.whitespace()
            return true
        } else {
            return false
        }
    }

    private func destination(_ scanner: Scanner) -> Bool {
        scanner.whitespace()
        let start = scanner.currentPosition
        if !LinkScanner.scanLinkDestination(scanner) {
            return false
        }

        let rawDestination = scanner.source(from: start, to: scanner.currentPosition).content
        destination =
            rawDestination.hasPrefix("<")
            ? rawDestination.utf16Substring(from: 1, to: rawDestination.utf16Count - 1)
            : rawDestination

        let whitespace = scanner.whitespace()
        if !scanner.hasNext() {
            // Destination was at end of line, so this is a valid reference for sure (and maybe a
            // title). If not at end of line, wait for title to be valid first.
            referenceValid = true
            paragraphLines.removeAll()
        } else if whitespace == 0 {
            // spec: The title must be separated from the link destination by whitespace
            return false
        }

        state = .startTitle
        return true
    }

    private func startTitle(_ scanner: Scanner) -> Bool {
        scanner.whitespace()
        if !scanner.hasNext() {
            state = .startDefinition
            return true
        }

        titleDelimiter = "\0"
        let c = scanner.peek()
        switch c {
        case "\"", "'":
            titleDelimiter = c
        case "(":
            titleDelimiter = ")"
        default:
            break
        }

        if titleDelimiter != "\0" {
            state = .title
            title = ""
            scanner.next()
            if !scanner.hasNext() {
                title!.append("\n")
            }
        } else {
            // There might be another reference instead, try that for the same character.
            state = .startDefinition
        }
        return true
    }

    private func title(_ scanner: Scanner) -> Bool {
        let start = scanner.currentPosition
        if !LinkScanner.scanLinkTitleContent(scanner, titleDelimiter) {
            // Invalid title, stop. Title collected so far must not be used.
            title = nil
            return false
        }

        title!.append(scanner.source(from: start, to: scanner.currentPosition).content)

        if !scanner.hasNext() {
            // Title ran until the end of line, so continue on next line (until we find the
            // delimiter)
            title!.append("\n")
            return true
        }

        // Skip delimiter character
        scanner.next()
        scanner.whitespace()
        if scanner.hasNext() {
            // spec: No further non-whitespace characters may occur on the line.
            // Title collected so far must not be used.
            title = nil
            return false
        }
        referenceValid = true
        paragraphLines.removeAll()

        // See if there's another definition.
        state = .startDefinition
        return true
    }

    private func finishReference() {
        if !referenceValid {
            return
        }

        let d = Escaping.unescapeString(destination!)
        let t = title != nil ? Escaping.unescapeString(title!) : nil
        let definition = LinkReferenceDefinition(label, d, t)
        definition.sourceSpans = sourceSpans
        sourceSpans.removeAll()
        definitions.append(definition)

        label = nil
        referenceValid = false
        destination = nil
        title = nil
    }

    private static func removeLast<T>(_ n: Int, _ list: inout [T]) {
        if n >= list.count {
            list.removeAll()
        } else {
            for _ in 0..<n {
                list.removeLast()
            }
        }
    }
}
