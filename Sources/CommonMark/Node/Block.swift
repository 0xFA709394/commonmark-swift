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
        // Java: `if (parent != null && !(parent instanceof Block)) throw IllegalArgumentException`
        // —— nil 是合法的(无父节点的兄弟链插入、unlink 等);Swift 的 `nil is Block` 为 false,
        // 必须显式放行,否则对脱离树的 Block 做兄弟插入会陷阱。
        precondition(parent == nil || parent is Block, "Parent of block must also be block (can not be inline)")
        super.setParent(parent)
    }
}
