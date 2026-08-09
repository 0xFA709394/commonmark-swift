/// An interface to decide how links/images are handled.
///
/// Implementations need to be registered with a parser via
/// `Parser.Builder.linkProcessor`. Then, when inline parsing is run, each parsed link/image is
/// passed to the processor. See `LinkInfo` for accessing various parts of the parsed link/image.
///
/// The processor can then inspect the link/image and decide what to do with it by returning the
/// appropriate `LinkResult`. If it returns `nil`, the next registered processor is tried.
/// If none of them apply, the link is handled as it normally would.
///
/// 移植自 org.commonmark.parser.beta.LinkProcessor
public protocol LinkProcessor {
    /// - Parameters:
    ///   - linkInfo: information about the parsed link/image
    ///   - scanner: the scanner at the current position after the parsed link/image
    ///   - context: context for inline parsing
    /// - Returns: what to do with the link/image, e.g. do nothing (try the next processor),
    ///   wrap the text in a node, or replace the link/image with a node
    func process(_ linkInfo: LinkInfo, _ scanner: Scanner, _ context: InlineParserContext) -> LinkResult?
}
