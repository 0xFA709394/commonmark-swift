/// 移植自 org.commonmark.internal.util.Parsing
enum Parsing {
    static let codeBlockIndent = 4

    static func columnsToNextTabStop(_ column: Int) -> Int {
        // Tab stop is 4
        4 - (column % 4)
    }
}
