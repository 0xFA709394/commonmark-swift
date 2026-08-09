/// The root block of a document, containing the top-level blocks.
open class Document: Block {
    open override func accept(_ visitor: Visitor) {
        visitor.visit(self)
    }
}
