import Foundation

/// Attempt to parse an autolink (URL or email in pointy brackets).
///
/// 移植自 org.commonmark.internal.inline.AutolinkInlineParser
final class AutolinkInlineParser: InlineContentParser {

    private static let angleBrackets = AsciiMatcher.builder().c("<").c(">").build()

    /// Java: "^[a-zA-Z][a-zA-Z0-9.+-]{1,31}:[^<>\u0000-\u0020]*$"
    private static let uri = try! NSRegularExpression(
        pattern: "^[a-zA-Z][a-zA-Z0-9.+-]{1,31}:[^<>\u{0}-\u{20}]*$")

    /// Java: "^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*+$"
    private static let email = try! NSRegularExpression(
        pattern:
            "^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*+$"
    )

    func tryParse(_ inlineParserState: InlineParserState) -> ParsedInline? {
        let scanner = inlineParserState.scanner()
        scanner.next()
        let textStart = scanner.position()
        if scanner.find(AutolinkInlineParser.angleBrackets) > 0 {
            if scanner.peek() != ">" {
                return ParsedInline.none()
            }

            let textSource = scanner.getSource(textStart, scanner.position())
            let content = textSource.getContent()
            scanner.next()

            var destination: String? = nil
            let contentRange = NSRange(location: 0, length: content.utf16Count)
            // Java matches() 为全串匹配:校验 NSRange 完整覆盖($ 可匹配末尾 \n 前,需排除)
            if let m = AutolinkInlineParser.uri.firstMatch(in: content, range: contentRange),
                m.range == contentRange
            {
                destination = content
            } else if let m = AutolinkInlineParser.email.firstMatch(in: content, range: contentRange),
                m.range == contentRange
            {
                destination = "mailto:" + content
            }

            if let destination = destination {
                let link = Link(destination, nil)
                let text = Text(content)
                text.setSourceSpans(textSource.getSourceSpans())
                link.appendChild(text)
                return ParsedInline.of(link, scanner.position())
            }
        }
        return ParsedInline.none()
    }

    final class Factory: InlineContentParserFactory {
        var triggerCharacters: Set<Character> { ["<"] }

        func create() -> InlineContentParser {
            AutolinkInlineParser()
        }
    }
}
