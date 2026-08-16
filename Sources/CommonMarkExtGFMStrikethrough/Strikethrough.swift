#if !COCOAPODS
import CommonMark
#endif

/// A strikethrough node containing text and other inline nodes as children.
///
/// 移植自 org.commonmark.ext.gfm.strikethrough.Strikethrough
public final class Strikethrough: CustomNode, Delimited {

    public var delimiter: String?

    public init(_ delimiter: String?) {
        self.delimiter = delimiter
    }

    public var openingDelimiter: String? { delimiter }
    public var closingDelimiter: String? { delimiter }
}
