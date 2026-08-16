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
                        // Now that we have used the image attributes we remove the node.
                        imageAttributes.unlink()
                    }
                }
            }
            node.accept(Visitor(attributes))
        }
    }
}
