/// Whether to include `SourceSpan` or not while parsing, see
/// `Parser.Builder.includeSourceSpans(_:)`.
///
/// 移植自 org.commonmark.parser.IncludeSourceSpans
public enum IncludeSourceSpans {
    /// Do not include source spans.
    case none
    /// Include source spans on `Block` nodes.
    case blocks
    /// Include source spans on block nodes and inline nodes.
    case blocksAndInlines
}
