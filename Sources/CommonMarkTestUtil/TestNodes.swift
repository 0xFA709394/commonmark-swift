#if !COCOAPODS
import CommonMark
#endif

/// 测试辅助:节点查找/枚举(供各扩展测试 target 复用;
/// 对应 commonmark 核心测试中的 org.commonmark.test.Nodes)
public enum TestNodes {

    public static func getChildren(_ parent: Node) -> [Node] {
        var children: [Node] = []
        var child = parent.firstChild
        while let current = child {
            children.append(current)
            child = current.next
        }
        return children
    }

    /// Recursively try to find a node with the given type within the children of the specified
    /// node.
    public static func tryFind<T>(_ parent: Node, _ nodeClass: T.Type) -> T? {
        var node = parent.firstChild
        while let current = node {
            let next = current.next
            if let match = current as? T {
                return match
            }
            if let result = tryFind(current, nodeClass) {
                return result
            }
            node = next
        }
        return nil
    }

    /// Recursively try to find a node with the given type; crash if not found.
    public static func find<T>(_ parent: Node, _ nodeClass: T.Type) -> T {
        guard let result: T = tryFind(parent, nodeClass) else {
            fatalError("Could not find a \(nodeClass) node in \(parent)")
        }
        return result
    }
}
