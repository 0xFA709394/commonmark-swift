#if !COCOAPODS
import CommonMark
#endif

/// A node containing image attributes.
///
/// 移植自 org.commonmark.ext.image.attributes.ImageAttributes
public final class ImageAttributes: CustomNode, Delimited {

    public let attributes: OrderedMap

    public init(_ attributes: OrderedMap) {
        self.attributes = attributes
    }

    public var openingDelimiter: String? { "{" }
    public var closingDelimiter: String? { "}" }

    public override var descriptionAttributes: String {
        "imageAttributes=\(attributes.entries)"
    }
}
