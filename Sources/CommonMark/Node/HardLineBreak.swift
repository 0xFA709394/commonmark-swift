/// A hard line break, e.g.:
///
///     line\
///     break
///
/// See [CommonMark Spec](https://spec.commonmark.org/0.31.2/#hard-line-breaks)
open class HardLineBreak: Node {
    open override func accept(_ visitor: Visitor) {
        visitor.visit(self)
    }
}
