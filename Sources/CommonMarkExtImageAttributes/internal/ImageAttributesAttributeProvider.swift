#if !COCOAPODS
import CommonMark
#endif

/// 移植自 org.commonmark.ext.image.attributes.internal.ImageAttributesAttributeProvider
final class ImageAttributesAttributeProvider: AttributeProvider {

    private init() {}

    static func create() -> ImageAttributesAttributeProvider {
        ImageAttributesAttributeProvider()
    }

    func setAttributes(_ node: Node, _ tagName: String, _ attributes: OrderedMap) {
        if node is Image {
            final class Visitor: AbstractVisitor {
                let attributes: OrderedMap
                init(_ attributes: OrderedMap) { self.attributes = attributes }
                override func visit(_ node: CustomNode) {
                    if let imageAttributes = node as? ImageAttributes {
                        for entry in imageAttributes.attributes.entries {
                            attributes.put(entry.key, entry.value)
                        }
                        // 偏差说明:Java 版在此 unlink 该节点;Swift 版不修改 AST,
                        // 否则同一 AST 第二次渲染时属性会全部丢失。
                        // 不 unlink 是安全的:ImageAttributes 未在任何渲染器注册
                        // (NodeRendererMap 按精确类型匹配),各渲染后端都会静默跳过它,
                        // 且它没有子节点,不会泄漏属性原文。
                    }
                }
            }
            node.accept(Visitor(attributes))
        }
    }
}
