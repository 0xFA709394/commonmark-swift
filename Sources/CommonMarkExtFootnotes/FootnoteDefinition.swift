#if !COCOAPODS
import CommonMark
#endif

/// A footnote definition, e.g.:
///
///     [^foo]: This is the footnote text
///
/// The `label` is the text in brackets after `^`, so `foo` in the example. The contents of the
/// footnote are child nodes of the definition, a `Paragraph` in the example.
///
/// Footnote definitions are parsed even if there's no corresponding `FootnoteReference`.
///
/// 移植自 org.commonmark.ext.footnotes.FootnoteDefinition
public final class FootnoteDefinition: CustomBlock {

    public let label: String

    public init(_ label: String) {
        self.label = label
    }
}
