#if !COCOAPODS
import CommonMark
#endif

/// A footnote reference, e.g. `[^foo]` in `Some text with a footnote[^foo]`
///
/// The `label` is the text within brackets after `^`, so `foo` in the example. It needs to
/// match the label of a corresponding `FootnoteDefinition` for the footnote to be parsed.
///
/// 移植自 org.commonmark.ext.footnotes.FootnoteReference
public final class FootnoteReference: CustomNode {
    public let label: String

    public init(_ label: String) {
        self.label = label
    }
}
