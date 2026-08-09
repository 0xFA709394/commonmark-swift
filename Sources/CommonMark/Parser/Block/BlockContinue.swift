/// Result object for continuing parsing of a block, see static methods for constructors.
///
/// 移植自 org.commonmark.parser.block.BlockContinue 与 org.commonmark.internal.BlockContinueImpl
/// (Java 的 public 接口类 + internal 实现类合并为一个 struct;nil 表示 none)。
public struct BlockContinue {
    let newIndex: Int
    let newColumn: Int
    let finalize: Bool

    private init(newIndex: Int, newColumn: Int, finalize: Bool) {
        self.newIndex = newIndex
        self.newColumn = newColumn
        self.finalize = finalize
    }

    public static func none() -> BlockContinue? {
        nil
    }

    public static func atIndex(_ newIndex: Int) -> BlockContinue? {
        BlockContinue(newIndex: newIndex, newColumn: -1, finalize: false)
    }

    public static func atColumn(_ newColumn: Int) -> BlockContinue? {
        BlockContinue(newIndex: -1, newColumn: newColumn, finalize: false)
    }

    public static func finished() -> BlockContinue? {
        BlockContinue(newIndex: -1, newColumn: -1, finalize: true)
    }
}
