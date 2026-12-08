/// Char matcher that can match ASCII characters efficiently.
///
/// 移植自 org.commonmark.text.AsciiMatcher(Java 用 BitSet,这里用 Set<Character>)。
public struct AsciiMatcher: CharMatcher {
    private var set: Set<Character>

    public init() {
        set = []
    }

    public init(_ matcher: AsciiMatcher) {
        set = matcher.set
    }

    public init(_ characters: some Sequence<Character>) {
        var set: Set<Character> = []
        for character in characters {
            precondition(character.isASCII, "Can only match ASCII characters")
            set.insert(character)
        }
        self.set = set
    }

    public func matches(_ c: Character) -> Bool {
        set.contains(c)
    }

    /// Return a matcher that also includes `character`.
    public func including(_ character: Character) -> AsciiMatcher {
        precondition(character.isASCII, "Can only match ASCII characters")
        var copy = self
        copy.set.insert(character)
        return copy
    }

    /// Return a matcher that also includes every character in `characters`.
    public func including(_ characters: some Sequence<Character>) -> AsciiMatcher {
        var copy = self
        for character in characters {
            precondition(character.isASCII, "Can only match ASCII characters")
            copy.set.insert(character)
        }
        return copy
    }

    /// Return a matcher that also includes an inclusive ASCII range.
    public func including(range from: Character, through toInclusive: Character) -> AsciiMatcher {
        guard let fromValue = from.asciiValue, let toValue = toInclusive.asciiValue else {
            preconditionFailure("Can only match ASCII characters")
        }
        guard fromValue <= toValue else { return self }

        var copy = self
        var value = fromValue
        while true {
            copy.set.insert(Character(Unicode.Scalar(value)))
            if value == toValue { break }
            value += 1
        }
        return copy
    }

    @available(*, deprecated, message: "use including methods instead")
    public func newBuilder() -> Builder {
        Builder(set)
    }

    @available(*, deprecated, message: "use AsciiMatcher() and including methods instead")
    public static func builder() -> Builder {
        Builder(Set())
    }

    @available(*, deprecated, renamed: "AsciiMatcher.init(_:)")
    public static func builder(_ matcher: AsciiMatcher) -> Builder {
        Builder(matcher.set)
    }

    public final class Builder {
        private var set: Set<Character>

        fileprivate init(_ set: Set<Character>) {
            self.set = set
        }

        @discardableResult
        public func c(_ c: Character) -> Builder {
            precondition(c.isASCII, "Can only match ASCII characters")
            set.insert(c)
            return self
        }

        @discardableResult
        public func anyOf(_ s: String) -> Builder {
            for c in s {
                _ = self.c(c)
            }
            return self
        }

        @discardableResult
        public func anyOf(_ characters: Set<Character>) -> Builder {
            for c in characters {
                _ = self.c(c)
            }
            return self
        }

        @discardableResult
        public func range(_ from: Character, _ toInclusive: Character) -> Builder {
            guard let fromValue = from.asciiValue, let toValue = toInclusive.asciiValue else {
                preconditionFailure("Can only match ASCII characters")
            }
            // Java `for (char c = from; c <= toInclusive; c++)`:反向区间为空。
            // 不加防护时 UInt8 自增会在 debug 溢出陷阱、release 环绕出一整段错误区间。
            guard fromValue <= toValue else { return self }
            var value = fromValue
            while true {
                _ = c(Character(Unicode.Scalar(value)))
                if value == toValue { break }
                value += 1
            }
            return self
        }

        public func build() -> AsciiMatcher {
            AsciiMatcher(set)
        }
    }
}
