#if !COCOAPODS
import CommonMark
#endif

/// Extension for YAML-like metadata.
///
/// Create it with `YamlFrontMatterExtension()` and then configure it on the parser.
///
/// By default, the extension parses the subset of YAML with a built-in `YamlSubsetParser`.
/// The parsed metadata is turned into `YamlFrontMatterNode`. You can access the metadata using
/// `YamlFrontMatterVisitor.readData(_:)`.
///
/// Alternatively, you can create the extension with `YamlFrontMatterExtension(parserFactory:)`,
/// e.g. with a `RawContentParser.Factory`. It turns the YAML front matter into
/// `YamlFrontMatterRawContent` node, which stores the entire front matter as a string. You can
/// access the content with `YamlFrontMatterVisitor.readRawContent(_:)` to process it with other
/// tools.
///
/// Implement `FrontMatterParser` protocol and the corresponding factory to parse the front
/// matter with a custom parser.
///
/// 移植自 org.commonmark.ext.front.matter.YamlFrontMatterExtension
public final class YamlFrontMatterExtension: ParserExtension, MarkdownRendererExtension {

    private let frontMatterParserFactory: any FrontMatterParserFactory

    /// The extension that parses YAML front matter with the built-in `YamlSubsetParser`.
    public init() {
        self.frontMatterParserFactory = YamlSubsetParser.Factory()
    }

    /// - Parameter parserFactory: the factory for parsing the front matter content,
    ///   e.g. `RawContentParser.Factory()` or a custom `FrontMatterParserFactory`.
    public init(parserFactory: any FrontMatterParserFactory) {
        self.frontMatterParserFactory = parserFactory
    }

    public func extend(parserBuilder: Parser.Builder) {
        parserBuilder._appendBlockParserFactory(
            YamlFrontMatterBlockParser.Factory(frontMatterParserFactory))
    }

    @available(*, deprecated, message: "use YamlFrontMatterExtension()")
    public static func create() -> any Extension {
        YamlFrontMatterExtension()
    }

    @available(*, deprecated, message: "use YamlFrontMatterExtension(parserFactory:)")
    public static func create(_ parser: any FrontMatterParserFactory) -> any Extension {
        YamlFrontMatterExtension(parserFactory: parser)
    }

    public func extend(rendererBuilder: MarkdownRenderer.Builder) {
        rendererBuilder._appendNodeRendererFactory(MarkdownFactoryImpl())
    }
}

private struct MarkdownFactoryImpl: MarkdownNodeRendererFactory {
    func create(_ context: any MarkdownNodeRendererContext) -> NodeRenderer {
        YamlFrontMatterMarkdownNodeRenderer(context)
    }

    var specialCharacters: Set<Character> { [] }
}
