#if !COCOAPODS
import CommonMark
#endif

/// Extension for adding auto generated IDs to headings.
///
/// Create it with `HeadingAnchorExtension(defaultId:idPrefix:idSuffix:)` and then configure it
/// on the renderer (`HtmlRenderer.Configuration.extensions`).
///
/// The heading text will be used to create the id. Multiple headings with the same text will
/// result in appending a hyphen and number.
///
/// 移植自 org.commonmark.ext.heading.anchor.HeadingAnchorExtension
public final class HeadingAnchorExtension: HtmlRendererExtension {

    private let defaultId: String
    private let idPrefix: String
    private let idSuffix: String

    /// - Parameters:
    ///   - defaultId: Default value for the id to take if no generated id can be
    ///     extracted. Default "id"
    ///   - idPrefix: The value to be prepended to every id generated. Default ""
    ///   - idSuffix: The value to be appended to every id generated. Default ""
    public init(defaultId: String = "id", idPrefix: String = "", idSuffix: String = "") {
        self.defaultId = defaultId
        self.idPrefix = idPrefix
        self.idSuffix = idSuffix
    }

    /// the extension built with default settings
    @available(
        *, deprecated,
        message: "use HeadingAnchorExtension(defaultId:idPrefix:idSuffix:)")
    public static func create() -> any Extension {
        HeadingAnchorExtension()
    }

    /// a builder to configure the extension settings
    @available(
        *, deprecated,
        message: "use HeadingAnchorExtension(defaultId:idPrefix:idSuffix:)")
    public static func builder() -> Builder {
        Builder()
    }

    public func extend(rendererBuilder: HtmlRenderer.Builder) {
        rendererBuilder._appendAttributeProviderFactory(AttributeProviderFactoryImpl(defaultId: defaultId, idPrefix: idPrefix, idSuffix: idSuffix))
    }

    @available(
        *, deprecated,
        message: "use HeadingAnchorExtension(defaultId:idPrefix:idSuffix:)")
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
            HeadingAnchorExtension(defaultId: defaultId, idPrefix: idPrefix, idSuffix: idSuffix)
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
