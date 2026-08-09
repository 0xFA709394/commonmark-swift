/// Reads lines from an input string, also exposing the line terminators.
///
/// 移植自 org.commonmark.internal.util.LineReader。
/// 偏差说明:Java 版从 `Reader` 流式读取(8K 缓冲区);Swift 版构造时传入完整 String,
/// 可见行为(行内容 + 行终止符序列)与 Java 完全一致。
final class LineReader {

    /// 与 Java 版相同的常量,仅用于测试引用(CHAR_BUFFER_SIZE)
    static let charBufferSize = 8192

    private let content: String
    private var position = 0  // UTF-16 码元偏移

    /// 最后一次 readLine 返回的行终止符:"\n"、"\r"、"\r\n" 或 nil
    private(set) var lineTerminator: String?

    init(_ content: String) {
        self.content = content
    }

    /// 读取一行文本。
    /// - Returns: 行内容(不含终止符);输入耗尽时返回 nil
    func readLine() -> String? {
        let length = content.utf16Count
        guard position < length else {
            lineTerminator = nil
            return nil
        }

        var i = position
        while i < length {
            let c = content.charAt(i)
            if c == "\n" {
                let line = content.utf16Substring(from: position, to: i)
                position = i + 1
                lineTerminator = "\n"
                return line
            } else if c == "\r" {
                let line = content.utf16Substring(from: position, to: i)
                if i + 1 < length && content.charAt(i + 1) == "\n" {
                    position = i + 2
                    lineTerminator = "\r\n"
                } else {
                    position = i + 1
                    lineTerminator = "\r"
                }
                return line
            }
            i += 1
        }

        let line = content.utf16Substring(from: position, to: length)
        position = length
        lineTerminator = nil
        return line
    }

    /// Java 版关闭底层 Reader;Swift 版无底层资源,仅作 API 对应(幂等)。
    func close() {}
}
