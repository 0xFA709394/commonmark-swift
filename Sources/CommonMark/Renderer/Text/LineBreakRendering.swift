/// Control how line breaks are rendered.
///
/// 移植自 org.commonmark.renderer.text.LineBreakRendering
public enum LineBreakRendering {
    /// Strip all line breaks within blocks and between blocks, resulting in all the text in a
    /// single line.
    case strip
    /// Use single line breaks between blocks, not a blank line (also render all lists as tight).
    case compact
    /// Separate blocks by a blank line (and respect tight vs loose lists).
    case separateBlocks
}
