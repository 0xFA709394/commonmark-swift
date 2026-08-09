/// 移植自 org.commonmark.internal.BlockContent(行累积器,"\n" 连接)
final class BlockContent {

    private var sb = ""
    private var lineCount = 0

    init() {}

    init(_ content: String) {
        sb = content
    }

    func add(_ line: String) {
        if lineCount != 0 {
            sb.append("\n")
        }
        sb.append(line)
        lineCount += 1
    }

    func getString() -> String {
        sb
    }
}
