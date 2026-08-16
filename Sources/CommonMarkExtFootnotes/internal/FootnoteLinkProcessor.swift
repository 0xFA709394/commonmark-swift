#if !COCOAPODS
import CommonMark
#endif

/// For turning e.g. `[^foo]` into a `FootnoteReference`, and `^[foo]` into an `InlineFootnote`.
///
/// 移植自 org.commonmark.ext.footnotes.internal.FootnoteLinkProcessor
final class FootnoteLinkProcessor: LinkProcessor {

    func process(_ linkInfo: LinkInfo, _ scanner: CommonMark.Scanner, _ context: InlineParserContext) -> LinkResult? {

        if let marker = linkInfo.marker, marker.literal == "^" {
            // An inline footnote like ^[footnote text]. Note that we only get the marker here if
            // the option is enabled on the extension.
            return LinkResult.wrapTextIn(InlineFootnote(), linkInfo.afterTextBracket)
                .includeMarker()
        }

        if linkInfo.destination != nil {
            // If it's an inline link, it can't be a footnote reference
            return LinkResult.none()
        }

        let text = linkInfo.text
        if !text.hasPrefix("^") {
            // Footnote reference needs to start with [^
            return LinkResult.none()
        }

        if let label = linkInfo.label,
            context.getDefinition(LinkReferenceDefinition.self, label) != nil
        {
            // If there's a label after the text and the label has a definition -> it's a link,
            // and it should take preference, e.g. in `[^foo][bar]` if `[bar]` has a definition,
            // `[^foo]` won't be a footnote reference.
            return LinkResult.none()
        }

        let label = String(text.utf16Substring(from: 1, to: text.utf16Count))
        // Check if we have a definition, otherwise ignore (same behavior as for link reference
        // definitions). Note that the definition parser already checked the syntax of the label,
        // we don't need to check again.
        guard context.getDefinition(FootnoteDefinition.self, label) != nil else {
            return LinkResult.none()
        }

        // For footnotes, we only ever consume the text part of the link, not the label part (if
        // any)
        let position = linkInfo.afterTextBracket
        // If the marker is `![`, we don't want to include the `!`, so start from bracket
        return LinkResult.replaceWith(FootnoteReference(label), position)
    }
}
