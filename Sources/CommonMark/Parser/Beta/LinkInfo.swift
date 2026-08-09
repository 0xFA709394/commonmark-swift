/// A parsed link/image. There are different types of links.
///
/// Inline links:
///
///     [text](destination)
///     [text](destination "title")
///
/// Reference links, full:
///
///     [text][label]
///
/// Collapsed (label is ""):
///
///     [text][]
///
/// Shortcut (label is null):
///
///     [text]
///
/// Images use the same syntax as links but with a `!` `marker` in front, e.g.
/// `![text](destination)`.
///
/// 移植自 org.commonmark.parser.beta.LinkInfo
public protocol LinkInfo {
    /// The marker if present, or nil. A marker is e.g. `!` for an image, or a custom marker as
    /// specified in `Parser.Builder.linkMarker`.
    var marker: Text? { get }

    /// The text node of the opening bracket `[`.
    var openingBracket: Text { get }

    /// The text between the first brackets, e.g. `foo` in `[foo][bar]`.
    var text: String { get }

    /// The label, or nil for inline links or for shortcut links (in which case `text`
    /// should be used as the label).
    var label: String? { get }

    /// The destination if available, e.g. in `[foo](destination)`, or nil
    var destination: String? { get }

    /// The title if available, e.g. in `[foo](destination "title")`, or nil
    var title: String? { get }

    /// The position after the closing text bracket.
    var afterTextBracket: Position { get }
}
