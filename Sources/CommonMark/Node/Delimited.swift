/// A node that uses delimiters in the source form (e.g. `*bold*`).
///
/// 移植自 org.commonmark.node.Delimited
public protocol Delimited {
    /// the opening (beginning) delimiter, e.g. `*`
    var openingDelimiter: String? { get }

    /// the closing (ending) delimiter, e.g. `*`
    var closingDelimiter: String? { get }
}
