#if !COCOAPODS
import CommonMark
#endif

/// Extension for adding attributes to image nodes.
///
/// Create it with `create()` and then configure it on the builders.
///
/// 移植自 org.commonmark.ext.image.attributes.ImageAttributesExtension
public final class ImageAttributesExtension: ParserExtension, HtmlRendererExtension {

    private init() {}

    public static func create() -> any Extension {
        ImageAttributesExtension()
    }

    public func extend(parserBuilder: Parser.Builder) {
        parserBuilder._appendDelimiterProcessor(ImageAttributesDelimiterProcessor())
    }

    public func extend(rendererBuilder: HtmlRenderer.Builder) {
        rendererBuilder._appendAttributeProviderFactory(FactoryImpl())
    }
}

private struct FactoryImpl: AttributeProviderFactory {
    func create(_ context: AttributeProviderContext) -> AttributeProvider {
        ImageAttributesAttributeProvider.create()
    }
}
