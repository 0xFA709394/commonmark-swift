/// A list of source spans that can be added to. Takes care of merging adjacent source spans.
///
/// 移植自 org.commonmark.node.SourceSpans
public final class SourceSpans {

    private var storage: [SourceSpan]?

    public init() {}

    @available(*, deprecated, renamed: "SourceSpans.init()")
    public static func empty() -> SourceSpans {
        SourceSpans()
    }

    /// 当前收集到的 source spans。
    public var sourceSpans: [SourceSpan] {
        storage ?? []
    }

    @available(*, deprecated, renamed: "sourceSpans")
    public func getSourceSpans() -> [SourceSpan] {
        sourceSpans
    }

    public func addAllFrom(_ nodes: some Sequence<Node>) {
        for node in nodes {
            addAll(node.sourceSpans)
        }
    }

    public func addAll(_ other: [SourceSpan]) {
        if other.isEmpty {
            return
        }

        if storage == nil {
            storage = []
        }

        if storage!.isEmpty {
            storage!.append(contentsOf: other)
        } else {
            let lastIndex = storage!.count - 1
            let a = storage![lastIndex]
            let b = other[0]
            if a.inputIndex + a.length == b.inputIndex {
                storage![lastIndex] = SourceSpan(lineIndex: a.lineIndex, columnIndex: a.columnIndex, inputIndex: a.inputIndex, length: a.length + b.length)
                storage!.append(contentsOf: other.dropFirst())
            } else {
                storage!.append(contentsOf: other)
            }
        }
    }
}
