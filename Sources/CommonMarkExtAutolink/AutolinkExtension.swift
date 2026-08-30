#if !COCOAPODS
import CommonMark
#endif

/// Extension for automatically turning plain URLs and email addresses into links.
///
/// Create it with `create()` and then configure it on the builders.
///
/// The parsed links are turned into normal `Link` nodes.
///
/// 移植自 org.commonmark.ext.autolink.AutolinkExtension(链接提取部分移植自
/// org.nibor.autolink:autolink 0.12.0,见 autolink/ 目录)
public final class AutolinkExtension: ParserExtension {

    private let linkTypes: Set<AutolinkType>

    private init(_ builder: Builder) {
        self.linkTypes = builder.linkTypes
    }

    /// the extension with default options
    public static func create() -> any Extension {
        builder().build()
    }

    /// a builder to configure the behavior of the extension.
    public static func builder() -> Builder {
        Builder()
    }

    public func extend(parserBuilder: Parser.Builder) {
        parserBuilder._appendPostProcessor(AutolinkPostProcessor(linkTypes))
    }

    public final class Builder {

        var linkTypes: Set<AutolinkType> = Set(AutolinkType.allCases)

        public init() {}

        /// - Parameter linkTypes: the link types that should be converted. By default, all
        ///   `AutolinkType`s are converted.
        @discardableResult
        public func linkTypes(_ linkTypes: AutolinkType...) -> Builder {
            self.linkTypes(Set(linkTypes))
        }

        /// - Parameter linkTypes: the link types that should be converted. By default, all
        ///   `AutolinkType`s are converted.
        @discardableResult
        public func linkTypes(_ linkTypes: Set<AutolinkType>) -> Builder {
            precondition(!linkTypes.isEmpty, "linkTypes must not be empty")
            self.linkTypes = linkTypes
            return self
        }

        /// - Returns: a configured extension
        public func build() -> any Extension {
            AutolinkExtension(self)
        }
    }
}
