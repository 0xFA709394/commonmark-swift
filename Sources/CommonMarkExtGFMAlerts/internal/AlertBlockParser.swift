#if !COCOAPODS
import CommonMark
#endif
import Foundation

/// 移植自 org.commonmark.ext.gfm.alerts.internal.AlertBlockParser
final class AlertBlockParser: AbstractBlockParser {

    /// Java: "^\\[!([a-zA-Z]+)]\\s*$"(\s → ASCII 空白展开)
    private static let alertPatternNoCustomTitle = try! NSRegularExpression(
        pattern: "^\\[!([a-zA-Z]+)][ \t\n\u{B}\u{C}\r]*$")
    /// Java: "^\\[!([a-zA-Z]+)](.*)$"
    private static let alertPatternCustomTitle = try! NSRegularExpression(
        pattern: "^\\[!([a-zA-Z]+)](.*)$")

    private let alertBlock: Alert
    private let titleLine: SourceLine?

    private init(_ type: String, _ titleLine: SourceLine?) {
        self.alertBlock = Alert(type)
        self.titleLine = titleLine
    }

    override var block: Alert { alertBlock }

    override var isContainer: Bool { true }

    override func canContain(_ childBlock: Block) -> Bool { true }

    override func tryContinue(_ parserState: ParserState) -> BlockContinue? {
        /*
         * Same continuation rule as a block quote: line must start with '>'
         * (with up to 3 leading spaces, optional space after '>')
         */
        let line = parserState.line.content
        let nextNonSpace = parserState.nextNonSpaceIndex
        if parserState.indent >= 4  // Parsing.codeBlockIndent
            || nextNonSpace >= line.utf16Count
            || line.charAt(nextNonSpace) != ">"
        {
            return BlockContinue.none()
        }

        var newColumn = parserState.column + parserState.indent + 1
        if Characters.isSpaceOrTab(line, nextNonSpace + 1) {
            newColumn += 1
        }

        return BlockContinue.atColumn(newColumn)
    }

    override func parseInlines(_ inlineParser: InlineParser) {
        guard let titleLine = titleLine, titleLine.content.utf16Count != 0 else {
            return
        }

        /*
         * Inline-parse the title in its own scope so delimiters are isolated
         * from the body text. For example:
         *
         * > [!NOTE] 2*2 = 4
         * > But 3*3 = 9
         */
        let titleNode = AlertTitle()
        inlineParser.parse(SourceLines.of(titleLine), titleNode)

        // Set source spans on the title node from the source line
        if let sourceSpan = titleLine.sourceSpan {
            titleNode.setSourceSpans([sourceSpan])
        }

        // Body blocks were attached as children during block parsing. Prepend the title.
        alertBlock.prependChild(titleNode)
    }

    final class Factory: AbstractBlockParserFactory {

        private let allowedTypes: Set<String>
        private let customTitlesAllowed: Bool
        private let nestedAlertsAllowed: Bool

        init(
            _ allowedTypes: Set<String>,
            _ customTitlesAllowed: Bool,
            _ nestedAlertsAllowed: Bool
        ) {
            self.allowedTypes = allowedTypes
            self.customTitlesAllowed = customTitlesAllowed
            self.nestedAlertsAllowed = nestedAlertsAllowed
        }

        override func tryStart(_ state: ParserState, _ matchedBlockParser: MatchedBlockParser) -> BlockStart? {
            // Parsing.codeBlockIndent
            if state.indent >= 4 {
                return BlockStart.none()
            }

            if !nestedAlertsAllowed
                && !Factory.isAtRoot(matchedBlockParser.matchedBlockParser.block)
            {
                return BlockStart.none()
            }

            let line = state.line.content
            let nextNonSpace = state.nextNonSpaceIndex

            // Case A: Fresh start. Line begins with '>'.
            if nextNonSpace < line.utf16Count && line.charAt(nextNonSpace) == ">" {
                return tryStartFresh(line, nextNonSpace, state)
            }

            /*
             * Case B: Promotion. We're already inside a BlockQuote whose body so far is
             * empty (only blank '>' lines), and the current line (already stripped of
             * its '>' prefix by BlockQuoteParser.tryContinue) is the marker. Replace the
             * active block quote with an alert.
             */
            let matched = matchedBlockParser.matchedBlockParser.block
            if matched is BlockQuote && matched.firstChild == nil {
                // Nil if not a marker
                return tryStartFresh(line, nextNonSpace, state)
            }

            return BlockStart.none()
        }

        private static func isAtRoot(_ matched: Block) -> Bool {
            if matched is Document {
                return true
            }

            /*
             * Case B: Promotion. The matched block is a top-level (Document-parented)
             * BlockQuote that's still empty.
             */
            if matched is BlockQuote
                && matched.firstChild == nil
                && matched.parent is Document
            {
                return true
            }

            return false
        }

        private func tryStartFresh(_ line: String, _ nextNonSpace: Int, _ state: ParserState) -> BlockStart? {
            let afterGt: Int
            if nextNonSpace < line.utf16Count && line.charAt(nextNonSpace) == ">" {
                // 只跳过单个字面空格,不跳过 tab:与 Case B(提升路径,tab 会留在内容里
                // 导致正则不匹配)及 GitHub 语义([!TYPE] 必须在内容行首)保持一致。
                let spaceIndex = nextNonSpace + 1
                afterGt =
                    spaceIndex
                    + ((spaceIndex < line.utf16Count && line.charAt(spaceIndex) == " ") ? 1 : 0)
            } else {
                /*
                 * Promotion path: the '>' has already been consumed by the active
                 * block quote's tryContinue, so state.index points past it.
                 */
                afterGt = state.index
            }

            let pattern =
                customTitlesAllowed
                ? AlertBlockParser.alertPatternCustomTitle
                : AlertBlockParser.alertPatternNoCustomTitle
            let content = line.utf16Substring(from: afterGt, to: line.utf16Count)
            let fullRange = NSRange(location: 0, length: content.utf16Count)

            // Java matcher.matches() = 全串匹配
            guard let matcher = pattern.firstMatch(in: content, range: fullRange),
                matcher.range == fullRange
            else {
                return BlockStart.none()
            }

            let type = content.utf16Substring(
                from: matcher.range(at: 1).location, to: NSMaxRange(matcher.range(at: 1))
            ).uppercased()
            if !allowedTypes.contains(type) {
                return BlockStart.none()
            }

            var titleLine: SourceLine? = nil
            if customTitlesAllowed {
                let fullSourceLine = state.line
                let fullContent = fullSourceLine.content

                let groupStart = matcher.range(at: 2).location
                let groupEnd = NSMaxRange(matcher.range(at: 2))
                var absStart = afterGt + groupStart
                var absEnd = afterGt + groupEnd

                // Trim leading spaces/tabs
                while absStart < absEnd && Characters.isSpaceOrTab(fullContent, absStart) {
                    absStart += 1
                }
                // Trim trailing spaces/tabs
                while absEnd > absStart && Characters.isSpaceOrTab(fullContent, absEnd - 1) {
                    absEnd -= 1
                }

                titleLine = fullSourceLine.substring(absStart, absEnd)
            }

            // Consume the rest of the first line.
            var start = BlockStart.of(AlertBlockParser(type, titleLine)).atIndex(line.utf16Count)

            // If we got here via the promotion path, replace the empty BlockQuote.
            let matched = state.activeBlockParser.block
            if matched is BlockQuote
                && matched.firstChild == nil
                && (nextNonSpace >= line.utf16Count || line.charAt(nextNonSpace) != ">")
            {
                start = start.replacingActiveBlockParser()
            }

            return start
        }
    }
}
