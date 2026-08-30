#if !COCOAPODS
import CommonMark
#endif

/// Extension for GFM tables using "|" pipes (GitHub Flavored Markdown).
///
/// Create it with `create()` and then configure it on the builders.
///
/// The parsed tables are turned into `TableBlock` blocks.
///
/// See [Tables (extension) in GitHub Flavored Markdown Spec](https://github.github.com/gfm/#tables-extension-)
///
/// 移植自 org.commonmark.ext.gfm.tables.TablesExtension
public final class TablesExtension: ParserExtension, HtmlRendererExtension,
    TextContentRendererExtension, MarkdownRendererExtension
{

    /// The default limit for the maximum number of cells, see `Builder.maxCells(_:)`.
    public static let defaultMaxCells = 1_000_000

    private let maxCells: Int?

    private init(_ builder: Builder) {
        self.maxCells = builder.maxCells
    }

    public static func create() -> any Extension {
        builder().build()
    }

    /// a builder to configure the behavior of the extension.
    public static func builder() -> Builder {
        Builder()
    }

    public func extend(parserBuilder: Parser.Builder) {
        parserBuilder._appendBlockParserFactory(TableBlockParser.Factory(maxCells))
    }

    public func extend(rendererBuilder: HtmlRenderer.Builder) {
        rendererBuilder._appendNodeRendererFactory(HtmlFactoryImpl())
    }

    public func extend(rendererBuilder: TextContentRenderer.Builder) {
        rendererBuilder._appendNodeRendererFactory(TextContentFactoryImpl())
    }

    public func extend(rendererBuilder: MarkdownRenderer.Builder) {
        rendererBuilder._appendNodeRendererFactory(MarkdownFactoryImpl())
    }

    public final class Builder {

        var maxCells: Int? = TablesExtension.defaultMaxCells

        public init() {}

        /// Set the maximum number of cells that are parsed for a single table; once the limit
        /// is reached, further cells are silently dropped (the table is truncated). This is to
        /// guard against malicious input.
        ///
        /// The default is `TablesExtension.defaultMaxCells`; use `nil` for no limit.
        @discardableResult
        public func maxCells(_ maxCells: Int?) -> Builder {
            self.maxCells = maxCells
            return self
        }

        /// - Returns: a configured extension
        public func build() -> any Extension {
            TablesExtension(self)
        }
    }
}

private struct HtmlFactoryImpl: HtmlNodeRendererFactory {
    func create(_ context: any HtmlNodeRendererContext) -> NodeRenderer {
        TableHtmlNodeRenderer(context)
    }
}

private struct TextContentFactoryImpl: TextContentNodeRendererFactory {
    func create(_ context: any TextContentNodeRendererContext) -> NodeRenderer {
        TableTextContentNodeRenderer(context)
    }
}

private struct MarkdownFactoryImpl: MarkdownNodeRendererFactory {
    func create(_ context: any MarkdownNodeRendererContext) -> NodeRenderer {
        TableMarkdownNodeRenderer(context)
    }

    var specialCharacters: Set<Character> { ["|"] }
}
