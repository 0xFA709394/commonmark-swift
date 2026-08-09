/// A block that extensions can subclass to define custom blocks (not part of the core
/// specification).
open class CustomBlock: Block {
    open override func accept(_ visitor: Visitor) {
        visitor.visit(self)
    }
}
