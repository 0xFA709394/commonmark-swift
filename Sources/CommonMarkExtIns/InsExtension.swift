#if !COCOAPODS
import CommonMark
#endif

/// Extension for ins using `++`.
///
/// Create it with `InsExtension()` and then configure it on the parser and renderer.
/// The parsed ins text regions are turned into `Ins` nodes.
///
/// 移植自 org.commonmark.ext.ins.InsExtension
public final class InsExtension: ParserExtension, HtmlRendererExtension,
    TextContentRendererExtension, MarkdownRendererExtension
{

    public init() {}

    @available(*, deprecated, message: "use InsExtension()")
    public static func create() -> any Extension {
        InsExtension()
    }

    public func extend(parserBuilder: Parser.Builder) {
        parserBuilder._appendDelimiterProcessor(InsDelimiterProcessor())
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
}

private struct HtmlFactoryImpl: HtmlNodeRendererFactory {
    func create(_ context: any HtmlNodeRendererContext) -> NodeRenderer {
        InsHtmlNodeRenderer(context)
    }
}

private struct TextContentFactoryImpl: TextContentNodeRendererFactory {
    func create(_ context: any TextContentNodeRendererContext) -> NodeRenderer {
        InsTextContentNodeRenderer(context)
    }
}

private struct MarkdownFactoryImpl: MarkdownNodeRendererFactory {
    func create(_ context: any MarkdownNodeRendererContext) -> NodeRenderer {
        InsMarkdownNodeRenderer(context)
    }

    var specialCharacters: Set<Character> { ["+"] }
}
