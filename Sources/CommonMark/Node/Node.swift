/// The base class of all CommonMark AST nodes (`Block` and inlines).
///
/// A node can have multiple children, and a parent (except for the root node).
///
/// 移植自 org.commonmark.node.Node。
/// 引用说明:树所有权自根向下(`firstChild`/`lastChild`/`next` 强引用),
/// `parent` 与 `previous` 为 weak,避免双向链表循环引用。
open class Node {

    public internal(set) weak var parent: Node?
    public internal(set) var firstChild: Node?
    public internal(set) var lastChild: Node?
    public internal(set) weak var previous: Node?
    public internal(set) var next: Node?
    private var sourceSpansStorage: [SourceSpan]?

    public init() {}

    open func accept(_ visitor: Visitor) {
        // Java 抽象方法;子类必须重写
        preconditionFailure("accept must be overridden by subclass")
    }

    func setParent(_ parent: Node?) {
        self.parent = parent
    }

    public func appendChild(_ child: Node) {
        child.unlink()
        child.setParent(self)
        if let last = lastChild {
            last.next = child
            child.previous = last
        } else {
            firstChild = child
        }
        lastChild = child
    }

    public func prependChild(_ child: Node) {
        child.unlink()
        child.setParent(self)
        if let first = firstChild {
            first.previous = child
            child.next = first
            firstChild = child
        } else {
            firstChild = child
            lastChild = child
        }
    }

    public func unlink() {
        if let prev = previous {
            prev.next = next
        } else if let parent = parent {
            parent.firstChild = next
        }
        if let next = next {
            next.previous = previous
        } else if let parent = parent {
            parent.lastChild = previous
        }
        parent = nil
        next = nil
        previous = nil
    }

    /// Inserts the `sibling` node after `self`.
    public func insertAfter(_ sibling: Node) {
        sibling.unlink()
        sibling.next = next
        if let after = sibling.next {
            after.previous = sibling
        }
        sibling.previous = self
        next = sibling
        sibling.setParent(parent)
        if sibling.next == nil {
            parent?.lastChild = sibling
        }
    }

    /// Inserts the `sibling` node before `self`.
    public func insertBefore(_ sibling: Node) {
        sibling.unlink()
        sibling.previous = previous
        if let before = sibling.previous {
            before.next = sibling
        }
        sibling.next = self
        previous = sibling
        sibling.setParent(parent)
        if sibling.previous == nil {
            parent?.firstChild = sibling
        }
    }

    /// The source spans of this node if included by the parser, an empty list otherwise
    public var sourceSpans: [SourceSpan] {
        sourceSpansStorage ?? []
    }

    /// Replace the current source spans with the provided list.
    public func setSourceSpans(_ spans: [SourceSpan]) {
        sourceSpansStorage = spans.isEmpty ? nil : spans
    }

    /// Add a source span to the end of the list.
    public func addSourceSpan(_ sourceSpan: SourceSpan) {
        if sourceSpansStorage == nil {
            sourceSpansStorage = []
        }
        sourceSpansStorage!.append(sourceSpan)
    }

    /// Java `toStringAttributes()`(protected)
    open var toStringAttributes: String { "" }

    /// Java `toString()`:"ClassName{attributes}"
    open var description: String {
        "\(String(describing: type(of: self))){\(toStringAttributes)}"
    }
}
