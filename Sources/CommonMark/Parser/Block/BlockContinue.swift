/// Result object for continuing parsing of a block.
///
/// 移植自 org.commonmark.parser.block.BlockContinue 与 org.commonmark.internal.BlockContinueImpl
/// (Java 的 public 接口类 + internal 实现类合并为枚举;nil 表示不匹配)。
public enum BlockContinue {
    /// Continue parsing at the specified index (UTF-16 offset).
    case atIndex(Int)

    /// Continue parsing at the specified column (for tab handling).
    case atColumn(Int)

    /// The block is complete and consumes no further lines.
    case finished
}

/// 旧静态工厂,保留为兼容转发(等价直接返回对应 case;不匹配时返回 nil)。
///
/// `atIndex(_:)`/`atColumn(_:)` 与 enum case 同名同签名:必须标 `@_disfavoredOverload`,
/// 否则在 `BlockContinue?` 语境下重载解析恒选中静态方法( deprecation warning 无法消除)、
/// 转发体 `.atIndex(...)` 会选中自身造成无限递归,且无语境的 `BlockContinue.atIndex(x)` 直接
/// 报 ambiguous 错误。标记后 case 恒优先,旧写法静默落到 case 上,语义不变。
@available(*, deprecated, message: "直接返回 enum case;不匹配时返回 nil")
extension BlockContinue {
    public static func none() -> BlockContinue? {
        nil
    }

    @_disfavoredOverload
    public static func atIndex(_ newIndex: Int) -> BlockContinue? {
        .atIndex(newIndex)
    }

    @_disfavoredOverload
    public static func atColumn(_ newColumn: Int) -> BlockContinue? {
        .atColumn(newColumn)
    }

    public static func finished() -> BlockContinue? {
        .finished
    }
}
