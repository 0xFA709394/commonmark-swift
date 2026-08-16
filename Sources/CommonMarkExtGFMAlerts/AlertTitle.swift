#if !COCOAPODS
import CommonMark
#endif

/// Inline content container for the optional custom title of an `Alert`.
///
/// When present, an `AlertTitle` is always the first child of an `Alert`. Its own children are
/// the parsed inline nodes of the title (i.e., the text after the `[!TYPE]` marker on the same
/// line).
///
/// 移植自 org.commonmark.ext.gfm.alerts.AlertTitle
public final class AlertTitle: CustomNode {}
