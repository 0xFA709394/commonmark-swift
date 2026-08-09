/// A node that extensions can subclass to define custom nodes (not part of the core
/// specification).
open class CustomNode: Node {
    open override func accept(_ visitor: Visitor) {
        visitor.visit(self)
    }
}
