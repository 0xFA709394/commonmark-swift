/// A list of source spans that can be added to. Takes care of merging adjacent source spans.
///
/// 移植自 org.commonmark.node.SourceSpans
public final class SourceSpans {

    private var sourceSpans: [SourceSpan]?

    public static func empty() -> SourceSpans {
        SourceSpans()
    }

    private init() {}

    public func getSourceSpans() -> [SourceSpan] {
        sourceSpans ?? []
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

        if sourceSpans == nil {
            sourceSpans = []
        }

        if sourceSpans!.isEmpty {
            sourceSpans!.append(contentsOf: other)
        } else {
            let lastIndex = sourceSpans!.count - 1
            let a = sourceSpans![lastIndex]
            let b = other[0]
            if a.inputIndex + a.length == b.inputIndex {
                sourceSpans![lastIndex] = SourceSpan.of(
                    a.lineIndex,
                    a.columnIndex,
                    a.inputIndex,
                    a.length + b.length)
                sourceSpans!.append(contentsOf: other.dropFirst())
            } else {
                sourceSpans!.append(contentsOf: other)
            }
        }
    }
}
