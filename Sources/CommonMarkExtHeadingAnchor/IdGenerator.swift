import Foundation

/// Generates strings to be used as identifiers.
///
/// Create an instance with `IdGenerator(defaultId:prefix:suffix:)`.
///
/// 移植自 org.commonmark.ext.heading.anchor.IdGenerator
public final class IdGenerator {
    /// Java: "[\\w\\-_]+" + UNICODE_CHARACTER_CLASS(NSRegularExpression/ICU 默认 Unicode 感知)
    private let allowedCharacters = try! NSRegularExpression(pattern: "[\\w\\-_]+")
    private var identityMap: [String: Int] = [:]
    /// 已分配(已返回)的完整 id 集合,用于冲突重试。
    ///
    /// 偏差说明:Java 版只按规范化文本计数,`-N` 后缀结果不回填,导致
    /// `# Header` / `# Header` / `# Header-1` 中后两个 id 都是 `header-1`;
    /// Swift 版记录所有已分配 id,冲突时递增后缀重试,保证同一实例内 id 唯一。
    private var assignedIds: Set<String> = []
    private let prefix: String
    private let suffix: String
    private let defaultIdentifier: String

    public init(defaultId: String = "id", prefix: String = "", suffix: String = "") {
        self.defaultIdentifier = defaultId
        self.prefix = prefix
        self.suffix = suffix
    }

    private init(_ builder: Builder) {
        self.defaultIdentifier = builder.defaultIdentifier
        self.prefix = builder.prefix
        self.suffix = builder.suffix
    }

    /// a new builder with default arguments
    @available(*, deprecated, message: "use IdGenerator(defaultId:prefix:suffix:)")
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
    public func generateID(for text: String?) -> String {
        var normalizedIdentity = text != nil ? normalizeText(text!) : defaultIdentifier

        if normalizedIdentity.isEmpty {
            normalizedIdentity = defaultIdentifier
        }

        var count = identityMap[normalizedIdentity] ?? 0
        var id =
            count == 0
            ? prefix + normalizedIdentity + suffix
            : prefix + normalizedIdentity + "-" + "\(count)" + suffix
        // 生成的 id 可能已被占用(例如后缀结果与显式标题文本冲突),递增后缀重试
        while assignedIds.contains(id) {
            count += 1
            id = prefix + normalizedIdentity + "-" + "\(count)" + suffix
        }
        identityMap[normalizedIdentity] = count + 1
        assignedIds.insert(id)
        return id
    }

    @available(*, deprecated, renamed: "generateID(for:)")
    public func generateId(_ text: String?) -> String {
        generateID(for: text)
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
