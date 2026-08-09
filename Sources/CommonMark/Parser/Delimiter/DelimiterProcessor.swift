/// Custom delimiter processor for additional delimiters besides `_` and `*`.
///
/// Note that implementations of this need to be thread-safe, the same instance may be used by
/// multiple parsers.
///
/// 移植自 org.commonmark.parser.delimiter.DelimiterProcessor
public protocol DelimiterProcessor {
    /// the character that marks the beginning of a delimited node, must not clash with any
    /// built-in special characters
    var openingCharacter: Character { get }

    /// the character that marks the ending of a delimited node, must not clash with any
    /// built-in special characters. Note that for a symmetric delimiter such as "*", this is
    /// the same as the opening.
    var closingCharacter: Character { get }

    /// Minimum number of delimiter characters that are needed to activate this. Must be at least 1.
    var minLength: Int { get }

    /// Process the delimiter runs.
    ///
    /// The processor can examine the runs and the nodes and decide if it wants to process or not.
    /// If not, it should not change any nodes and return 0. If yes, it should do the processing
    /// (wrapping nodes, etc) and then return how many delimiters were used.
    ///
    /// Note that removal (unlinking) of the used delimiter `Text` nodes is done by the caller.
    ///
    /// When a node is created, it is expected to be inserted directly after
    /// `DelimiterRun.opener`, which is what `Text.insertAfter` on that node does. The parser
    /// looks for the created node there to know how deeply nested it is, so that
    /// `Parser.Builder.maxInlineNesting` can limit it.
    ///
    /// - Returns: how many delimiters were used; must not be greater than length of either
    ///   opener or closer
    func process(_ openingRun: DelimiterRun, _ closingRun: DelimiterRun) -> Int
}
