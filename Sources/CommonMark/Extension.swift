/// Base interface for a parser/renderer extension.
///
/// Doesn't have any methods itself, but has specific sub protocols to configure parser/renderer.
/// This base protocol is for convenience, so that a list of extensions can be built and then used
/// for configuring both the parser and renderer in the same way.
///
/// 移植自 org.commonmark.Extension
public protocol Extension {}
