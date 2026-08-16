#if !COCOAPODS
import CommonMark
#endif

/// An ins node containing text and other inline nodes as children.
///
/// 移植自 org.commonmark.ext.ins.Ins
public final class Ins: CustomNode, Delimited {

    private static let delimiterValue = "++"

    public var openingDelimiter: String? { Ins.delimiterValue }
    public var closingDelimiter: String? { Ins.delimiterValue }
}
