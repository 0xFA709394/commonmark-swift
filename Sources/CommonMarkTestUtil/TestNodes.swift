#if !COCOAPODS
import CommonMark
#endif

/// 测试辅助:节点查找/枚举(供各扩展测试 target 复用;
/// 对应 commonmark 核心测试中的 org.commonmark.test.Nodes)
public enum TestNodes {

    public static func children(of parent: Node) -> [Node] {
        var children: [Node] = []
        var child = parent.firstChild
        while let current = child {
            children.append(current)
            child = current.next
        }
        return children
    }

    @available(*, deprecated, renamed: "children(of:)")
    public static func getChildren(_ parent: Node) -> [Node] {
        children(of: parent)
    }

    /// Recursively return the first descendant with the given type.
    public static func first<T>(_ nodeClass: T.Type, in parent: Node) -> T? {
        var node = parent.firstChild
        while let current = node {
            let next = current.next
            if let match = current as? T {
                return match
            }
            if let result = first(nodeClass, in: current) {
                return result
            }
            node = next
        }
        return nil
    }

    @available(*, deprecated, renamed: "first(_:in:)")
    public static func tryFind<T>(_ parent: Node, _ nodeClass: T.Type) -> T? {
        first(nodeClass, in: parent)
    }

    /// Recursively find a node with the given type; crash if not found.
    public static func find<T>(_ nodeClass: T.Type, in parent: Node) -> T {
        guard let result = first(nodeClass, in: parent) else {
            fatalError("Could not find a \(nodeClass) node in \(parent)")
        }
        return result
    }

    @available(*, deprecated, renamed: "find(_:in:)")
    public static func find<T>(_ parent: Node, _ nodeClass: T.Type) -> T {
        find(nodeClass, in: parent)
    }
}
