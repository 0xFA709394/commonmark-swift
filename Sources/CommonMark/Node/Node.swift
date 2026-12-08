/// The base class of all CommonMark AST nodes (`Block` and inlines).
///
/// A node can have multiple children, and a parent (except for the root node).
///
/// 移植自 org.commonmark.node.Node。
/// 引用说明:树所有权自根向下(`firstChild`/`lastChild`/`next` 强引用),
/// `parent` 与 `previous` 为 weak,避免双向链表循环引用。
///
/// `CustomStringConvertible` 使 `description`(Java `toString()`)对字符串插值、
/// `String(describing:)`、`print` 均生效;协议见证对 open 属性走类动态分发,
/// 子类 override 仍有效。
open class Node: CustomStringConvertible {

    public internal(set) weak var parent: Node?
    public internal(set) var firstChild: Node?
    public internal(set) var lastChild: Node?
    public internal(set) weak var previous: Node?
    public internal(set) var next: Node?
    private var sourceSpansStorage: [SourceSpan]?

    public init() {}

    /// 迭代拆除整棵子树,避免 dealloc 级联递归。
    ///
    /// 病态输入会产生极宽的兄弟链(40k 同层 inline 节点)或极深的父子链
    /// (`maxInlineNesting` 被禁用时 50k 层嵌套)。此时编译器生成的属性释放会沿
    /// `next`/`firstChild` 强引用形成 deinit 嵌套递归,在栈较小的环境(如 iOS
    /// 模拟器多测试 bundle 同进程运行)溢出崩溃(SIGSEGV)。Java 依赖 GC 无此问题。
    ///
    /// 这里用显式栈迭代拆除:每个节点出栈前其所有强引用链接已置 nil,被释放时
    /// 不再级联。不变式:断开任何强引用前,目标节点必仍被显式栈或未断开的链持有。
    /// 仍被外部持有的节点(如求值中的临时引用)跳过不拆,保证其可见的子树结构完整。
    deinit {
        var stack: [Node] = []
        if let firstChild { stack.append(firstChild) }
        if let next { stack.append(next) }
        self.firstChild = nil
        self.lastChild = nil
        self.next = nil
        while var node = stack.popLast() {
            // 强引用计数为 1(仅剩栈绑定)即树内独占,才可拆链;
            // 否则节点仍被外部持有,保留其链接完整。
            guard isKnownUniquelyReferenced(&node) else { continue }
            if let first = node.firstChild { stack.append(first) }
            if let next = node.next { stack.append(next) }
            node.firstChild = nil
            node.lastChild = nil
            node.next = nil
        }
    }

    open func accept(_ visitor: Visitor) {
        // Java 抽象方法;子类必须重写
        preconditionFailure("accept must be overridden by subclass")
    }

    func setParent(_ parent: Node?) {
        self.parent = parent
    }

    public func appendChild(_ child: Node) {
        precondition(child !== self, "Cannot append a node as a child of itself")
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
        precondition(child !== self, "Cannot prepend a node as a child of itself")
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
        // 自插入会形成 next 强引用自环,ARC 无法回收(Java GC 可回收孤岛,无此问题)
        precondition(sibling !== self, "Cannot insert a node after itself")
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
        precondition(sibling !== self, "Cannot insert a node before itself")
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

    /// The source spans of this node if included by the parser, an empty list otherwise.
    public var sourceSpans: [SourceSpan] {
        get {
            sourceSpansStorage ?? []
        }
        set {
            sourceSpansStorage = newValue.isEmpty ? nil : newValue
        }
    }

    @available(*, deprecated, renamed: "sourceSpans")
    public func setSourceSpans(_ spans: [SourceSpan]) {
        sourceSpans = spans
    }

    /// Append a source span to the end of the list.
    public func appendSourceSpan(_ sourceSpan: SourceSpan) {
        if sourceSpansStorage == nil {
            sourceSpansStorage = []
        }
        sourceSpansStorage!.append(sourceSpan)
    }

    @available(*, deprecated, renamed: "appendSourceSpan(_:)")
    public func addSourceSpan(_ sourceSpan: SourceSpan) {
        appendSourceSpan(sourceSpan)
    }

    /// Attributes included in `description` for debugging.
    open var descriptionAttributes: String { toStringAttributes }

    @available(*, deprecated, renamed: "descriptionAttributes")
    open var toStringAttributes: String { "" }

    /// "ClassName{attributes}"
    open var description: String {
        "\(String(describing: type(of: self))){\(descriptionAttributes)}"
    }
}
