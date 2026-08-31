#if !COCOAPODS
import CommonMark
#endif

/// Extension for footnotes with syntax like GitHub Flavored Markdown:
///
///     Some text with a footnote[^1].
///
///     [^1]: The text of the footnote.
///
/// The `[^1]` is a `FootnoteReference`, with "1" being the label.
///
/// The line with `[^1]: ...` is a `FootnoteDefinition`, with the contents as child nodes (can
/// be a paragraph like in the example, or other blocks like lists).
///
/// All the footnotes (definitions) will be rendered in a list at the end of a document, no
/// matter where they appear in the source. The footnotes will be numbered starting from 1, then
/// 2, etc, depending on the order in which they appear in the text (and not dependent on the
/// label). The footnote reference is a link to the footnote, and from the footnote there is a
/// link back to the reference (or multiple).
///
/// There is also optional support for inline footnotes: create the extension with
/// `FootnotesExtension(inlineFootnotes: true)`.
///
/// See [GitHub docs for footnotes](https://docs.github.com/en/get-started/writing-on-github/getting-started-with-writing-and-formatting-on-github/basic-writing-and-formatting-syntax#footnotes)
///
/// 移植自 org.commonmark.ext.footnotes.FootnotesExtension
public final class FootnotesExtension: ParserExtension, HtmlRendererExtension,
    MarkdownRendererExtension
{

    private let inlineFootnotes: Bool

    /// - Parameter inlineFootnotes: Enable support for inline footnotes without definitions,
    ///   e.g. `Some text^[this is an inline footnote]`. Default is `false`.
    public init(inlineFootnotes: Bool = false) {
        self.inlineFootnotes = inlineFootnotes
    }

    /// The extension with the default configuration (no support for inline footnotes).
    @available(*, deprecated, message: "use FootnotesExtension(inlineFootnotes:)")
    public static func create() -> any Extension {
        FootnotesExtension()
    }

    @available(*, deprecated, message: "use FootnotesExtension(inlineFootnotes:)")
    public static func builder() -> Builder {
        Builder()
    }

    public func extend(parserBuilder: Parser.Builder) {
        parserBuilder._appendBlockParserFactory(FootnoteBlockParser.Factory())
        parserBuilder._appendLinkProcessor(FootnoteLinkProcessor())
        if inlineFootnotes {
            parserBuilder._insertLinkMarker("^")
        }
    }

    public func extend(rendererBuilder: HtmlRenderer.Builder) {
        rendererBuilder._appendNodeRendererFactory(HtmlFactoryImpl())
    }

    public func extend(rendererBuilder: MarkdownRenderer.Builder) {
        rendererBuilder._appendNodeRendererFactory(MarkdownFactoryImpl())
    }

    @available(*, deprecated, message: "use FootnotesExtension(inlineFootnotes:)")
    public final class Builder {

        var inlineFootnotes = false

        public init() {}

        /// Enable support for inline footnotes without definitions, e.g.:
        ///
        ///     Some text^[this is an inline footnote]
        @discardableResult
        public func inlineFootnotes(_ inlineFootnotes: Bool) -> Builder {
            self.inlineFootnotes = inlineFootnotes
            return self
        }

        public func build() -> FootnotesExtension {
            FootnotesExtension(inlineFootnotes: inlineFootnotes)
        }
    }
}

private struct HtmlFactoryImpl: HtmlNodeRendererFactory {
    func create(_ context: any HtmlNodeRendererContext) -> NodeRenderer {
        FootnoteHtmlNodeRenderer(context)
    }
}

private struct MarkdownFactoryImpl: MarkdownNodeRendererFactory {
    func create(_ context: any MarkdownNodeRendererContext) -> NodeRenderer {
        FootnoteMarkdownNodeRenderer(context)
    }

    var specialCharacters: Set<Character> { [] }
}
