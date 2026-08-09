/// A paragraph block, contains inline nodes such as `Text`
///
/// See [CommonMark Spec](https://spec.commonmark.org/0.31.2/#paragraphs)
open class Paragraph: Block {
    open override func accept(_ visitor: Visitor) {
        visitor.visit(self)
    }
}
