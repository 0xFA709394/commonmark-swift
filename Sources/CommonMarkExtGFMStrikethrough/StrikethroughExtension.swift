#if !COCOAPODS
import CommonMark
#endif

/// Extension for GFM strikethrough using `~` or `~~` (GitHub Flavored Markdown).
///
/// Example input: `~foo~ or ~~bar~~`
/// Example output (HTML): `<del>foo</del> or <del>bar</del>`
///
/// Create the extension with `StrikethroughExtension(requiresTwoTildes:)` and then add it to
/// the parser and renderer configurations (`Parser.Configuration.extensions`,
/// `HtmlRenderer.Configuration.extensions`).
///
/// The parsed strikethrough text regions are turned into `Strikethrough` nodes.
///
/// If you have another extension that only uses a single tilde (`~`) syntax, you will have to
/// configure this `StrikethroughExtension` to only accept the double tilde syntax, like this:
///
///     StrikethroughExtension(requiresTwoTildes: true)
///
/// If you don't do that, there's a conflict between the two extensions and you will get a
/// precondition failure when constructing the parser.
///
/// 移植自 org.commonmark.ext.gfm.strikethrough.StrikethroughExtension
public final class StrikethroughExtension: ParserExtension, HtmlRendererExtension,
    TextContentRendererExtension, MarkdownRendererExtension
{

    private let requireTwoTildes: Bool

    /// - Parameter requiresTwoTildes: Whether two tilde characters (`~~`) are required for
    ///   strikethrough or whether one is also enough. Default is `false`; both a single
    ///   tilde and two tildes can be used for strikethrough.
    public init(requiresTwoTildes: Bool = false) {
        self.requireTwoTildes = requiresTwoTildes
    }

    /// the extension with default options
    @available(*, deprecated, message: "use StrikethroughExtension(requiresTwoTildes:)")
    public static func create() -> any Extension {
        StrikethroughExtension()
    }

    /// a builder to configure the behavior of the extension
    @available(*, deprecated, message: "use StrikethroughExtension(requiresTwoTildes:)")
    public static func builder() -> Builder {
        Builder()
    }

    public func extend(parserBuilder: Parser.Builder) {
        parserBuilder._appendDelimiterProcessor(StrikethroughDelimiterProcessor(requireTwoTildes))
    }

    public func extend(rendererBuilder: HtmlRenderer.Builder) {
        rendererBuilder._appendNodeRendererFactory(HtmlNodeRendererFactoryImpl())
    }

    public func extend(rendererBuilder: TextContentRenderer.Builder) {
        rendererBuilder._appendNodeRendererFactory(TextContentNodeRendererFactoryImpl())
    }

    public func extend(rendererBuilder: MarkdownRenderer.Builder) {
        rendererBuilder._appendNodeRendererFactory(MarkdownNodeRendererFactoryImpl())
    }

    @available(*, deprecated, message: "use StrikethroughExtension(requiresTwoTildes:)")
    public final class Builder {

        var requireTwoTildes = false

        public init() {}

        /// - Parameter requireTwoTildes: Whether two tilde characters (`~~`) are required for
        ///   strikethrough or whether one is also enough. Default is `false`; both a single
        ///   tilde and two tildes can be used for strikethrough.
        @discardableResult
        public func requireTwoTildes(_ requireTwoTildes: Bool) -> Builder {
            self.requireTwoTildes = requireTwoTildes
            return self
        }

        /// - Returns: a configured extension
        public func build() -> any Extension {
            StrikethroughExtension(requiresTwoTildes: requireTwoTildes)
        }
    }
}

private struct HtmlNodeRendererFactoryImpl: HtmlNodeRendererFactory {
    func create(_ context: any HtmlNodeRendererContext) -> NodeRenderer {
        StrikethroughHtmlNodeRenderer(context)
    }
}

private struct TextContentNodeRendererFactoryImpl: TextContentNodeRendererFactory {
    func create(_ context: any TextContentNodeRendererContext) -> NodeRenderer {
        StrikethroughTextContentNodeRenderer(context)
    }
}

private struct MarkdownNodeRendererFactoryImpl: MarkdownNodeRendererFactory {
    func create(_ context: any MarkdownNodeRendererContext) -> NodeRenderer {
        StrikethroughMarkdownNodeRenderer(context)
    }

    var specialCharacters: Set<Character> { ["~"] }
}
