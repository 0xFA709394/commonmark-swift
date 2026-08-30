#if !COCOAPODS
import CommonMark
#endif

/// Extension for YAML-like metadata.
///
/// Create it with `create()` and then configure it on the builders.
///
/// By default, the extension parses the subset of YAML with a built-in `YamlSubsetParser`.
/// The parsed metadata is turned into `YamlFrontMatterNode`. You can access the metadata using
/// `YamlFrontMatterVisitor.readData(_:)`.
///
/// Alternatively, you can create the extension with `RawContentParser.Factory`. It turns the
/// YAML front matter into `YamlFrontMatterRawContent` node, which stores the entire front
/// matter as a string. You can access the content with
/// `YamlFrontMatterVisitor.readRawContent(_:)` to process it with other tools.
///
/// Implement `FrontMatterParser` protocol and the corresponding factory to parse the front
/// matter with a custom parser.
///
/// 移植自 org.commonmark.ext.front.matter.YamlFrontMatterExtension
public final class YamlFrontMatterExtension: ParserExtension, MarkdownRendererExtension {

    private let frontMatterParserFactory: any FrontMatterParserFactory

    private init(_ frontMatterParserFactory: any FrontMatterParserFactory) {
        self.frontMatterParserFactory = frontMatterParserFactory
    }

    public func extend(parserBuilder: Parser.Builder) {
        parserBuilder._appendBlockParserFactory(
            YamlFrontMatterBlockParser.Factory(frontMatterParserFactory))
    }

    public static func create() -> any Extension {
        create(YamlSubsetParser.Factory())
    }

    public static func create(_ parser: any FrontMatterParserFactory) -> any Extension {
        YamlFrontMatterExtension(parser)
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
