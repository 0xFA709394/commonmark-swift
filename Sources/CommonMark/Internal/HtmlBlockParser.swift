import Foundation

/// 移植自 org.commonmark.internal.HtmlBlockParser
///
/// 正则为 ICU(NSRegularExpression)兼容的 Java 原 pattern(注释保留原文);
/// `^` 锚定在 ICU 中匹配 region 起点,与 Java `subSequence + find` 语义一致。
final class HtmlBlockParser: AbstractBlockParser {

    // Java `\s` 仅匹配 ASCII 空白 [ \t\n\x0B\f\r];ICU(NSRegularExpression)的 `\s`
    // 会额外匹配 Unicode 空白(NBSP、U+3000 等),导致非 HTML 行被误判为 HTML block。
    // 这里显式展开为 Java 语义(偏差修复,见 HtmlRendererTests.testUnicodeWhitespaceDoesNotStartHtmlBlock)。
    private static let ws = "[ \\t\\n\\x0B\\f\\r]"

    private static let tagName = "[A-Za-z][A-Za-z0-9-]*"
    private static let attributeName = "[a-zA-Z_:][a-zA-Z0-9:._-]*"
    // Java: "[^\"'=<>`\\x00-\\x20]+"
    private static let unquotedValue = "[^\"'=<>`\\x00-\\x20]+"
    private static let singleQuotedValue = "'[^']*'"
    private static let doubleQuotedValue = "\"[^\"]*\""
    private static let attributeValue =
        "(?:" + unquotedValue + "|" + singleQuotedValue + "|" + doubleQuotedValue + ")"
    private static let attributeValueSpec = "(?:" + ws + "*=" + ws + "*" + attributeValue + ")"
    private static let attribute = "(?:" + ws + "+" + attributeName + attributeValueSpec + "?)"

    // Java: "<" + TAGNAME + ATTRIBUTE + "*+" + "\\s*/?>"  (ICU 支持占有量词 *+)
    private static let openTag = "<" + tagName + attribute + "*+" + ws + "*/?>"
    private static let closeTag = "</" + tagName + ws + "*[>]"

    private static let blockPatterns: [(NSRegularExpression?, NSRegularExpression?)] = [
        (nil, nil),  // not used (no type 0)
        (
            try! NSRegularExpression(
                pattern: "^<(?:script|pre|style|textarea)(?:" + ws + "|>|$)", options: [.caseInsensitive]),
            try! NSRegularExpression(
                pattern: "</(?:script|pre|style|textarea)>", options: [.caseInsensitive])
        ),
        (
            try! NSRegularExpression(pattern: "^<!--"),
            try! NSRegularExpression(pattern: "-->")
        ),
        (
            try! NSRegularExpression(pattern: "^<[?]"),
            try! NSRegularExpression(pattern: "\\?>")
        ),
        (
            try! NSRegularExpression(pattern: "^<![A-Z]"),
            try! NSRegularExpression(pattern: ">")
        ),
        (
            try! NSRegularExpression(pattern: "^<!\\[CDATA\\["),
            try! NSRegularExpression(pattern: "\\]\\]>")
        ),
        (
            try! NSRegularExpression(
                pattern: "^</?(?:"
                    + "address|article|aside|"
                    + "base|basefont|blockquote|body|"
                    + "caption|center|col|colgroup|"
                    + "dd|details|dialog|dir|div|dl|dt|"
                    + "fieldset|figcaption|figure|footer|form|frame|frameset|"
                    + "h1|h2|h3|h4|h5|h6|head|header|hr|html|"
                    + "iframe|"
                    + "legend|li|link|"
                    + "main|menu|menuitem|"
                    + "nav|noframes|"
                    + "ol|optgroup|option|"
                    + "p|param|"
                    + "search|section|summary|"
                    + "table|tbody|td|tfoot|th|thead|title|tr|track|"
                    + "ul"
                    + ")(?:" + ws + "|[/]?[>]|$)",
                options: [.caseInsensitive]),
            nil  // terminated by blank line
        ),
        (
            try! NSRegularExpression(
                pattern: "^(?:" + openTag + "|" + closeTag + ")" + ws + "*$",
                options: [.caseInsensitive]),
            nil  // terminated by blank line
        ),
    ]

    private let htmlBlock = HtmlBlock()
    private let closingPattern: NSRegularExpression?

    private var finished = false
    private var content = BlockContent()

    private init(_ closingPattern: NSRegularExpression?) {
        self.closingPattern = closingPattern
    }

    override var block: HtmlBlock { htmlBlock }

    override func tryContinue(_ parserState: ParserState) -> BlockContinue? {
        if finished {
            return BlockContinue.none()
        }

        // Blank line ends type 6 and type 7 blocks
        if parserState.isBlank && closingPattern == nil {
            return BlockContinue.none()
        } else {
            return BlockContinue.atIndex(parserState.index)
        }
    }

    override func addLine(_ line: SourceLine) {
        content.add(line.content)

        if let closingPattern = closingPattern,
            closingPattern.firstMatch(
                in: line.content, range: NSRange(location: 0, length: line.content.utf16Count))
                != nil
        {
            finished = true
        }
    }

    override func closeBlock() {
        htmlBlock.literal = content.getString()
    }

    final class Factory: AbstractBlockParserFactory {
        override func tryStart(_ state: ParserState, _ matchedBlockParser: MatchedBlockParser) -> BlockStart? {
            let nextNonSpace = state.nextNonSpaceIndex
            let line = state.line.content

            if state.indent < 4 && line.charAt(nextNonSpace) == "<" {
                for blockType in 1...7 {
                    // Type 7 can not interrupt a paragraph (not even a lazy one)
                    if blockType == 7
                        && (matchedBlockParser.matchedBlockParser.block is Paragraph
                            || state.activeBlockParser.canHaveLazyContinuationLines)
                    {
                        continue
                    }
                    let opener = HtmlBlockParser.blockPatterns[blockType].0!
                    // ^ 锚定在 ICU 中匹配 region 起点,等价 Java subSequence + find
                    let searchRange = NSRange(
                        location: nextNonSpace, length: line.utf16Count - nextNonSpace)
                    if opener.firstMatch(in: line, range: searchRange) != nil {
                        return BlockStart.of(HtmlBlockParser(HtmlBlockParser.blockPatterns[blockType].1))
                            .atIndex(state.index)
                    }
                }
            }
            return BlockStart.none()
        }
    }
}
