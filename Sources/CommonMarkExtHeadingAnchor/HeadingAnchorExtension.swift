#if !COCOAPODS
import CommonMark
#endif

/// Extension for adding auto generated IDs to headings.
///
/// Create it with `create()` or `builder()` and then configure it on the renderer builder
/// (`HtmlRenderer.Builder.extensions`).
///
/// The heading text will be used to create the id. Multiple headings with the same text will
/// result in appending a hyphen and number.
///
/// 移植自 org.commonmark.ext.heading.anchor.HeadingAnchorExtension
public final class HeadingAnchorExtension: HtmlRendererExtension {

    private let defaultId: String
    private let idPrefix: String
    private let idSuffix: String

    private init(_ builder: Builder) {
        self.defaultId = builder.defaultId
        self.idPrefix = builder.idPrefix
        self.idSuffix = builder.idSuffix
    }

    /// the extension built with default settings
    public static func create() -> any Extension {
        HeadingAnchorExtension(builder())
    }

    /// a builder to configure the extension settings
    public static func builder() -> Builder {
        Builder()
    }

    public func extend(rendererBuilder: HtmlRenderer.Builder) {
        rendererBuilder._appendAttributeProviderFactory(AttributeProviderFactoryImpl(defaultId: defaultId, idPrefix: idPrefix, idSuffix: idSuffix))
    }

    public final class Builder {
        var defaultId = "id"
        var idPrefix = ""
        var idSuffix = ""

        public init() {}

        /// - Parameter value: Default value for the id to take if no generated id can be
        ///   extracted. Default "id"
        @discardableResult
        public func defaultId(_ value: String) -> Builder {
            self.defaultId = value
            return self
        }

        /// - Parameter value: Set the value to be prepended to every id generated. Default ""
        @discardableResult
        public func idPrefix(_ value: String) -> Builder {
            self.idPrefix = value
            return self
        }

        /// - Parameter value: Set the value to be appended to every id generated. Default ""
        @discardableResult
        public func idSuffix(_ value: String) -> Builder {
            self.idSuffix = value
            return self
        }

        /// - Returns: a configured extension
        public func build() -> any Extension {
            HeadingAnchorExtension(self)
        }
    }
}

private struct AttributeProviderFactoryImpl: AttributeProviderFactory {
    let defaultId: String
    let idPrefix: String
    let idSuffix: String

    func create(_ context: AttributeProviderContext) -> AttributeProvider {
        HeadingIdAttributeProvider.create(defaultId, idPrefix, idSuffix)
    }
}
