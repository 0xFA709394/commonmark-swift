/// A fenced code block, e.g.:
///
///     ```
///     foo
///     bar
///     ```
///
/// See [CommonMark Spec](https://spec.commonmark.org/0.31.2/#fenced-code-blocks)
open class FencedCodeBlock: Block {

    /// the fence character that was used, e.g. `` ` `` or `~`, if available, or nil otherwise
    public var fenceCharacter: String?

    /// the length of the opening fence if available, or nil otherwise.
    /// Java 版 setter 校验 < 3 抛 IllegalArgumentException;Swift 用 precondition。
    public var openingFenceLength: Int? {
        willSet {
            if let newValue = newValue {
                precondition(newValue >= 3, "openingFenceLength needs to be >= 3")
            }
            FencedCodeBlock.checkFenceLengths(newValue, closingFenceLength)
        }
    }

    /// the length of the closing fence if available, or nil otherwise
    public var closingFenceLength: Int? {
        willSet {
            if let newValue = newValue {
                precondition(newValue >= 3, "closingFenceLength needs to be >= 3")
            }
            FencedCodeBlock.checkFenceLengths(openingFenceLength, newValue)
        }
    }

    public var fenceIndent = 0

    /// See [CommonMark spec](https://spec.commonmark.org/0.31.2/#info-string)
    public var info: String?

    public var literal: String?

    open override func accept(_ visitor: Visitor) {
        visitor.visit(self)
    }

    private static func checkFenceLengths(_ openingFenceLength: Int?, _ closingFenceLength: Int?) {
        if let opening = openingFenceLength, let closing = closingFenceLength {
            precondition(
                closing >= opening,
                "fence lengths required to be: closingFenceLength >= openingFenceLength")
        }
    }
}
