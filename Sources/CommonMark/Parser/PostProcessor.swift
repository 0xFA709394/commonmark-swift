/// 移植自 org.commonmark.parser.PostProcessor
public protocol PostProcessor {
    /// - Parameter node: the node to post-process
    /// - Returns: the result of post-processing, may be a modified `node` argument
    func process(_ node: Node) -> Node
}
