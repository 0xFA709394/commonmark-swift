#if !COCOAPODS
import CommonMark
#endif

/// Extension for GFM alerts using `[!TYPE]` syntax (GitHub Flavored Markdown).
///
/// Create with `AlertsExtension(allowedTypes:allowsCustomTitles:allowsNestedAlerts:)` and
/// configure on the parser and renderer. Parsed alerts become `Alert` blocks. If custom alert
/// titles are allowed via `allowsCustomTitles`, the inline formatting of those titles will be
/// parsed into `AlertTitle` nodes.
///
/// 移植自 org.commonmark.ext.gfm.alerts.AlertsExtension
public final class AlertsExtension: ParserExtension, HtmlRendererExtension,
    TextContentRendererExtension, MarkdownRendererExtension
{

    /// The standard GitHub Flavored Markdown (GFM) types that the extension enables by default.
    /// These can be overwritten with `init(allowedTypes:)`.
    public static let standardTypes: [String: String] = [
        "NOTE": "Note",
        "TIP": "Tip",
        "IMPORTANT": "Important",
        "WARNING": "Warning",
        "CAUTION": "Caution",
    ]

    /// A map of alert marker (`[!TYPE]`) to the default title for that marker.
    private let allowedTypes: [String: String]

    private let customTitlesAllowed: Bool
    private let nestedAlertsAllowed: Bool

    /// - Parameters:
    ///   - allowedTypes: A map of alert type to the default title for that type. `nil` (the
    ///     default) uses `AlertsExtension.standardTypes`. Must not be empty or contain any
    ///     empty keys or values; additionally, all alert types must be uppercase.
    ///   - allowsCustomTitles: Allows custom titles on alerts. Inline formatting is supported
    ///     within these titles. Default `false`.
    ///   - allowsNestedAlerts: Allows parsing alerts within non-root blocks (`Document`).
    ///     When disallowed, if an alert appears within another block, it will be parsed as a
    ///     regular `BlockQuote`. Note that even when this is allowed,
    ///     `Parser.Configuration.maxOpenBlockParsers` will be respected. Default `false`.
    public init(
        allowedTypes: [String: String]? = nil,
        allowsCustomTitles: Bool = false,
        allowsNestedAlerts: Bool = false
    ) {
        let types = allowedTypes ?? AlertsExtension.standardTypes
        precondition(!types.isEmpty, "allowedTypes must not be empty")
        for (key, value) in types {
            AlertsExtension.validateTypeAndTitle(key, value)
        }
        self.allowedTypes = types
        self.customTitlesAllowed = allowsCustomTitles
        self.nestedAlertsAllowed = allowsNestedAlerts
    }

    @available(
        *, deprecated,
        message: "use AlertsExtension(allowedTypes:allowsCustomTitles:allowsNestedAlerts:)")
    public static func create() -> any Extension {
        AlertsExtension()
    }

    @available(
        *, deprecated,
        message: "use AlertsExtension(allowedTypes:allowsCustomTitles:allowsNestedAlerts:)")
    public static func builder() -> Builder {
        Builder()
    }

    public func extend(parserBuilder: Parser.Builder) {
        let allowedTypesSet = Set(allowedTypes.keys)
        parserBuilder._appendBlockParserFactory(
            AlertBlockParser.Factory(allowedTypesSet, customTitlesAllowed, nestedAlertsAllowed))
    }

    public func extend(rendererBuilder: HtmlRenderer.Builder) {
        rendererBuilder._appendNodeRendererFactory(HtmlFactoryImpl(allowedTypes))
    }

    public func extend(rendererBuilder: TextContentRenderer.Builder) {
        rendererBuilder._appendNodeRendererFactory(TextContentFactoryImpl(allowedTypes))
    }

    public func extend(rendererBuilder: MarkdownRenderer.Builder) {
        rendererBuilder._appendNodeRendererFactory(MarkdownFactoryImpl())
    }

    private static func validateTypeAndTitle(_ type: String, _ title: String) {
        precondition(!type.isEmpty, "Type must not be empty")
        // 解析正则([a-zA-Z]+)只认 ASCII 字母;非 ASCII 字母(如 Ä)即使大写校验
        // 通过也永远无法命中解析,必须在此拒绝。
        precondition(
            type.allSatisfy { $0.isASCII && $0.isLetter },
            "Type must contain only ASCII letters: \(type)")
        precondition(type == type.uppercased(), "Type must be uppercase: \(type)")
        precondition(!title.isEmpty, "Default title must not be empty: \(type)")
    }

    /// Builder for configuring the alerts extension.
    @available(
        *, deprecated,
        message: "use AlertsExtension(allowedTypes:allowsCustomTitles:allowsNestedAlerts:)")
    public final class Builder {
        var allowedTypes: [String: String] = AlertsExtension.standardTypes
        var customTitlesAllowed = false
        var nestedAlertsAllowed = false

        public init() {}

        /// Sets which alert types will be recognized and parsed into `Alert` blocks,
        /// completely overwriting any previous configuration.
        ///
        /// By default, `AlertsExtension.standardTypes` are used.
        ///
        /// - Parameter allowedTypes: A map of alert type to the default title for that type.
        ///   Must not be empty or contain any empty keys or values. Additionally, all alert
        ///   types must be uppercase.
        @discardableResult
        public func setAllowedTypes(_ allowedTypes: [String: String]) -> Builder {
            precondition(!allowedTypes.isEmpty, "allowedTypes must not be empty")

            for (key, value) in allowedTypes {
                Builder.validateTypeAndTitle(key, value)
            }

            self.allowedTypes = allowedTypes
            return self
        }

        /// Adds a custom alert type with a default title.
        ///
        /// This can also be used to override the default title of standard GFM types (e.g., for
        /// localization).
        @discardableResult
        public func addCustomType(_ type: String, _ title: String) -> Builder {
            Builder.validateTypeAndTitle(type, title)
            allowedTypes[type] = title
            return self
        }

        /// Allows or disallows custom titles on alerts. Inline formatting is supported within
        /// these titles.
        @discardableResult
        public func allowCustomTitles(_ allow: Bool) -> Builder {
            customTitlesAllowed = allow
            return self
        }

        /// Allows or disallows parsing alerts within non-root blocks (`Document`).
        ///
        /// When disallowed, if an alert appears within another block, it will be parsed as a
        /// regular `BlockQuote`.
        ///
        /// Note that even when this is allowed, `Parser.Configuration.maxOpenBlockParsers` will
        /// be respected.
        @discardableResult
        public func allowNestedAlerts(_ allow: Bool) -> Builder {
            nestedAlertsAllowed = allow
            return self
        }

        /// - Returns: a configured `Extension`
        public func build() -> any Extension {
            AlertsExtension(
                allowedTypes: allowedTypes,
                allowsCustomTitles: customTitlesAllowed,
                allowsNestedAlerts: nestedAlertsAllowed)
        }

        static func validateTypeAndTitle(_ type: String, _ title: String) {
            AlertsExtension.validateTypeAndTitle(type, title)
        }
    }
}

private struct HtmlFactoryImpl: HtmlNodeRendererFactory {
    let allowedTypes: [String: String]
    init(_ allowedTypes: [String: String]) { self.allowedTypes = allowedTypes }

    func create(_ context: any HtmlNodeRendererContext) -> NodeRenderer {
        AlertHtmlNodeRenderer(context, allowedTypes)
    }
}

private struct TextContentFactoryImpl: TextContentNodeRendererFactory {
    let allowedTypes: [String: String]
    init(_ allowedTypes: [String: String]) { self.allowedTypes = allowedTypes }

    func create(_ context: any TextContentNodeRendererContext) -> NodeRenderer {
        AlertTextContentNodeRenderer(context, allowedTypes)
    }
}

private struct MarkdownFactoryImpl: MarkdownNodeRendererFactory {
    func create(_ context: any MarkdownNodeRendererContext) -> NodeRenderer {
        AlertMarkdownNodeRenderer(context)
    }

    var specialCharacters: Set<Character> { [] }
}
