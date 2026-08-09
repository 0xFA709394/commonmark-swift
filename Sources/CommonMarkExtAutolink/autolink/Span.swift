/// A reference to a piece of the input text, either a link (see `LinkSpan`) or plain text.
///
/// 移植自 org.nibor.autolink.Span / LinkSpan 与 internal 实现
/// (autolink-java 0.12.0;接口 + 实现合并为 struct)
protocol Span {
    /// begin index (inclusive) in the original input that this link starts at
    var beginIndex: Int { get }

    /// end index (exclusive) in the original input that this link ends at
    var endIndex: Int { get }
}

struct SpanImpl: Span {
    let beginIndex: Int
    let endIndex: Int
}

struct LinkSpan: Span {
    let type: LinkType
    let beginIndex: Int
    let endIndex: Int
}
