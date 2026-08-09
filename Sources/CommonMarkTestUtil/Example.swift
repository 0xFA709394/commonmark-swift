/// 移植自 org.commonmark.testutil.example.Example
public struct Example {
    /// 所属文件名(如 "spec.txt")
    public let filename: String
    /// 所属章节
    public let section: String
    /// 示例标记后的附加信息(gfm spec 用,如 "table")
    public let info: String
    /// 章节内示例编号(1-based)
    public let exampleNumber: Int
    public let source: String
    public let html: String

    public var description: String {
        "File \"\(filename)\" section \"\(section)\" example \(exampleNumber)"
    }
}
