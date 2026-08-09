/// 移植自 org.commonmark.renderer.html.HtmlWriter
///
/// 偏差说明:Java 的 `Appendable` 输出抽象不移植;内部缓冲由 HtmlRenderer 持有,
/// 渲染结果经 `render(_:) -> String` 产出。
public final class HtmlWriter {

    /// 内部缓冲(渲染完成后由 HtmlRenderer 取字符串)
    final class Buffer {
        var value = ""
    }

    let buffer: Buffer
    private var lastChar: Character = "\0"

    init(_ buffer: Buffer) {
        self.buffer = buffer
    }

    public func raw(_ s: String) {
        append(s)
    }

    public func text(_ text: String) {
        append(Escaping.escapeHtml(text))
    }

    public func tag(_ name: String) {
        tag(name, OrderedMap(), false)
    }

    public func tag(_ name: String, _ attrs: OrderedMap) {
        tag(name, attrs, false)
    }

    public func tag(_ name: String, _ attrs: OrderedMap, _ voidElement: Bool) {
        append("<")
        append(name)
        if !attrs.isEmpty {
            for attr in attrs.entries {
                append(" ")
                append(Escaping.escapeHtml(attr.key))
                if let value = attr.value {
                    append("=\"")
                    append(Escaping.escapeHtml(value))
                    append("\"")
                }
            }
        }
        if voidElement {
            append(" /")
        }

        append(">")
    }

    public func line() {
        if lastChar != "\0" && lastChar != "\n" {
            append("\n")
        }
    }

    private func append(_ s: String) {
        buffer.value.append(s)
        // Java 跟踪最后一个 UTF-16 码元;按码元取,避免 "\r\n" 字素簇导致的偏差
        if let lastUnit = s.utf16.last {
            if let scalar = Unicode.Scalar(lastUnit) {
                lastChar = Character(scalar)
            } else {
                // 末尾是代理对一半(星平面字符):取完整字符(比较目标均为 ASCII,行为一致)
                lastChar = s.last!
            }
        }
    }
}
