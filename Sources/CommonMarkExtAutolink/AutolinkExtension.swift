#if !COCOAPODS
import CommonMark
#endif

/// Extension for automatically turning plain URLs and email addresses into links.
///
/// Create it with `AutolinkExtension(linkTypes:)` and then configure it on the parser.
///
/// The parsed links are turned into normal `Link` nodes.
///
/// 移植自 org.commonmark.ext.autolink.AutolinkExtension(链接提取部分移植自
/// org.nibor.autolink:autolink 0.12.0,见 autolink/ 目录)
public final class AutolinkExtension: ParserExtension {

    private let linkTypes: Set<AutolinkType>

    /// - Parameter linkTypes: the link types that should be converted. By default, all
    ///   `AutolinkType`s are converted. Must not be empty.
    public init(linkTypes: Set<AutolinkType> = Set(AutolinkType.allCases)) {
        precondition(!linkTypes.isEmpty, "linkTypes must not be empty")
        self.linkTypes = linkTypes
    }

    /// the extension with default options
    @available(*, deprecated, message: "use AutolinkExtension(linkTypes:)")
    public static func create() -> any Extension {
        AutolinkExtension()
    }

    /// a builder to configure the behavior of the extension.
    @available(*, deprecated, message: "use AutolinkExtension(linkTypes:)")
    public static func builder() -> Builder {
        Builder()
    }

    public func extend(parserBuilder: Parser.Builder) {
        parserBuilder._appendPostProcessor(AutolinkPostProcessor(linkTypes))
    }

    @available(*, deprecated, message: "use AutolinkExtension(linkTypes:)")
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
            AutolinkExtension(linkTypes: linkTypes)
        }
    }
}
