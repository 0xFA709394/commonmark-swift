/// 移植自 org.commonmark.internal.renderer.NodeRendererMap
final class NodeRendererMap {

    private var nodeRenderers: [any NodeRenderer] = []
    private var renderers: [ObjectIdentifier: any NodeRenderer] = [:]

    /// Set the renderer for each `NodeRenderer.nodeTypes`, unless there was already a renderer
    /// set (first wins).
    func add(_ nodeRenderer: any NodeRenderer) {
        nodeRenderers.append(nodeRenderer)
        for nodeType in nodeRenderer.nodeTypes {
            // The first node renderer for a node type "wins".
            let key = ObjectIdentifier(nodeType)
            if renderers[key] == nil {
                renderers[key] = nodeRenderer
            }
        }
    }

    func render(_ node: Node) {
        if let nodeRenderer = renderers[ObjectIdentifier(type(of: node))] {
            nodeRenderer.render(node)
        }
    }

    func beforeRoot(_ node: Node) {
        nodeRenderers.forEach { $0.beforeRoot(node) }
    }

    func afterRoot(_ node: Node) {
        nodeRenderers.forEach { $0.afterRoot(node) }
    }

    /// 渲染结束后断开 map 对 NodeRenderer 的持有。NodeRenderer 通常强持有渲染 context,
    /// 而 context 强持有本 map——Java 中该环由 GC 处理,Swift ARC 下每次 render 都会泄漏;
    /// 清空存储即断环(map 属单次渲染私有,渲染后不再使用)。
    func invalidate() {
        nodeRenderers = []
        renderers = [:]
    }
}
