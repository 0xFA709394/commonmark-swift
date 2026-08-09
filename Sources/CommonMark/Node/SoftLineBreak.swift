/// A soft line break (as opposed to a `HardLineBreak`), e.g. between:
///
///     foo
///     bar
///
/// See [CommonMark Spec](https://spec.commonmark.org/0.31.2/#soft-line-breaks)
open class SoftLineBreak: Node {
    open override func accept(_ visitor: Visitor) {
        visitor.visit(self)
    }
}
