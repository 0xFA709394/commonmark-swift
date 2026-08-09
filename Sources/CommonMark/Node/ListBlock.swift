/// A list block like `BulletList` or `OrderedList`.
open class ListBlock: Block {

    /// whether this list is tight or loose
    /// See [CommonMark Spec for tight lists](https://spec.commonmark.org/0.31.2/#tight)
    public var tight = false
}
