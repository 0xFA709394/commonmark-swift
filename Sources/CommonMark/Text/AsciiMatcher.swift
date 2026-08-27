/// Char matcher that can match ASCII characters efficiently.
///
/// 移植自 org.commonmark.text.AsciiMatcher(Java 用 BitSet,这里用 Set<Character>)。
public struct AsciiMatcher: CharMatcher {
    private let set: Set<Character>

    private init(_ set: Set<Character>) {
        self.set = set
    }

    public func matches(_ c: Character) -> Bool {
        set.contains(c)
    }

    public func newBuilder() -> Builder {
        Builder(set)
    }

    public static func builder() -> Builder {
        Builder(Set())
    }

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
