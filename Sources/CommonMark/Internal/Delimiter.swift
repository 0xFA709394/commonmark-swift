/// Delimiter (emphasis, strong emphasis or custom emphasis).
///
/// 移植自 org.commonmark.internal.Delimiter(双向链表节点)
/// 注意(Swift ARC 差异):Java 依赖 GC 处理长链;Swift ARC 对超长链表的级联 deinit
/// 是递归的,病态输入(10 万级分隔符)会栈溢出。因此移出链表的节点会断开其链接
/// (见 InlineParserImpl.removeDelimiter),使每个节点独立释放。
final class Delimiter: DelimiterRun {

    /// 注意:处理过程中会被移除元素(对应 Java `List<Text> characters` 的可变用法)
    var characters: [Text]
    let delimiterChar: Character
    let originalLengthValue: Int

    // Can open emphasis, see spec.
    private let canOpenValue: Bool

    // Can close emphasis, see spec.
    private let canCloseValue: Bool

    var previous: Delimiter?
    var next: Delimiter?

    init(
        _ characters: [Text],
        _ delimiterChar: Character,
        _ canOpen: Bool,
        _ canClose: Bool,
        _ previous: Delimiter?
    ) {
        self.characters = characters
        self.delimiterChar = delimiterChar
        self.canOpenValue = canOpen
        self.canCloseValue = canClose
        self.previous = previous
        self.originalLengthValue = characters.count
    }

    var canOpen: Bool { canOpenValue }

    var canClose: Bool { canCloseValue }

    var length: Int { characters.count }

    var originalLength: Int { originalLengthValue }

    var opener: Text {
        characters[characters.count - 1]
    }

    var closer: Text {
        characters[0]
    }

    func getOpeners(_ length: Int) -> [Text] {
        precondition(
            length >= 1 && length <= self.length,
            "length must be between 1 and \(self.length), was \(length)")
        return Array(characters[(characters.count - length)..<characters.count])
    }

    func getClosers(_ length: Int) -> [Text] {
        precondition(
            length >= 1 && length <= self.length,
            "length must be between 1 and \(self.length), was \(length)")
        return Array(characters[0..<length])
    }
}
