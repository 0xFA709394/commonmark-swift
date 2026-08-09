import Foundation

/// Generates strings to be used as identifiers.
///
/// Use `IdGenerator.builder()` to create an instance.
///
/// 移植自 org.commonmark.ext.heading.anchor.IdGenerator
public final class IdGenerator {
    /// Java: "[\\w\\-_]+" + UNICODE_CHARACTER_CLASS(NSRegularExpression/ICU 默认 Unicode 感知)
    private let allowedCharacters = try! NSRegularExpression(pattern: "[\\w\\-_]+")
    private var identityMap: [String: Int] = [:]
    private let prefix: String
    private let suffix: String
    private let defaultIdentifier: String

    private init(_ builder: Builder) {
        self.defaultIdentifier = builder.defaultIdentifier
        self.prefix = builder.prefix
        self.suffix = builder.suffix
    }

    /// a new builder with default arguments
    public static func builder() -> Builder {
        Builder()
    }

    /// Generate an ID based on the provided text and previously generated IDs.
    ///
    /// This method is not thread safe, concurrent calls can end up with non-unique identifiers.
    ///
    /// - Parameter text: Text that the identifier should be based on. Will be normalised, then
    ///   used to generate the identifier.
    /// - Returns: `text` if this is the first instance that the `text` has been passed to the
    ///   method. Otherwise, `text + "-" + X` will be returned, where X is the number of times
    ///   that `text` has previously been passed in. If `text` is empty, the default identifier
    ///   given in the constructor will be used.
    public func generateId(_ text: String?) -> String {
        var normalizedIdentity = text != nil ? normalizeText(text!) : defaultIdentifier

        if normalizedIdentity.isEmpty {
            normalizedIdentity = defaultIdentifier
        }

        if let currentCount = identityMap[normalizedIdentity] {
            identityMap[normalizedIdentity] = currentCount + 1
            return prefix + normalizedIdentity + "-" + "\(currentCount)" + suffix
        } else {
            identityMap[normalizedIdentity] = 1
            return prefix + normalizedIdentity + suffix
        }
    }

    /// Assume we've been given a space separated text.
    private func normalizeText(_ text: String) -> String {
        let firstPassNormalising = text.lowercased().replacingOccurrences(of: " ", with: "-")

        var sb = ""
        let range = NSRange(location: 0, length: firstPassNormalising.utf16Count)
        for match in allowedCharacters.matches(in: firstPassNormalising, range: range) {
            sb.append(firstPassNormalising.utf16Substring(from: match.range.location, to: NSMaxRange(match.range)))
        }

        return sb
    }

    public final class Builder {
        var defaultIdentifier = "id"
        var prefix = ""
        var suffix = ""

        public init() {}

        public func build() -> IdGenerator {
            IdGenerator(self)
        }

        /// - Parameter defaultId: the default identifier to use in case the provided text is
        ///   empty or only contains unusable characters
        @discardableResult
        public func defaultId(_ defaultId: String) -> Builder {
            self.defaultIdentifier = defaultId
            return self
        }

        /// - Parameter prefix: the text to place before the generated identity
        @discardableResult
        public func prefix(_ prefix: String) -> Builder {
            self.prefix = prefix
            return self
        }

        /// - Parameter suffix: the text to place after the generated identity
        @discardableResult
        public func suffix(_ suffix: String) -> Builder {
            self.suffix = suffix
            return self
        }
    }
}
