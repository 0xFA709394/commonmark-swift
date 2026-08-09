/// A delimiter run is one or more of the same delimiter character, e.g. `***`.
///
/// 移植自 org.commonmark.parser.delimiter.DelimiterRun
public protocol DelimiterRun {
    /// whether this can open a delimiter
    var canOpen: Bool { get }

    /// whether this can close a delimiter
    var canClose: Bool { get }

    /// the number of characters in this delimiter run (that are left for processing)
    var length: Int { get }

    /// the number of characters originally in this delimiter run; at the start of processing,
    /// this is the same as `length`
    var originalLength: Int { get }

    /// the innermost opening delimiter, e.g. for `***` this is the last `*`
    var opener: Text { get }

    /// the innermost closing delimiter, e.g. for `***` this is the first `*`
    var closer: Text { get }

    /// Get the opening delimiter nodes for the specified length of delimiters. Length must be
    /// between 1 and `length`.
    ///
    /// For example, for a delimiter run `***`, calling this with 1 would return the last `*`.
    /// Calling it with 2 would return the second last `*` and the last `*`.
    func getOpeners(_ length: Int) -> [Text]

    /// Get the closing delimiter nodes for the specified length of delimiters. Length must be
    /// between 1 and `length`.
    ///
    /// For example, for a delimiter run `***`, calling this with 1 would return the first `*`.
    /// Calling it with 2 would return the first `*` and the second `*`.
    func getClosers(_ length: Int) -> [Text]
}
