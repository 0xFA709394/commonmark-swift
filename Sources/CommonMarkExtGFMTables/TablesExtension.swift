#if !COCOAPODS
import CommonMark
#endif

/// Extension for GFM tables using "|" pipes (GitHub Flavored Markdown).
///
/// Create it with `TablesExtension(maxCells:)` and then configure it on the parser and renderer.
///
/// The parsed tables are turned into `TableBlock` blocks.
///
/// See [Tables (extension) in GitHub Flavored Markdown Spec](https://github.github.com/gfm/#tables-extension-)
///
/// 移植自 org.commonmark.ext.gfm.tables.TablesExtension
public final class TablesExtension: ParserExtension, HtmlRendererExtension,
    TextContentRendererExtension, MarkdownRendererExtension
{

    /// The default limit for the maximum number of cells, see `init(maxCells:)`.
    public static let defaultMaxCells = 1_000_000

    private let maxCells: Int?

    /// Set the maximum number of cells that are parsed for a single table; once the limit
    /// is reached, further cells are silently dropped (the table is truncated). This is to
    /// guard against malicious input.
    ///
    /// The default is `TablesExtension.defaultMaxCells`; use `nil` for no limit.
    public init(maxCells: Int? = TablesExtension.defaultMaxCells) {
        self.maxCells = maxCells
    }

    @available(*, deprecated, message: "use TablesExtension(maxCells:)")
    public static func create() -> any Extension {
        TablesExtension()
    }

    /// a builder to configure the behavior of the extension.
    @available(*, deprecated, message: "use TablesExtension(maxCells:)")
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

    @available(*, deprecated, message: "use TablesExtension(maxCells:)")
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
            TablesExtension(maxCells: maxCells)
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
