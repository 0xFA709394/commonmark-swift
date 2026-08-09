/// Matcher interface for `Character` values.
///
/// 移植自 org.commonmark.text.CharMatcher。注意与 Java 一致:匹配在码元/单字符层面,
/// 不支持增补字符的判定(见 AsciiMatcher)。
public protocol CharMatcher {
    func matches(_ c: Character) -> Bool
}
