/// Block nodes such as paragraphs, list blocks, code blocks etc.
///
/// 移植自 org.commonmark.node.Block。
/// 偏差说明:Java 的 `Block getParent()`(协变返回)对应 Swift 计算属性 `blockParent`;
/// `parent` 保持 `Node?` 类型。
open class Block: Node {

    /// Java `Block.getParent()`:父节点(必然也是 Block,解析器保证;手工构造非法树时为 nil)
    open var blockParent: Block? {
        parent as? Block
    }

    override func setParent(_ parent: Node?) {
        // Java: IllegalArgumentException("Parent of block must also be block (can not be inline)")
        precondition(parent is Block, "Parent of block must also be block (can not be inline)")
        super.setParent(parent)
    }
}
