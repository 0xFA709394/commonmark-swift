/// Utility class for working with multiple `Node`s.
///
/// 移植自 org.commonmark.node.Nodes
public enum Nodes {

    /// The nodes between (not including) start and end.
    public static func between(_ start: Node, _ end: Node) -> NodeSequence {
        NodeSequence(first: start.next, end: end)
    }

    public struct NodeSequence: Sequence {
        fileprivate let first: Node?
        fileprivate let end: Node

        public func makeIterator() -> NodeIterator {
            NodeIterator(first: first, end: end)
        }
    }

    public struct NodeIterator: IteratorProtocol {
        private var node: Node?
        private let end: Node

        fileprivate init(first: Node?, end: Node) {
            self.node = first
            self.end = end
        }

        public mutating func next() -> Node? {
            guard let current = node, current !== end else { return nil }
            node = current.next
            return current
        }
    }
}
